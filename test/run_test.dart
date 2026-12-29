// [Materi 12] Unit test pelacak lari. Jalankan: flutter test
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_backend_training/models/run.dart';
import 'package:firebase_backend_training/services/run_tracker.dart';

void main() {
  group('format angka', () {
    test('jarak meter ke km koma', () {
      expect(formatJarak(5020), '5,02');
      expect(formatJarak(999), '0,99');
      expect(formatJarak(0), '0,00');
    });
    test('durasi detik ke jam', () {
      expect(formatDurasi(1752), '29:12');
      expect(formatDurasi(3723), '1:02:03');
      expect(formatDurasi(5), '00:05');
    });
    test('pace detik per km', () {
      expect(formatPace(349), '5:49');
      expect(formatPace(null), '–');
      expect(formatPace(0), '–');
    });
  });

  group('Haversine', () {
    test('0,001 derajat lintang kira-kira 111 meter', () {
      final d = RunTracker.haversineM(-6.2, 106.8, -6.199, 106.8);
      expect(d, closeTo(111, 2));
    });
    test('titik sama jaraknya nol', () {
      expect(RunTracker.haversineM(-6.2, 106.8, -6.2, 106.8), 0);
    });
  });

  group('RunTracker', () {
    late DateTime now;
    late RunTracker tracker;

    setUp(() {
      now = DateTime(2026, 12, 29, 6, 0);
      tracker = RunTracker(clock: () => now);
    });

    void maju(int detik) => now = now.add(Duration(seconds: detik));

    test('jarak bertambah saat bergerak', () {
      tracker.start();
      tracker.addPosition(-6.2, 106.8);
      maju(30);
      // 0,001 derajat ke utara ≈ 111 m dalam 30 detik
      tracker.addPosition(-6.199, 106.8);
      expect(tracker.distanceM, closeTo(111, 2));
      expect(tracker.elapsedS, 30);
    });

    test('titik akurasi buruk diabaikan', () {
      tracker.start();
      expect(tracker.addPosition(-6.2, 106.8, accuracyM: 60), isFalse);
      expect(tracker.points, isEmpty);
    });

    test('lompatan GPS ditolak', () {
      tracker.start();
      tracker.addPosition(-6.2, 106.8);
      maju(3);
      // 0,002 derajat ≈ 222 m dalam 3 detik = 74 m/s, tidak masuk akal
      expect(tracker.addPosition(-6.198, 106.8), isFalse);
      expect(tracker.distanceM, 0);
    });

    test('getaran saat diam tidak menambah jarak', () {
      tracker.start();
      tracker.addPosition(-6.2, 106.8);
      maju(5);
      // geser ~1 meter saja
      expect(tracker.addPosition(-6.199991, 106.8), isFalse);
      expect(tracker.distanceM, 0);
    });

    test('waktu jeda tidak dihitung', () {
      tracker.start();
      maju(60);
      tracker.pause();
      maju(300); // jeda 5 menit
      tracker.resume();
      maju(60);
      expect(tracker.elapsedS, 120);
    });

    test('setelah jeda titik pertama tidak menambah jarak', () {
      tracker.start();
      tracker.addPosition(-6.2, 106.8);
      maju(30);
      tracker.addPosition(-6.199, 106.8);
      final sebelum = tracker.distanceM;
      tracker.pause();
      maju(120);
      tracker.resume();
      // sudah jalan jauh saat jeda, titik ini patokan baru saja
      tracker.addPosition(-6.19, 106.8);
      expect(tracker.distanceM, sebelum);
    });

    test('split kilometer tercatat', () {
      tracker.start();
      var lat = -6.2;
      tracker.addPosition(lat, 106.8);
      // 10 langkah x ~111 m = ~1110 m, tiap langkah 35 detik
      for (var i = 0; i < 10; i++) {
        maju(35);
        lat += 0.001;
        tracker.addPosition(lat, 106.8);
      }
      expect(tracker.distanceM, greaterThan(1000));
      expect(tracker.completedSplits.length, 1);
      expect(tracker.completedSplits.first.km, 1);
      expect(tracker.kmMarkers.length, 1);
      // split terakhir belum penuh
      expect(tracker.splits.length, 2);
      expect(tracker.splits.last.isPartial, isTrue);
    });

    test('pace rata-rata', () {
      tracker.start();
      tracker.addPosition(-6.2, 106.8);
      maju(350);
      // ~1000 m dalam 350 detik -> pace sekitar 350 dtk/km
      tracker.addPosition(-6.191, 106.8);
      expect(tracker.avgPaceS, closeTo(350, 15));
    });
  });

  group('model', () {
    test('RunSummary dari JSON server', () {
      final run = RunSummary.fromJson({
        'id': 1,
        'started_at': '2026-12-21T23:15:00Z',
        'finished_at': '2026-12-21T23:30:00Z',
        'distance_m': 2150,
        'duration_s': 760,
        'avg_pace_s': 353,
        'start_label': 'Jl. Anggrek',
        'splits': [
          {'km': 1, 'distance_m': 1000, 'duration_s': 352},
        ],
        'preview': [
          [-6.2, 106.8],
          [-6.199, 106.8],
        ],
      });
      expect(run.distanceM, 2150);
      expect(run.splits.first.durationS, 352);
      expect(run.preview.length, 2);
    });

    test('NewRun ke JSON pakai UTC', () {
      final run = NewRun(
        clientId: 'uid-1',
        startedAt: DateTime(2026, 12, 29, 6, 15),
        finishedAt: DateTime(2026, 12, 29, 6, 45),
        distanceM: 5020,
        durationS: 1752,
        splits: const [],
        points: const [RunPoint(-6.2, 106.8, 0)],
      );
      final json = run.toJson();
      expect(json['client_id'], 'uid-1');
      expect((json['started_at'] as String).endsWith('Z'), isTrue);
      expect(json['points'], [
        [-6.2, 106.8, 0]
      ]);
    });
  });
}
