import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import 'package:firebase_backend_training/models/run.dart';

/// [Materi 12] Widget pelacak lari: warna desain, peta OpenStreetMap,
/// gambar jalur kecil, batang pace, dan tombol besar.
class RunColors {
  RunColors._();
  static const primary = Color(0xFF0B6B45); // hijau
  static const accent = Color(0xFFE8450F); // oranye jalur
  static const ink = Color(0xFF14231C); // hitam kehijauan
  static const paper = Color(0xFFF7F8FA);
}

LatLng _ll(RunPoint p) => LatLng(p.lat, p.lng);

/// Peta OpenStreetMap dengan jalur, penanda km, dan posisi sekarang.
class RunMap extends StatelessWidget {
  final List<RunPoint> points;
  final List<RunPoint> kmMarkers;
  final LatLng? current;
  final MapController? controller;
  final bool follow;

  const RunMap({
    super.key,
    required this.points,
    this.kmMarkers = const [],
    this.current,
    this.controller,
    this.follow = false,
  });

  @override
  Widget build(BuildContext context) {
    final center = current ??
        (points.isNotEmpty ? _ll(points.last) : const LatLng(-6.2, 106.816666));
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 17,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.firebase_backend_training',
        ),
        if (points.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: points.map(_ll).toList(),
                strokeWidth: 5,
                color: RunColors.accent,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            if (points.isNotEmpty)
              Marker(
                point: _ll(points.first),
                width: 22,
                height: 22,
                child: const _Dot(color: RunColors.primary, icon: Icons.flag),
              ),
            for (var i = 0; i < kmMarkers.length; i++)
              Marker(
                point: _ll(kmMarkers[i]),
                width: 24,
                height: 24,
                child: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: RunColors.ink,
                    ),
                  ),
                ),
              ),
            if (current != null)
              Marker(
                point: current!,
                width: 22,
                height: 22,
                child: const _Dot(color: Colors.blue, icon: Icons.circle),
              ),
          ],
        ),
        const RichAttributionWidget(
          attributions: [
            TextSourceAttribution('© OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final IconData icon;
  const _Dot({required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Icon(icon, size: 12, color: Colors.white),
    );
  }
}

/// Gambar jalur kecil tanpa peta (untuk daftar Riwayat).
class RouteSketch extends StatelessWidget {
  final List<RunPoint> points;
  final double size;
  const RouteSketch({super.key, required this.points, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EAE3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: points.length < 2
          ? const Icon(Icons.route, color: Colors.grey)
          : CustomPaint(painter: _RoutePainter(points)),
    );
  }
}

class _RoutePainter extends CustomPainter {
  final List<RunPoint> points;
  _RoutePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final cosLat = math.cos(points.first.lat * math.pi / 180);
    final xy = points.map((p) => Offset(p.lng * cosLat, -p.lat)).toList();
    final minX = xy.map((p) => p.dx).reduce(math.min);
    final maxX = xy.map((p) => p.dx).reduce(math.max);
    final minY = xy.map((p) => p.dy).reduce(math.min);
    final maxY = xy.map((p) => p.dy).reduce(math.max);
    final span = math.max(maxX - minX, maxY - minY);
    if (span == 0) return;
    final pad = size.width * 0.12;
    final scale = (size.width - 2 * pad) / span;
    Offset map(Offset p) =>
        Offset(pad + (p.dx - minX) * scale, pad + (p.dy - minY) * scale);

    final path = Path()..moveTo(map(xy.first).dx, map(xy.first).dy);
    for (final p in xy.skip(1)) {
      path.lineTo(map(p).dx, map(p).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = RunColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(map(xy.first), 3.5, Paint()..color = RunColors.primary);
    canvas.drawCircle(map(xy.last), 3.5, Paint()..color = RunColors.ink);
  }

  @override
  bool shouldRepaint(covariant _RoutePainter old) => old.points != points;
}

/// Batang pace tiap kilometer (makin panjang = makin lambat).
class SplitBars extends StatelessWidget {
  final List<RunSplit> splits;
  const SplitBars({super.key, required this.splits});

  @override
  Widget build(BuildContext context) {
    if (splits.isEmpty) {
      return const Text('Belum sampai 1 km', style: TextStyle(color: Colors.grey));
    }
    final slowest = splits.map((s) => s.paceS).reduce(math.max);
    return Column(
      children: [
        for (final s in splits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Text(s.isPartial ? 'km ${s.km}*' : 'km ${s.km}'),
                ),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: slowest == 0 ? 0 : s.paceS / slowest,
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: RunColors.primary.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${formatPace(s.paceS)} /km'),
              ],
            ),
          ),
        if (splits.any((s) => s.isPartial))
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('* belum penuh 1 km',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
          ),
      ],
    );
  }
}

/// Angka besar dengan label di bawahnya (jarak / waktu / pace).
class RunStat extends StatelessWidget {
  final String value;
  final String label;
  const RunStat({super.key, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: Colors.grey)),
      ],
    );
  }
}

/// Tombol besar bulat untuk Start / Jeda / Lanjut / Finish.
class RunButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  const RunButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label, style: const TextStyle(fontSize: 18)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    );
  }
}
