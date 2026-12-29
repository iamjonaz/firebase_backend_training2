import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;

import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/run.dart';
import 'package:firebase_backend_training/services/location_service.dart';
import 'package:firebase_backend_training/services/run_tracker.dart';
import 'package:firebase_backend_training/widgets/run_widgets.dart';

/// [Materi 12] Layar pelacak lari: Siap lari → Sedang lari → Jeda →
/// Ringkasan, semua dalam satu halaman mengikuti status RunTracker.
class RunScreen extends StatefulWidget {
  const RunScreen({super.key});

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  final _tracker = RunTracker();
  final _mapController = MapController();
  StreamSubscription<Position>? _gpsSub;
  Timer? _ticker;
  LatLng? _current;
  String? _street;
  String? _error;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _prepare() async {
    final err = await LocationService.ensurePermission();
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final pos = await LocationService.currentPosition();
    if (!mounted || pos == null) return;
    setState(() => _current = LatLng(pos.latitude, pos.longitude));
    _mapController.move(_current!, 17);
    _updateStreet(pos.latitude, pos.longitude);
  }

  Future<void> _updateStreet(double lat, double lng) async {
    final name = await LocationService.streetName(lat, lng);
    if (mounted && name != null) setState(() => _street = name);
  }

  void _start() {
    _tracker.start();
    _gpsSub = LocationService.positionStream().listen(
      (pos) {
        _tracker.addPosition(pos.latitude, pos.longitude,
            accuracyM: pos.accuracy);
        if (!mounted) return;
        setState(() => _current = LatLng(pos.latitude, pos.longitude));
        if (_tracker.status == RunStatus.lari) {
          _mapController.move(_current!, _mapController.camera.zoom);
        }
      },
      onError: (e) {
        if (mounted) setState(() => _error = 'GPS bermasalah: $e');
      },
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  void _pause() {
    _tracker.pause();
    setState(() {});
  }

  void _resume() {
    _tracker.resume();
    setState(() {});
  }

  void _finish() {
    _tracker.finish();
    _gpsSub?.cancel();
    _ticker?.cancel();
    setState(() {});
  }

  Future<void> _save() async {
    if (_saving || _saved) return;
    setState(() => _saving = true);
    try {
      await ApiService.saveRun(NewRun(
        clientId:
            'uid-${_tracker.startedAt!.millisecondsSinceEpoch}',
        startedAt: _tracker.startedAt!,
        finishedAt: _tracker.finishedAt ?? DateTime.now(),
        distanceM: _tracker.distanceM.round(),
        durationS: _tracker.elapsedS.round(),
        startLabel: _street,
        splits: _tracker.splits,
        points: _tracker.points,
      ));
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lari tersimpan ke riwayat')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _tracker.status;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (status) {
          RunStatus.siap => 'Siap lari',
          RunStatus.lari => 'Sedang lari',
          RunStatus.jeda => 'Jeda',
          RunStatus.selesai => 'Ringkasan',
        }),
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: RunMap(
              points: _tracker.points,
              kmMarkers: _tracker.kmMarkers,
              current: _current,
              controller: _mapController,
            ),
          ),
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: _buildPanel(status),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel(RunStatus status) {
    if (_error != null && status == RunStatus.siap) {
      return Column(
        children: [
          const Icon(Icons.location_off, size: 56, color: Colors.grey),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () {
              setState(() => _error = null);
              _prepare();
            },
            child: const Text('Coba lagi'),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (_street != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.place, size: 18, color: RunColors.primary),
              const SizedBox(width: 4),
              Flexible(child: Text(_street!, overflow: TextOverflow.ellipsis)),
            ],
          ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            RunStat(
              value: formatJarak(_tracker.distanceM),
              label: 'km',
            ),
            RunStat(
              value: formatDurasi(_tracker.elapsedS),
              label: 'waktu',
            ),
            RunStat(
              value: formatPace(
                  status == RunStatus.lari
                      ? _tracker.currentPaceS
                      : _tracker.avgPaceS),
              label: status == RunStatus.lari ? 'pace kini /km' : 'pace /km',
            ),
          ],
        ),
        const SizedBox(height: 24),
        ..._buildButtons(status),
        if (status == RunStatus.selesai) ...[
          const SizedBox(height: 24),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Pace tiap kilometer',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 8),
          SplitBars(splits: _tracker.splits),
        ],
      ],
    );
  }

  List<Widget> _buildButtons(RunStatus status) {
    switch (status) {
      case RunStatus.siap:
        return [
          RunButton(
            label: 'Start',
            icon: Icons.play_arrow,
            color: RunColors.primary,
            onPressed: _current == null ? null : _start,
          ),
          if (_current == null) ...[
            const SizedBox(height: 12),
            const Text('Mencari sinyal GPS…',
                style: TextStyle(color: Colors.grey)),
          ],
        ];
      case RunStatus.lari:
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RunButton(
                label: 'Jeda',
                icon: Icons.pause,
                color: Colors.orange,
                onPressed: _pause,
              ),
              const SizedBox(width: 16),
              RunButton(
                label: 'Finish',
                icon: Icons.stop,
                color: RunColors.accent,
                onPressed: _finish,
              ),
            ],
          ),
        ];
      case RunStatus.jeda:
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RunButton(
                label: 'Lanjut',
                icon: Icons.play_arrow,
                color: RunColors.primary,
                onPressed: _resume,
              ),
              const SizedBox(width: 16),
              RunButton(
                label: 'Finish',
                icon: Icons.stop,
                color: RunColors.accent,
                onPressed: _finish,
              ),
            ],
          ),
        ];
      case RunStatus.selesai:
        final tooShort = _tracker.distanceM < 10;
        return [
          if (tooShort)
            const Text(
              'Jarak terlalu pendek (< 10 m), tidak bisa disimpan.',
              style: TextStyle(color: Colors.grey),
            )
          else
            RunButton(
              label: _saved ? 'Tersimpan' : (_saving ? 'Menyimpan…' : 'Simpan'),
              icon: _saved ? Icons.check : Icons.save,
              color: RunColors.primary,
              onPressed: (_saving || _saved) ? null : _save,
            ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kembali ke Dashboard'),
          ),
        ];
    }
  }
}
