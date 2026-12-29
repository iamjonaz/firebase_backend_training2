import 'package:flutter/material.dart';

import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/run.dart';
import 'package:firebase_backend_training/screens/run_detail_screen.dart';
import 'package:firebase_backend_training/widgets/run_widgets.dart';

/// [Materi 12] Riwayat lari saya: total di kepala, daftar di bawah,
/// muat halaman berikutnya dengan pagination (?before_id=).
class RunHistoryScreen extends StatefulWidget {
  const RunHistoryScreen({super.key});

  @override
  State<RunHistoryScreen> createState() => _RunHistoryScreenState();
}

class _RunHistoryScreenState extends State<RunHistoryScreen> {
  final List<RunSummary> _items = [];
  RunTotals _totals = const RunTotals();
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ApiService.getRuns();
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _totals = page.totals;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _items.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ApiService.getRuns(beforeId: _items.last.id);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _openDetail(RunSummary run) async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => RunDetailScreen(runId: run.id)),
    );
    if (deleted == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Lari')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                            onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildTotals(),
                      const SizedBox(height: 16),
                      if (_items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 48),
                          child: Column(
                            children: [
                              Icon(Icons.directions_run,
                                  size: 64, color: Colors.grey),
                              SizedBox(height: 12),
                              Text('Belum ada riwayat lari.\nYuk lari pertama!',
                                  textAlign: TextAlign.center),
                            ],
                          ),
                        )
                      else ...[
                        for (final run in _items) _buildTile(run),
                        if (_hasMore)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: OutlinedButton(
                              onPressed: _loadingMore ? null : _loadMore,
                              child: Text(_loadingMore
                                  ? 'Memuat…'
                                  : 'Muat lebih banyak'),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildTotals() {
    return Card(
      color: RunColors.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _totalStat(formatJarak(_totals.totalDistanceM), 'total km'),
            _totalStat('${_totals.totalRuns}', 'kali lari'),
            _totalStat(formatJarak(_totals.weekDistanceM), 'km minggu ini'),
          ],
        ),
      ),
    );
  }

  Widget _totalStat(String value, String label) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ],
    );
  }

  Widget _buildTile(RunSummary run) {
    return Card(
      child: ListTile(
        leading: RouteSketch(points: run.preview),
        title: Text(
          '${formatJarak(run.distanceM)} km • ${formatDurasi(run.durationS)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${formatTanggalLari(run.startedAt)} ${formatJamLari(run.startedAt)}'
          '${run.startLabel != null ? ' • ${run.startLabel}' : ''}\n'
          'Pace ${formatPace(run.avgPaceS)} /km',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openDetail(run),
      ),
    );
  }
}
