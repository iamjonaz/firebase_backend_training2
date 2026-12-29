import 'dart:math' as math;

import 'package:firebase_backend_training/models/run.dart';

/// [Materi 12] "Otak" pelacak lari: titik-titik GPS masuk lewat
/// [addPosition], keluar jarak, waktu, pace, dan pace tiap km.
///
/// Kelas ini SENGAJA tidak memakai plugin GPS / Flutter sama sekali:
/// posisi masuk lewat parameter, jam bisa diganti lewat [clock].
/// Jadi seluruh logika bisa diuji unit test tanpa HP.
///
/// Alur status: siap ──start()──► lari ──pause()──► jeda
///                  ▲                │ ◄──resume()──┘
///                  └──── finish() ──┴─────────────► selesai
enum RunStatus { siap, lari, jeda, selesai }

class RunTracker {
  RunTracker({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  // ---- batas penyaring GPS ----
  static const maxAccuracyM = 25.0; // titik lebih buruk dari ini diabaikan
  static const maxSpeedMs = 12.0; // > 43 km/jam = GPS "melompat"
  static const minStepM = 3.0; // gerak < 3 m = getaran saat diam
  static const paceWindowS = 30.0; // "pace kini" dari 30 detik terakhir

  RunStatus status = RunStatus.siap;
  DateTime? startedAt;
  DateTime? finishedAt;

  /// Titik GPS yang diterima (dikirim ke server saat Simpan)
  final List<RunPoint> points = [];

  /// Kilometer PENUH yang sudah dilewati (km 1, 2, 3, ...)
  final List<RunSplit> completedSplits = [];

  /// Posisi tepat di km 1, 2, 3, ... (bulatan bernomor di peta)
  final List<RunPoint> kmMarkers = [];

  double distanceM = 0;
  Duration _accumulated = Duration.zero; // waktu lari sebelum jeda terakhir
  DateTime? _runningSince; // kapan status terakhir menjadi "lari"
  RunPoint? _last; // titik terakhir yang dihitung jaraknya
  DateTime? _lastTime;
  double _prevDistance = 0, _prevElapsed = 0, _lastSplitElapsed = 0;
  final List<(double, double)> _recent = []; // (elapsed, distance) pace kini

  // ================================================================
  //  Waktu & pace
  // ================================================================

  /// Waktu lari TANPA waktu jeda.
  Duration get elapsed {
    if (status == RunStatus.lari && _runningSince != null) {
      return _accumulated + _clock().difference(_runningSince!);
    }
    return _accumulated;
  }

  double get elapsedS => elapsed.inMilliseconds / 1000;

  /// Pace rata-rata (detik per km), null jika belum bergerak.
  double? get avgPaceS => distanceM < 10 ? null : elapsedS / (distanceM / 1000);

  /// Pace 30 detik terakhir. null jika jeda / data belum cukup.
  double? get currentPaceS {
    if (status != RunStatus.lari || _recent.isEmpty) return null;
    final now = elapsedS;
    final first = _recent.firstWhere(
      (r) => now - r.$1 <= paceWindowS,
      orElse: () => _recent.last,
    );
    final dd = distanceM - first.$2, dt = now - first.$1;
    if (dd < 20 || dt <= 0) return null;
    return dt / (dd / 1000);
  }

  /// Semua split termasuk kilometer terakhir yang belum penuh.
  List<RunSplit> get splits {
    final result = [...completedSplits];
    final doneM = completedSplits.length * 1000;
    final restM = distanceM.round() - doneM;
    if (restM > 0) {
      result.add(RunSplit(
        km: completedSplits.length + 1,
        distanceM: restM,
        durationS: (elapsedS - _lastSplitElapsed).round(),
      ));
    }
    return result;
  }

  // ================================================================
  //  Kontrol
  // ================================================================
  void start() {
    if (status != RunStatus.siap) return;
    startedAt = _clock();
    _runningSince = startedAt;
    status = RunStatus.lari;
  }

  void pause() {
    if (status != RunStatus.lari) return;
    _accumulated = elapsed;
    _runningSince = null;
    status = RunStatus.jeda;
  }

  void resume() {
    if (status != RunStatus.jeda) return;
    _runningSince = _clock();
    _last = null; // titik pertama setelah jeda tidak menambah jarak
    _lastTime = null;
    status = RunStatus.lari;
  }

  void finish() {
    if (status == RunStatus.selesai || status == RunStatus.siap) return;
    _accumulated = elapsed;
    _runningSince = null;
    finishedAt = _clock();
    status = RunStatus.selesai;
  }

  // ================================================================
  //  Titik GPS masuk
  // ================================================================

  /// Jarak dua koordinat (rumus Haversine), hasil dalam meter.
  static double haversineM(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0; // jari-jari bumi (meter)
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(lat1)) * math.cos(_rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(a.toDouble()));
  }

  static double _rad(double deg) => deg * math.pi / 180;

  /// Terima satu posisi GPS. Mengembalikan true jika titik dipakai.
  bool addPosition(double lat, double lng, {double accuracyM = 5}) {
    if (status != RunStatus.lari) return false;
    if (accuracyM > maxAccuracyM) return false; // akurasi buruk

    final now = _clock();
    final point = RunPoint(lat, lng, elapsedS.round());

    if (_last == null) {
      // Titik pertama (awal lari / setelah jeda): jadi patokan saja.
      _accept(point, now, addDistance: 0);
      return true;
    }

    final step = haversineM(_last!.lat, _last!.lng, lat, lng);
    if (step < minStepM) return false; // getaran saat diam

    final dt = now.difference(_lastTime!).inMilliseconds / 1000;
    if (dt > 0 && step / dt > maxSpeedMs) return false; // GPS melompat

    _prevDistance = distanceM;
    _prevElapsed = elapsedS;
    distanceM += step;
    _accept(point, now, addDistance: step);
    _checkSplits(lat, lng);
    return true;
  }

  void _accept(RunPoint point, DateTime now, {required double addDistance}) {
    points.add(point);
    _last = point;
    _lastTime = now;
    _recent.add((elapsedS, distanceM));
    _recent.removeWhere((r) => elapsedS - r.$1 > paceWindowS + 5);
  }

  /// Cek apakah baru melewati kilometer penuh (1000, 2000, ...).
  void _checkSplits(double lat, double lng) {
    var nextKm = (completedSplits.length + 1) * 1000;
    while (distanceM >= nextKm) {
      // Interpolasi: detik tepat saat jarak = nextKm
      final span = distanceM - _prevDistance;
      final frac = span <= 0 ? 1.0 : (nextKm - _prevDistance) / span;
      final atElapsed = _prevElapsed + (elapsedS - _prevElapsed) * frac;
      completedSplits.add(RunSplit(
        km: nextKm ~/ 1000,
        distanceM: 1000,
        durationS: (atElapsed - _lastSplitElapsed).round(),
      ));
      _lastSplitElapsed = atElapsed;
      kmMarkers.add(RunPoint(lat, lng, atElapsed.round()));
      nextKm += 1000;
    }
  }
}
