import 'package:flutter/material.dart';
import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/user_profile.dart';

/// Halaman ubah profil → PUT /api/me
/// Mengembalikan UserProfile terbaru lewat Navigator.pop jika berhasil disimpan.
class ProfileScreen extends StatefulWidget {
  final UserProfile profile;
  const ProfileScreen({super.key, required this.profile});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _nim = TextEditingController(text: widget.profile.nim);
  late final _prodi = TextEditingController(text: widget.profile.prodi);
  late final _angkatan =
      TextEditingController(text: widget.profile.angkatan?.toString());
  late final _phone = TextEditingController(text: widget.profile.phone);
  bool _saving = false;
  String? _error;

  /// [Latihan C] Daftar prodi dari API (GET /api/prodi-list).
  /// null = masih dimuat; kalau gagal dimuat, _prodiFailed = true dan
  /// kolom prodi kembali jadi kolom ketik biasa (fallback).
  List<String>? _prodiOptions;
  bool _prodiFailed = false;
  String? _selectedProdi;

  /// Error per field dari server (422 / 409), contoh {"nim": "NIM sudah terdaftar"}
  Map<String, String> _serverErrors = {};

  @override
  void initState() {
    super.initState();
    _selectedProdi = widget.profile.prodi;
    _loadProdi();
  }

  /// [Latihan C] Ambil daftar prodi dari backend.
  Future<void> _loadProdi() async {
    try {
      final list = await ApiService.getProdiList();
      if (!mounted) return;
      setState(() {
        _prodiOptions = list;
        // Kalau prodi lama user tidak ada di daftar, tetap tampilkan
        // supaya nilainya tidak hilang dari dropdown.
        if (_selectedProdi != null && !_prodiOptions!.contains(_selectedProdi)) {
          _prodiOptions = [..._prodiOptions!, _selectedProdi!];
        }
      });
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat daftar prodi: $e');
      if (!mounted) return;
      setState(() => _prodiFailed = true);
    }
  }

  Future<void> _save() async {
    // 1. Validasi di sisi aplikasi dulu (hemat request)
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
      _serverErrors = {};
    });
    try {
      // 2. Kirim ke API
      final updated = await ApiService.updateProfile(
        name: _name.text.trim(),
        nim: _nim.text.trim(),
        // [Latihan C] prodi dari dropdown; kalau dropdown gagal dimuat,
        // pakai isi kolom ketik fallback.
        prodi: _prodiFailed
            ? _prodi.text.trim()
            : (_selectedProdi ?? ''),
        angkatan: int.tryParse(_angkatan.text.trim()),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil tersimpan')),
      );
      Navigator.pop(context, updated);
    } on ApiException catch (e) {
      // 3. Validasi di sisi server (misalnya NIM sudah dipakai orang lain)
      setState(() {
        _error = e.message;
        _serverErrors = e.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _nim, _prodi, _angkatan, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Wajib diisi' : null;

  /// [Latihan C] Kolom prodi: dropdown dari API, atau kolom ketik kalau
  /// daftar prodi gagal dimuat (misalnya backend mati).
  Widget _prodiField() {
    if (_prodiFailed) {
      return TextFormField(
        controller: _prodi,
        decoration: InputDecoration(
          labelText: 'Program Studi',
          border: const OutlineInputBorder(),
          errorText: _serverErrors['prodi'],
        ),
        validator: _required,
      );
    }
    final options = _prodiOptions;
    return DropdownButtonFormField<String>(
      key: ValueKey(options == null ? 'prodi-loading' : _selectedProdi),
      // Selama daftar belum dimuat, initialValue harus null (kalau diisi nilai
      // yang belum ada di items, Flutter error).
      initialValue: options == null ? null : _selectedProdi,
      decoration: InputDecoration(
        labelText: 'Program Studi',
        border: const OutlineInputBorder(),
        errorText: _serverErrors['prodi'],
      ),
      hint: Text(
        options == null ? 'Memuat daftar prodi...' : 'Pilih program studi',
      ),
      items: (options ?? [])
          .map((p) => DropdownMenuItem(value: p, child: Text(p)))
          .toList(),
      onChanged: (value) => setState(() => _selectedProdi = value),
      validator: _required,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Saya')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.profile.email,
                style: const TextStyle(color: Colors.grey),
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _name,
              decoration: InputDecoration(
                labelText: 'Nama lengkap',
                border: const OutlineInputBorder(),
                errorText: _serverErrors['name'],
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nim,
              decoration: InputDecoration(
                labelText: 'NIM',
                border: const OutlineInputBorder(),
                errorText: _serverErrors['nim'],
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            _prodiField(),
            const SizedBox(height: 12),
            TextFormField(
              controller: _angkatan,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Angkatan (contoh: 2024)',
                border: const OutlineInputBorder(),
                errorText: _serverErrors['angkatan'],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'No. HP',
                border: const OutlineInputBorder(),
                errorText: _serverErrors['phone'],
              ),
            ),
            const SizedBox(height: 24),
            _saving
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: const Text('Simpan'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
