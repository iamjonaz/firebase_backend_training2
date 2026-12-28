// Unit test fitur chat + dashboard. Jalankan: flutter test
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_backend_training/models/activity.dart';
import 'package:firebase_backend_training/models/app_notification.dart';
import 'package:firebase_backend_training/models/chat.dart';
import 'package:firebase_backend_training/utils/chat_format.dart';

void main() {
  group('ChatUser.fromJson', () {
    test('membaca phone dan last_seen_at', () {
      final u = ChatUser.fromJson({
        'id': 7,
        'name': 'Budi',
        'email': 'budi@gmail.com',
        'nim': '2401002',
        'prodi': 'Teknik Informatika',
        'role': 'mahasiswa',
        'photo_url': null,
        'phone': '081234567890',
        'last_seen_at': '2026-12-29T00:30:00',
      });
      expect(u.phone, '081234567890');
      expect(u.lastSeenAt, DateTime(2026, 12, 29, 0, 30));
    });
  });

  group('formatStatusOnline', () {
    final now = DateTime(2026, 12, 29, 1, 0);
    test('online kalau aktif < 60 detik', () {
      expect(
        formatStatusOnline(now.subtract(const Duration(seconds: 30)), now: now),
        'Online',
      );
    });
    test('terakhir dilihat hari ini', () {
      expect(
        formatStatusOnline(DateTime(2026, 12, 29, 0, 15), now: now),
        'terakhir dilihat hari ini 00:15',
      );
    });
    test('kosong kalau belum pernah aktif', () {
      expect(formatStatusOnline(null, now: now), '');
    });
  });

  group('RecentActivity.merge', () {
    test('menggabungkan chat dan notifikasi, urut terbaru, maks 3', () {
      final chat = Conversation(
        id: 1,
        type: 'private',
        title: 'Budi',
        unreadCount: 2,
        lastMessage: ChatMessage(
          id: 10,
          conversationId: 1,
          senderId: 7,
          senderName: 'Budi',
          body: 'Halo',
          clientId: null,
          createdAt: DateTime(2026, 12, 29, 0, 50),
          isMine: false,
        ),
      );
      final notif = AppNotification(
        id: 1,
        title: 'Pengumuman',
        body: 'Kelas libur',
        imageUrl: null,
        data: const {},
        targetType: 'all',
        createdAt: DateTime(2026, 12, 29, 0, 40),
        isRead: false,
      );
      final result = RecentActivity.merge([chat], [notif]);
      expect(result.length, 2);
      expect(result.first.isChat, isTrue);
      expect(result.first.unread, isTrue);
      expect(result.last.isChat, isFalse);
    });
  });
}
