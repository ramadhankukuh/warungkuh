import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warungkuh_pos/api/api_client.dart';
import 'package:warungkuh_pos/api/auth_repository.dart';
import 'package:warungkuh_pos/api/token_store.dart';

import 'helpers/secure_storage_mock.dart';

void main() {
  mockSecureStorage();

  AuthRepository repoMockApi() {
    final client = MockClient((req) async {
      final path = req.url.path;
      if (path == '/auth/login') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['username'] == 'admin' && body['password'] == 'admin123') {
          return http.Response(
            jsonEncode({
              'token': 'tok-admin',
              'user': {
                'id': 1,
                'nama': 'Admin WarungKuh',
                'username': 'admin',
                'role': 'admin',
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'error': 'Username atau password salah'}),
          401,
        );
      }
      if (path == '/auth/register') {
        return http.Response(
          jsonEncode({'user': {'id': 2, 'nama': 'Rama', 'username': 'rama', 'role': 'konsumen'}}),
          201,
        );
      }
      if (path == '/me') {
        return http.Response(
          jsonEncode({'user': {'id': 1, 'nama': 'Admin WarungKuh', 'username': 'admin', 'role': 'admin'}}),
          200,
        );
      }
      return http.Response(jsonEncode({'error': 'Data tidak ditemukan'}), 404);
    });
    return AuthRepository(
      client: ApiClient(baseUrl: 'http://tes.local', client: client),
    );
  }

  test('login via API: token tersimpan & profil ke cache', () async {
    SharedPreferences.setMockInitialValues({});
    final tokens = TokenStore();
    final repo = AuthRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['username'] == 'admin' && body['password'] == 'admin123') {
            return http.Response(
              jsonEncode({
                'token': 'tok-admin',
                'user': {
                  'id': 1,
                  'nama': 'Admin WarungKuh',
                  'username': 'admin',
                  'role': 'admin',
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({'error': 'Username atau password salah'}),
            401,
          );
        }),
      ),
      tokens: tokens,
    );
    expect(await repo.login('admin', 'admin123'), isTrue);
    expect(await tokens.read(), 'tok-admin');
    final profil = await repo.profile();
    expect(profil.isAdmin, isTrue);
    expect(await repo.isLoggedIn(), isTrue);
  });

  test('login via API salah: pesan error dari server', () async {
    SharedPreferences.setMockInitialValues({});
    await expectLater(
      repoMockApi().login('admin', 'salah'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Username atau password salah')),
    );
  });

  test('register via API tidak melempar bila sukses', () async {
    SharedPreferences.setMockInitialValues({});
    await repoMockApi().register(nama: 'Rama', username: 'rama', password: 'password123');
  });

  test('mode offline: login tetap lewat SharedPreferences tanpa admin bawaan', () async {
    SharedPreferences.setMockInitialValues({
      'accounts_v1':
          '[{"nama":"Rama","username":"rama","password":"password123","role":"konsumen"}]',
    });
    final repo = AuthRepository(); // baseUrl kosong -> offline
    expect(await repo.login('rama', 'password123'), isTrue);
    expect(await repo.login('admin', 'admin123'), isFalse);
    expect(await repo.login('rama', 'salah'), isFalse);
  });

  test('updateCredentials via API memperbarui cache profil', () async {
    SharedPreferences.setMockInitialValues({});
    final tokens = TokenStore();
    await tokens.write('tok-admin');
    final client = MockClient((req) async {
      if (req.url.path == '/me') {
        return http.Response(
          jsonEncode({
            'user': {'id': 1, 'nama': 'Admin WarungKuh', 'username': 'admin2', 'role': 'admin'},
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'error': 'x'}), 404);
    });
    final repo = AuthRepository(
      client: ApiClient(baseUrl: 'http://tes.local', client: client),
      tokens: tokens,
    );
    await repo.updateCredentials(username: 'admin2', password: 'passwordBaru');
    expect((await repo.profile()).username, 'admin2');
  });
}
