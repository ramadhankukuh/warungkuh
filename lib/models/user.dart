/// Profil user yang dipakai lintas layar.
class UserProfile {
  final String nama;
  final String username;
  final String role;

  const UserProfile({
    required this.nama,
    required this.username,
    this.role = 'konsumen',
  });

  bool get isAdmin => role == 'admin';
}

/// Satu akun terdaftar (dipakai halaman admin & mode offline).
class AccountRecord {
  final String nama;
  final String username;
  final String password;
  final String role;

  const AccountRecord({
    required this.nama,
    required this.username,
    required this.password,
    this.role = 'konsumen',
  });

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'username': username,
        'password': password,
        'role': role,
      };

  factory AccountRecord.fromJson(Map<String, dynamic> json) => AccountRecord(
        nama: (json['nama'] ?? '') as String,
        username: (json['username'] ?? '') as String,
        password: (json['password'] ?? '') as String,
        role: (json['role'] ?? 'konsumen') as String,
      );
}
