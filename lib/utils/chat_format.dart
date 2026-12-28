/// [Materi 10] Format waktu untuk tampilan chat (tanpa package tambahan).
library;

const _bulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _dua(int n) => n.toString().padLeft(2, '0');

bool _hariSama(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "14:05" — jam di dalam gelembung pesan.
String formatJam(DateTime t) => '${_dua(t.hour)}:${_dua(t.minute)}';

/// Waktu di daftar chat: "14:05" (hari ini), "Kemarin", atau "21/12/26".
String formatWaktuDaftar(DateTime t, {DateTime? now}) {
  now ??= DateTime.now();
  if (_hariSama(t, now)) return formatJam(t);
  if (_hariSama(t, now.subtract(const Duration(days: 1)))) return 'Kemarin';
  return '${_dua(t.day)}/${_dua(t.month)}/${_dua(t.year % 100)}';
}

/// Label pemisah tanggal di ruang chat: "Hari ini", "Kemarin", "21 Desember 2026".
String formatLabelTanggal(DateTime t, {DateTime? now}) {
  now ??= DateTime.now();
  if (_hariSama(t, now)) return 'Hari ini';
  if (_hariSama(t, now.subtract(const Duration(days: 1)))) return 'Kemarin';
  return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
}

/// Apakah dua waktu berada di hari yang sama?
bool hariSama(DateTime a, DateTime b) => _hariSama(a, b);

/// "Online" kalau aktif < 60 detik, selain itu "terakhir dilihat ...".
String formatStatusOnline(DateTime? lastSeen, {DateTime? now}) {
  if (lastSeen == null) return '';
  now ??= DateTime.now();
  final selisih = now.difference(lastSeen);
  if (selisih.inSeconds < 60) return 'Online';
  if (_hariSama(lastSeen, now)) {
    return 'terakhir dilihat hari ini ${formatJam(lastSeen)}';
  }
  if (_hariSama(lastSeen, now.subtract(const Duration(days: 1)))) {
    return 'terakhir dilihat kemarin ${formatJam(lastSeen)}';
  }
  return 'terakhir dilihat ${formatLabelTanggal(lastSeen, now: now)}';
}