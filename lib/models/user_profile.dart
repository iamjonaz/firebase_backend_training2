/// Model data user dari backend (tabel `users` di MySQL).
class UserProfile {
  final int id;
  final String email;
  final String? name;
  final String? nim;
  final String? prodi;
  final int? angkatan;
  final String? phone;
  final String? photoUrl;
  final String role;
  final DateTime? lastLoginAt;
  const UserProfile({
    required this.id,
    required this.email,
    this.name,
    this.nim,
    this.prodi,
    this.angkatan,
    this.phone,
    this.photoUrl,
    required this.role,
    this.lastLoginAt,
  });

  /// JSON (Map) → objek Dart
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as int,
      email: json['email'] as String,
      name: json['name'] as String?,
      nim: json['nim'] as String?,
      prodi: json['prodi'] as String?,
      angkatan: json['angkatan'] as int?,
      phone: json['phone'] as String?,
      photoUrl: json['photo_url'] as String?,
      role: json['role'] as String? ?? 'mahasiswa',
      lastLoginAt: json['last_login_at'] == null
          ? null
          : DateTime.parse(json['last_login_at'] as String),
    );
  }

  /// Profil dianggap lengkap jika NIM & prodi sudah diisi.
  bool get isComplete => nim != null && prodi != null;
  String get displayName => name ?? email;
}