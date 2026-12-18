import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../env.dart' as env;
import 'api_client.dart';
import 'token_store.dart';

/// Sumber data auth: backend bila API_BASE_URL di-set,
/// selain itu fallback SharedPreferences (mode offline/demo tanpa server).
class AuthRepository {
  AuthRepository({ApiClient? client, TokenStore? tokens})
      : _client = client ?? ApiClient(),
        _tokens = tokens ?? TokenStore();

  /// Bisa diganti pada test untuk memasang MockClient.
  static AuthRepository instance = AuthRepository();

  final ApiClient _client;
  final TokenStore _tokens;

  static const _kNama = 'nama_lengkap';
  static const _kUser = 'username';
  static const _kPass = 'password';
  static const _kLogged = 'is_logged_in';
  static const _kRole = 'role';
  static const _kAccounts = 'accounts_v1';

  bool get _aktif => _client.aktif;

  // ---- Jalur backend ----

  Future<void> register({
    required String nama,
    required String username,
    required String password,
  }) async {
    if (!_aktif) return _registerLokal(nama: nama, username: username, password: password);
    await _client.postJson('/auth/register', {
      'nama': nama,
      'username': username,
      'password': password,
    });
  }

  /// Sukses -> true. Kredensial salah/server gagal -> ApiException dengan pesan.
  Future<bool> login(String username, String password) async {
    if (!_aktif) return _loginLokal(username, password);
    final data = await _client.postJson(
      '/auth/login',
      {'username': username, 'password': password},
    );
    return _loginData(data);
  }

  /// Client ID Google (audience ID token) untuk `google_sign_in`.
  /// Utamakan yang di-compile via --dart-define; bila kosong, ambil dari
  /// konfigurasi publik backend (`GET /auth/config`) supaya cukup isi sekali.
  Future<String> googleClientId() async {
    if (env.googleServerClientId.isNotEmpty) return env.googleServerClientId;
    if (!_aktif) return '';
    try {
      final data = await _client.getJson('/auth/config');
      return (data['googleClientId'] as String?) ?? '';
    } on ApiException {
      return '';
    }
  }

  /// Login dengan ID token Google (diverifikasi di server).
  Future<bool> loginWithGoogle(String idToken) async {
    if (!_aktif) throw ApiException('Login sosial butuh koneksi ke server');
    return _loginData(await _client.postJson('/auth/google', {'idToken': idToken}));
  }

  /// Login dengan access token Facebook (diverifikasi di server).
  Future<bool> loginWithFacebook(String accessToken) async {
    if (!_aktif) throw ApiException('Login sosial butuh koneksi ke server');
    return _loginData(
      await _client.postJson('/auth/facebook', {'accessToken': accessToken}),
    );
  }

  Future<bool> _loginData(dynamic data) async {
    final user = data['user'] as Map<String, dynamic>;
    await _tokens.write(data['token'] as String);
    await _simpanProfil(user);
    return true;
  }

  Future<bool> isLoggedIn() async {
    final p = await SharedPreferences.getInstance();
    final logged = p.getBool(_kLogged) ?? false;
    if (!_aktif) return logged && p.containsKey(_kUser);
    final token = await _tokens.read();
    return logged && token != null;
  }

  Future<String> role() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kRole) ?? 'konsumen';
  }

  Future<bool> isAdmin() async => (await role()) == 'admin';

  Future<void> logout() async {
    await _tokens.clear();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kLogged, false);
  }

  Future<UserProfile> profile() async {
    final p = await SharedPreferences.getInstance();
    return UserProfile(
      nama: p.getString(_kNama) ?? 'Konsumen',
      username: p.getString(_kUser) ?? '',
      role: p.getString(_kRole) ?? 'konsumen',
    );
  }

  Future<void> updateCredentials({
    required String username,
    required String password,
  }) async {
    if (!_aktif) return _updateLokal(username: username, password: password);
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.putJson(
      '/me',
      {'username': username, 'password': password},
      token: token,
    );
    await _simpanProfil(data['user'] as Map<String, dynamic>);
  }

  /// Semua akun terdaftar (untuk halaman admin kelola konsumen).
  Future<List<AccountRecord>> registeredAccounts() async {
    if (_aktif) {
      try {
        final token = await _tokens.read();
        if (token != null) {
          final data = await _client.getJson('/admin/customers', token: token);
          final list = (data['customers'] as List).cast<Map<String, dynamic>>();
          return list
              .map((j) => AccountRecord(
                    nama: (j['nama'] ?? '') as String,
                    username: (j['username'] ?? '') as String,
                    password: '-',
                    role: (j['role'] ?? 'konsumen') as String,
                  ))
              .toList();
        }
      } on ApiException {
        // Server tidak terjangkau -> jatuh ke data lokal di bawah.
      }
    }
    return _loadAccounts();
  }

  Future<void> _simpanProfil(Map<String, dynamic> user) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kNama, (user['nama'] ?? '') as String);
    await p.setString(_kUser, (user['username'] ?? '') as String);
    await p.setString(_kRole, (user['role'] ?? 'konsumen') as String);
    await p.setBool(_kLogged, true);
  }

  // ---- Fallback lokal (SharedPreferences) ----

  Future<List<AccountRecord>> _loadAccounts() async {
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

  Future<void> _saveAccounts(List<AccountRecord> accounts) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _kAccounts,
      jsonEncode(accounts.map((e) => e.toJson()).toList()),
    );
  }

  Future<bool> hasAccount() async {
    final p = await SharedPreferences.getInstance();
    if (p.containsKey(_kUser) && p.containsKey(_kPass)) return true;
    return _loadAccounts().then((a) => a.isNotEmpty);
  }

  Future<void> _registerLokal({
    required String nama,
    required String username,
    required String password,
  }) async {
    final p = await SharedPreferences.getInstance();
    final accounts = await _loadAccounts();
    accounts.removeWhere((a) => a.username == username);
    accounts.add(AccountRecord(nama: nama, username: username, password: password));
    await _saveAccounts(accounts);
    await p.setString(_kNama, nama);
    await p.setString(_kUser, username);
    await p.setString(_kPass, password);
    await p.setString(_kRole, 'konsumen');
    await p.setBool(_kLogged, false);
  }

  Future<bool> _loginLokal(String username, String password) async {
    final p = await SharedPreferences.getInstance();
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

  Future<void> _updateLokal({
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
    accounts.add(AccountRecord(nama: nama, username: username, password: password));
    await _saveAccounts(accounts);
    await p.setString(_kUser, username);
    await p.setString(_kPass, password);
  }
}
