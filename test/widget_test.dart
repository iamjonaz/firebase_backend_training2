// Unit test untuk model (parsing JSON dari API).
// Jalankan: flutter test
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_backend_training/models/app_notification.dart';
import 'package:firebase_backend_training/models/user_profile.dart';

void main() {
  group('UserProfile.fromJson', () {
    test('membaca semua field', () {
      final user = UserProfile.fromJson({
        'id': 6,
        'email': 'ani@gmail.com',
        'name': 'Ani',
        'nim': '2401001',
        'prodi': 'Teknik Informatika',
        'angkatan': 2024,
        'phone': '081234567890',
        'photo_url': null,
        'role': 'mahasiswa',
        'last_login_at': '2026-11-30T18:41:32',
      });
      expect(user.id, 6);
      expect(user.nim, '2401001');
      expect(user.angkatan, 2024);
      expect(user.lastLoginAt, DateTime(2026, 11, 30, 18, 41, 32));
      expect(user.isComplete, isTrue);
    });

    test('profil belum lengkap jika NIM kosong', () {
      final user = UserProfile.fromJson({
        'id': 1,
        'email': 'baru@gmail.com',
        'role': 'mahasiswa',
      });
      expect(user.isComplete, isFalse);
      expect(user.displayName, 'baru@gmail.com');
    });
  });

  test('AppNotification.fromJson & toDetailMap', () {
    final n = AppNotification.fromJson({
      'id': 3,
      'title': 'Hai',
      'body': 'Isi',
      'image_url': null,
      'data': {'kategori': 'pengumuman'},
      'target_type': 'user',
      'created_at': '2026-11-30T18:41:33',
      'is_read': false,
      'read_at': null,
    });
    expect(n.isRead, isFalse);
    expect(n.data['kategori'], 'pengumuman');
    expect(n.toDetailMap()['notification_id'], '3');
  });
}