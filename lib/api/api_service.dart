import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_backend_training/api/api_config.dart';
import 'package:firebase_backend_training/models/app_notification.dart';
import 'package:firebase_backend_training/models/user_profile.dart';
import 'package:firebase_backend_training/models/chat.dart';
import 'package:firebase_backend_training/models/run.dart';

/// Error dari API, berisi pesan yang siap ditampilkan ke user.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// Error per field dari server (status 422), contoh: {"nim": "NIM sudah terdaftar"}
  final Map<String, String> fieldErrors;
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});
  @override
  String toString() => message;
}

/// Semua komunikasi aplikasi dengan backend ada di sini.
/// Halaman (screen) TIDAK memanggil http langsung, cukup memanggil ApiService.
class ApiService {
  ApiService._();

  // ================================================================
  //  BAGIAN 1 — "Mesin" request: header, kirim, baca JSON, cek error
  // ================================================================

  /// Header untuk setiap request.
  /// Firebase ID token dikirim sebagai `Bearer <redacted>` → backend tahu siapa kita.
  static Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw ApiException('Anda belum login', statusCode: 401);
    }
    // getIdToken() otomatis memperbarui token jika sudah kedaluwarsa (berlaku 1 jam)
    final idToken = await user.getIdToken();
    return {
      'Authorization': 'Bearer $idToken',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  /// Kirim request lalu kembalikan JSON respons (Map).
  /// Melempar [ApiException] jika gagal.
  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.parse('${ApiConfig.baseUrl}$path');
    final headers = await _headers();
    final encoded = body == null ? null : jsonEncode(body);
    http.Response response;
    try {
      final Future<http.Response> request = switch (method) {
        'GET' => http.get(url, headers: headers),
        'POST' => http.post(url, headers: headers, body: encoded),
        'PUT' => http.put(url, headers: headers, body: encoded),
        'PATCH' => http.patch(url, headers: headers, body: encoded),
        'DELETE' => http.delete(url, headers: headers, body: encoded),
        _ => throw ArgumentError('Method tidak dikenal: $method'),
      };
      response = await request.timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw ApiException('Server tidak merespons. Coba lagi nanti.');
    } on http.ClientException catch (e) {
      // Server mati, IP salah, beda jaringan WiFi, dsb.
      throw ApiException(
        'Tidak bisa terhubung ke server (${ApiConfig.baseUrl}).\n${e.message}',
      );
    }
    debugPrint('[API] $method $path → ${response.statusCode}');
    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw ApiException(
        'Respons server bukan JSON (status ${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    if (json['success'] != true) {
      final errors = (json['errors'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
          {};
      throw ApiException(
        json['message']?.toString() ?? 'Terjadi kesalahan',
        statusCode: response.statusCode,
        fieldErrors: errors,
      );
    }
    return json;
  }

  // ================================================================
  //  BAGIAN 2 — Endpoint: satu fungsi untuk satu endpoint
  // ================================================================

  /// POST /api/me/login — catat login & ambil profil dari MySQL.
  static Future<UserProfile> login() async {
    final json = await _send('POST', '/me/login');
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// GET /api/me — profil user yang sedang login.
  static Future<UserProfile> getProfile() async {
    final json = await _send('GET', '/me');
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PUT /api/me — ubah profil.
  static Future<UserProfile> updateProfile({
    required String name,
    required String nim,
    required String prodi,
    int? angkatan,
    String? phone,
  }) async {
    final json = await _send('PUT', '/me', body: {
      'name': name,
      'nim': nim,
      'prodi': prodi,
      'angkatan': angkatan,
      'phone': phone,
    });
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// POST /api/me/devices — daftarkan FCM token HP ini.
  static Future<void> registerDevice(String fcmToken) async {
    await _send('POST', '/me/devices', body: {
      'fcm_token': fcmToken,
      'platform': defaultTargetPlatform.name, // "android" / "iOS"
    });
  }

  /// DELETE /api/me/devices/{token} — dipanggil saat logout.
  static Future<void> unregisterDevice(String fcmToken) async {
    await _send('DELETE', '/me/devices/${Uri.encodeComponent(fcmToken)}');
  }

  /// GET /api/me/notifications — kotak masuk.
  static Future<NotificationPage> getNotifications({bool unreadOnly = false}) async {
    final query = unreadOnly ? '?unread=1' : '';
    final json = await _send('GET', '/me/notifications$query');
    final list = (json['data'] as List)
        .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
        .toList();
    return NotificationPage(items: list, unreadCount: json['unread_count'] as int);
  }

  /// PATCH /api/me/notifications/{id}/read
  static Future<void> markAsRead(int notificationId) async {
    await _send('PATCH', '/me/notifications/$notificationId/read');
  }

  /// PATCH /api/me/notifications/read-all
  static Future<void> markAllAsRead() async {
    await _send('PATCH', '/me/notifications/read-all');
  }

  /// [Latihan B] DELETE /api/me/notifications/{id} — hapus dari kotak masuk.
  /// Hanya baris penerima milik user ini yang dihapus di server;
  /// notifikasi untuk user lain tetap ada.
  static Future<void> deleteNotification(int notificationId) async {
    await _send('DELETE', '/me/notifications/$notificationId');
  }

  /// [Latihan C] GET /api/prodi-list — daftar prodi untuk dropdown.
  static Future<List<String>> getProdiList() async {
    final json = await _send('GET', '/prodi-list');
    final list = (json['data'] as List).map((item) => item.toString()).toList();
    return list;
  }
  // ================================================================
  //  BAGIAN 3 — [Materi 10] Chat
  // ================================================================

  /// GET /api/me/contacts?search= — user yang bisa diajak chat.
  static Future<List<ChatUser>> getContacts({String search = ''}) async {
    final query = search.isEmpty ? '' : '?search=${Uri.encodeQueryComponent(search)}';
    final json = await _send('GET', '/me/contacts$query');
    return (json['data'] as List)
        .map((item) => ChatUser.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/me/chats — daftar percakapan + total belum dibaca.
  static Future<ChatList> getChats() async {
    final json = await _send('GET', '/me/chats');
    final items = (json['data'] as List)
        .map((item) => Conversation.fromJson(item as Map<String, dynamic>))
        .toList();
    return ChatList(items: items, totalUnread: json['total_unread'] as int? ?? 0);
  }

  /// POST /api/me/chats — buka chat dengan user lain (dibuat jika belum ada).
  static Future<Conversation> openChat(int userId) async {
    final json = await _send('POST', '/me/chats', body: {'user_id': userId});
    return Conversation.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// GET /api/me/chats/{id}/messages
  static Future<MessagePage> getMessages(int chatId, {int? afterId, int? beforeId}) async {
    final params = <String>[
      if (afterId != null) 'after_id=$afterId',
      if (beforeId != null) 'before_id=$beforeId',
    ];
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    final json = await _send('GET', '/me/chats/$chatId/messages$query');
    return MessagePage(
      messages: (json['data'] as List)
          .map((item) => ChatMessage.fromJson(item as Map<String, dynamic>))
          .toList(),
      deliveredUpTo: json['delivered_up_to'] as int? ?? 0,
      readUpTo: json['read_up_to'] as int? ?? 0,
      hasMore: json['has_more'] as bool? ?? false,
    );
  }

  /// POST /api/me/chats/{id}/messages — kirim pesan.
  static Future<ChatMessage> sendMessage(int chatId, String body, String clientId) async {
    final json = await _send('POST', '/me/chats/$chatId/messages',
        body: {'body': body, 'client_id': clientId});
    return ChatMessage.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PATCH /api/me/chats/{id}/read — semua pesan di chat ini sudah dibaca.
  static Future<void> markChatRead(int chatId) async {
    await _send('PATCH', '/me/chats/$chatId/read');
  }
    // ================================================================
  //  BAGIAN 4 — Pelacak lari (Materi 12)
  // ================================================================

  /// POST /api/me/runs — simpan satu lari (ringkasan + semua titik GPS).
  static Future<RunSummary> saveRun(NewRun run) async {
    final json = await _send('POST', '/me/runs', body: run.toJson());
    return RunSummary.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// GET /api/me/runs — riwayat lari saya + total.
  /// [beforeId] untuk halaman berikutnya (pagination).
  static Future<RunHistoryPage> getRuns({int? beforeId, int limit = 20}) async {
    final params = <String>[
      'limit=$limit',
      if (beforeId != null) 'before_id=$beforeId',
    ];
    final json = await _send('GET', '/me/runs?${params.join('&')}');
    return RunHistoryPage(
      items: (json['data'] as List)
          .map((item) => RunSummary.fromJson(item as Map<String, dynamic>))
          .toList(),
      hasMore: json['has_more'] as bool? ?? false,
      totals: RunTotals.fromJson(json['summary'] as Map<String, dynamic>?),
    );
  }

  /// GET /api/me/runs/{id} — detail satu lari + titik lengkap.
  static Future<RunDetail> getRun(int runId) async {
    final json = await _send('GET', '/me/runs/$runId');
    return RunDetail.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// DELETE /api/me/runs/{id} — hapus lari (titik ikut terhapus).
  static Future<void> deleteRun(int runId) async {
    await _send('DELETE', '/me/runs/$runId');
  }
}
