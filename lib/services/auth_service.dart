import '../api/auth_repository.dart';
import '../models/user.dart';

export '../models/user.dart' show UserProfile, AccountRecord;

/// Fasad auth: method lama tetap ada, isi delegasi ke [AuthRepository]
/// (backend + token secure storage; fallback lokal saat offline).
class AuthService {
  AuthService._();

  static AuthRepository get _r => AuthRepository.instance;

  static Future<bool> hasAccount() => _r.hasAccount();

  /// Semua akun konsumen yang terdaftar (dipakai halaman admin).
  static Future<List<AccountRecord>> registeredAccounts() =>
      _r.registeredAccounts();

  static Future<void> register({
    required String nama,
    required String username,
    required String password,
  }) =>
      _r.register(nama: nama, username: username, password: password);

  /// Sukses -> true. Kredensial salah -> false. Server bermasalah -> ApiException.
  static Future<bool> login(String username, String password) =>
      _r.login(username, password);

  /// Login sosial: token diverifikasi server (docs/setup-auth.md).
  static Future<String> googleClientId() => _r.googleClientId();

  static Future<bool> loginWithGoogle(String idToken) =>
      _r.loginWithGoogle(idToken);

  static Future<bool> loginWithFacebook(String accessToken) =>
      _r.loginWithFacebook(accessToken);

  static Future<bool> isLoggedIn() => _r.isLoggedIn();

  static Future<String> role() => _r.role();

  static Future<bool> isAdmin() => _r.isAdmin();

  static Future<void> logout() => _r.logout();

  static Future<UserProfile> profile() => _r.profile();

  static Future<void> updateCredentials({
    required String username,
    required String password,
  }) =>
      _r.updateCredentials(username: username, password: password);
}
