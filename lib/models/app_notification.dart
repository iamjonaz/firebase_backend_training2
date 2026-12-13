/// Model satu notifikasi di kotak masuk (GET /api/me/notifications).
class AppNotification {
  final int id;
  final String title;
  final String body;
  final String? imageUrl;
  final Map<String, dynamic> data;
  final String targetType;
  final DateTime createdAt;
  final bool isRead;
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.imageUrl,
    required this.data,
    required this.targetType,
    required this.createdAt,
    required this.isRead,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as int,
      title: json['title'] as String,
      body: json['body'] as String,
      imageUrl: json['image_url'] as String?,
      data: Map<String, dynamic>.from(json['data'] as Map? ?? {}),
      targetType: json['target_type'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      isRead: json['is_read'] as bool,
    );
  }

  /// Format Map yang dipakai NotificationDetailScreen (sama seperti dari FCM).
  /// [Latihan A] image_url ikut disertakan supaya halaman detail bisa
  /// menampilkan gambar notifikasi.
  Map<String, dynamic> toDetailMap() => {
        'title': title,
        'body': body,
        'image_url': imageUrl,
        ...data,
        'notification_id': id.toString(),
      };
}

/// Hasil GET /api/me/notifications: daftar + jumlah belum dibaca.
class NotificationPage {
  final List<AppNotification> items;
  final int unreadCount;
  const NotificationPage({required this.items, required this.unreadCount});
}
