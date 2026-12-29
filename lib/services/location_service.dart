import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// [Materi 12] Urusan plugin GPS ada di sini, terpisah dari RunTracker.
/// Layar lari cukup memanggil: izin, posisi sekarang, aliran posisi,
/// dan nama jalan dari koordinat.
class LocationService {
  LocationService._();

  /// Minta izin lokasi. Mengembalikan pesan error, atau null jika boleh.
  static Future<String?> ensurePermission() async {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) {
      return 'GPS mati. Nyalakan lokasi di pengaturan HP dulu.';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return 'Izin lokasi ditolak. Pelacak lari butuh izin lokasi.';
    }
    if (permission == LocationPermission.deniedForever) {
      return 'Izin lokasi ditolak permanen. Buka Pengaturan > Aplikasi > Izin > Lokasi.';
    }
    return null;
  }

  /// Posisi sekarang (untuk peta awal sebelum Start).
  static Future<Position?> currentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
    } catch (e) {
      debugPrint('[GPS] Gagal mengambil posisi: $e');
      return null;
    }
  }

  /// Aliran posisi selama lari. Di Android jalan sebagai foreground
  /// service (notifikasi "Sedang lari") agar GPS tetap hidup saat
  /// layar mati.
  static Stream<Position> positionStream() {
    final settings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 3,
            intervalDuration: const Duration(seconds: 2),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Sedang lari',
              notificationText: 'Pelacak lari berjalan. Ketuk untuk membuka.',
              enableWakeLock: true,
            ),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 3,
          );
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  /// Koordinat -> nama jalan, contoh "Jl. Anggrek". null jika gagal.
  static Future<String?> streetName(double lat, double lng) async {
    try {
      final places = await Geocoding().placemarkFromCoordinates(lat, lng);
      if (places.isEmpty) return null;
      final p = places.first;
      final street = p.street?.trim();
      if (street != null && street.isNotEmpty) return street;
      final area = <String?>[p.subLocality, p.locality]
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .join(', ');
      return area.isEmpty ? null : area;
    } catch (e) {
      debugPrint('[GPS] Gagal membaca nama jalan: $e');
      return null;
    }
  }
}
