import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warungkuh_pos/api/api_client.dart';
import 'package:warungkuh_pos/api/auth_repository.dart';

import 'helpers/secure_storage_mock.dart';

void main() {
  mockSecureStorage();

  Map<String, Object?> userJson(int id, String nama, String provider) => {
        'id': id,
        'nama': nama,
        'username': null,
        'email': '$nama@example.com',
        'role': 'konsumen',
        'provider': provider,
      };

  test('loginWithGoogle: kirim idToken, token sesi tersimpan', () async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final repo = AuthRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          paths.add(req.url.path);
          bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'token': 'tok-g',
              'user': userJson(9, 'Budi Google', 'google'),
            }),
            200,
          );
        }),
      ),
    );
    expect(await repo.loginWithGoogle('id-token-g'), isTrue);
    expect(paths.single, '/auth/google');
    expect(bodies.single['idToken'], 'id-token-g');
    expect((await repo.profile()).nama, 'Budi Google');
  });

  test('loginWithFacebook: kirim accessToken, token sesi tersimpan', () async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final repo = AuthRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          paths.add(req.url.path);
          bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'token': 'tok-fb',
              'user': userJson(10, 'Sari FB', 'facebook'),
            }),
            200,
          );
        }),
      ),
    );
    expect(await repo.loginWithFacebook('fb-token'), isTrue);
    expect(paths.single, '/auth/facebook');
    expect(bodies.single['accessToken'], 'fb-token');
  });

  test('googleClientId: fallback ambil dari GET /auth/config bila dart-define kosong', () async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    final repo = AuthRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          paths.add(req.url.path);
          return http.Response(
            jsonEncode({'googleClientId': 'web-client.apps.googleusercontent.com'}),
            200,
          );
        }),
      ),
    );
    expect(await repo.googleClientId(), 'web-client.apps.googleusercontent.com');
    expect(paths.single, '/auth/config');
  });

  test('googleClientId: offline tanpa server -> kosong', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await AuthRepository().googleClientId(), '');
  });

  test('login sosial tanpa API_BASE_URL: ditolak dengan pesan', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = AuthRepository();
    await expectLater(
      repo.loginWithGoogle('id-token'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Login sosial butuh koneksi ke server')),
    );
  });
}
