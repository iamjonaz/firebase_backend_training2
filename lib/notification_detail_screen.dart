import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_backend_training/api/api_service.dart';

/// Halaman yang dibuka ketika notifikasi di-klik
/// (dari notifikasi push maupun dari Kotak Masuk).
class NotificationDetailScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  const NotificationDetailScreen({super.key, required this.data});
  @override
  State<NotificationDetailScreen> createState() =>
      _NotificationDetailScreenState();
}

class _NotificationDetailScreenState extends State<NotificationDetailScreen> {
  @override
  void initState() {
    super.initState();
    _markAsRead();
  }

  /// [Materi 9] Backend mengirim "notification_id" di data payload.
  /// Jika ada, beri tahu backend bahwa notifikasi ini sudah dibaca.
  Future<void> _markAsRead() async {
    final id = int.tryParse(widget.data['notification_id']?.toString() ?? '');
    if (id == null) return; // notifikasi dari Postman/Firebase Console
    // Jika app dibuka dari kondisi MATI, sesi login Firebase mungkin belum
    // dipulihkan. Tunggu sebentar (maks. 5 detik) sampai user tersedia.
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance
          .authStateChanges()
          .firstWhere((user) => user != null)
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
    }
    try {
      await ApiService.markAsRead(id);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal menandai dibaca: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    // Pisahkan title, body, notification_id & image_url dari data tambahan
    final extraData = Map<String, dynamic>.from(data)
      ..remove('title')
      ..remove('body')
      ..remove('notification_id')
      ..remove('image_url');
    // [Latihan A] Gambar notifikasi (kalau ada). Dikirim dari Kotak Masuk
    // lewat toDetailMap(); notifikasi push dari FCM tidak punya image_url
    // kecuali pengirimnya mengisi data payload.
    final imageUrl = data['image_url']?.toString();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Notifikasi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (hasImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            )
          else
            const Icon(Icons.notifications_active,
                size: 80, color: Colors.orange),
          const SizedBox(height: 16),
          Text(
            data['title']?.toString() ?? '-',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            data['body']?.toString() ?? '-',
            style: const TextStyle(fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const Divider(height: 32),
          const Text(
            'Data tambahan (data payload):',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (extraData.isEmpty) const Text('Tidak ada data tambahan.'),
          ...extraData.entries.map(
            (e) => Card(
              child: ListTile(
                title: Text(e.key),
                subtitle: Text(e.value.toString()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
