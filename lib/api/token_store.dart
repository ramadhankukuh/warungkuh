import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token sesi (JWT) disimpan di secure storage, bukan SharedPreferences.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kToken = 'wk_token';

  Future<String?> read() => _storage.read(key: _kToken);

  Future<void> write(String token) => _storage.write(key: _kToken, value: token);

  Future<void> clear() => _storage.delete(key: _kToken);
}
