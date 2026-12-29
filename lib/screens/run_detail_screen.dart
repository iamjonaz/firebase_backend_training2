import 'package:flutter/material.dart';

import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/run.dart';
import 'package:firebase_backend_training/widgets/run_widgets.dart';

/// [Materi 12] Detail satu lari: peta jalur lengkap, angka ringkasan,
/// pace tiap kilometer, dan tombol hapus.
class RunDetailScreen extends StatefulWidget {
  final int runId;
  const RunDetailScreen({super.key, required this.runId});

  @override
  State<RunDetailScreen> createState() => _RunDetailScreenState();
}

class _RunDetailScreenState extends State<RunDetailScreen> {
  late Future<RunDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.getRun(widget.runId);
  }

  Future<void> _delete(RunDetail run) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus lari ini?'),
        content: Text(
          '${formatJarak(run.distanceM)} km pada ${formatTanggalLari(run.startedAt)} '
          'akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await ApiService.deleteRun(run.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Lari dihapus')));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Lari')),
      body: FutureBuilder<RunDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(snapshot.error.toString(),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => setState(
                          () => _future = ApiService.getRun(widget.runId)),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            );
          }
          final run = snapshot.data!;
          return Column(
            children: [
              Expanded(
                flex: 5,
                child: RunMap(points: run.points),
              ),
              Expanded(
                flex: 4,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        '${formatTanggalLari(run.startedAt)} • '
                        '${formatJamLari(run.startedAt)}'
                        '${run.startLabel != null ? ' • ${run.startLabel}' : ''}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          RunStat(
                              value: formatJarak(run.distanceM), label: 'km'),
                          RunStat(
                              value: formatDurasi(run.durationS),
                              label: 'waktu'),
                          RunStat(
                              value: formatPace(run.avgPaceS),
                              label: 'pace /km'),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Pace tiap kilometer',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(height: 8),
                      SplitBars(splits: run.splits),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: () => _delete(run),
                        icon: const Icon(Icons.delete, color: Colors.red),
                        label: const Text('Hapus lari ini',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
