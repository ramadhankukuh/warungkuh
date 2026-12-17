import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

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

/// Login user memakai Shared Preferences.
///
/// Catatan: password disimpan apa adanya karena ini tugas kuliah.
/// Untuk aplikasi produksi gunakan hashing + secure storage.
class AuthService {
  AuthService._();

  static const _kNama = 'nama_lengkap';
  static const _kUser = 'username';
  static const _kPass = 'password';
  static const _kLogged = 'is_logged_in';
  static const _kRole = 'role';
  static const _kAccounts = 'accounts_v1';

  /// Akun admin bawaan untuk demo lokal.
  static const String adminUsername = 'admin';
  static const String adminPassword = 'admin123';

  static Future<List<AccountRecord>> _loadAccounts() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kAccounts);
    if (raw == null || raw.isEmpty) return <AccountRecord>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => AccountRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <AccountRecord>[];
    }
  }

  static Future<void> _saveAccounts(List<AccountRecord> accounts) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _kAccounts,
      jsonEncode(accounts.map((e) => e.toJson()).toList()),
    );
  }

  static Future<bool> hasAccount() async {
    final p = await SharedPreferences.getInstance();
    if (p.containsKey(_kUser) && p.containsKey(_kPass)) return true;
    final accounts = await _loadAccounts();
    return accounts.isNotEmpty;
  }

  /// Semua akun konsumen yang terdaftar (dipakai halaman admin).
  static Future<List<AccountRecord>> registeredAccounts() =>
      _loadAccounts();

  static Future<void> register({
    required String nama,
    required String username,
    required String password,
  }) async {
    final p = await SharedPreferences.getInstance();
    final accounts = await _loadAccounts();
    accounts.removeWhere((a) => a.username == username);
    accounts.add(
      AccountRecord(nama: nama, username: username, password: password),
    );
    await _saveAccounts(accounts);

    await p.setString(_kNama, nama);
    await p.setString(_kUser, username);
    await p.setString(_kPass, password);
    await p.setString(_kRole, 'konsumen');
    await p.setBool(_kLogged, false);
  }

  static Future<bool> login(String username, String password) async {
    final p = await SharedPreferences.getInstance();

    if (username == adminUsername && password == adminPassword) {
      await p.setString(_kNama, 'Admin WarungKuh');
      await p.setString(_kUser, adminUsername);
      await p.setString(_kPass, adminPassword);
      await p.setString(_kRole, 'admin');
      await p.setBool(_kLogged, true);
      return true;
    }

    final accounts = await _loadAccounts();
    AccountRecord? match;
    for (final a in accounts) {
      if (a.username == username && a.password == password) {
        match = a;
        break;
      }
    }
    // Kompatibilitas dengan akun lama yang tersimpan tanpa daftar akun.
    if (match == null &&
        p.getString(_kUser) == username &&
        p.getString(_kPass) == password) {
      match = AccountRecord(
        nama: p.getString(_kNama) ?? 'Konsumen',
        username: username,
        password: password,
      );
    }
    if (match == null) return false;

    await p.setString(_kNama, match.nama);
    await p.setString(_kUser, match.username);
    await p.setString(_kPass, match.password);
    await p.setString(_kRole, match.role);
    await p.setBool(_kLogged, true);
    return true;
  }

  static Future<bool> isLoggedIn() async {
    final p = await SharedPreferences.getInstance();
    final logged = p.getBool(_kLogged) ?? false;
    return logged && p.containsKey(_kUser) && p.containsKey(_kPass);
  }

  static Future<String> role() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kRole) ?? 'konsumen';
  }

  static Future<bool> isAdmin() async => (await role()) == 'admin';

  static Future<void> logout() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kLogged, false);
  }

  static Future<UserProfile> profile() async {
    final p = await SharedPreferences.getInstance();
    return UserProfile(
      nama: p.getString(_kNama) ?? 'Konsumen',
      username: p.getString(_kUser) ?? '',
      role: p.getString(_kRole) ?? 'konsumen',
    );
  }

  static Future<void> updateCredentials({
    required String username,
    required String password,
  }) async {
    final p = await SharedPreferences.getInstance();
    final oldUsername = p.getString(_kUser) ?? '';
    final nama = p.getString(_kNama) ?? 'Konsumen';

    final accounts = await _loadAccounts();
    accounts.removeWhere(
      (a) => a.username == oldUsername || a.username == username,
    );
    accounts.add(
      AccountRecord(nama: nama, username: username, password: password),
    );
    await _saveAccounts(accounts);

    await p.setString(_kUser, username);
    await p.setString(_kPass, password);
  }
}
