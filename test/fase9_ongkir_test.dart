import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rasaloka_pos/api/api_client.dart';
import 'package:rasaloka_pos/api/addresses_repository.dart';
import 'package:rasaloka_pos/api/shipping_repository.dart';
import 'package:rasaloka_pos/api/token_store.dart';
import 'package:rasaloka_pos/models/cart.dart';

import 'helpers/secure_storage_mock.dart';

void main() {
  mockSecureStorage();

  Cart cartKosong() => Cart();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'nama_lengkap': 'Rama',
      'username': 'rama',
      'role': 'konsumen',
      'is_logged_in': true,
    });
  });

  test('tarif dari backend ter-map ke OpsiPaket', () async {
    final tokens = TokenStore();
    await tokens.write('tok');
    final repo = ShippingRepository(
      tokens: tokens,
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          if (req.url.path == '/shipping/cost') {
            return http.Response(
              jsonEncode({
                'beratGram': 700,
                'options': [
                  {
                    'kurir': 'JNE',
                    'kode': 'jne',
                    'layanan': 'REG',
                    'deskripsi': 'Layanan Reguler',
                    'tarif': 9000,
                    'etd': '2-3 HARI',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'error': 'x'}), 404);
        }),
      ),
    );
    // Cart kosong cukup untuk mapping (berat dihitung server).
    final opsi = await repo.hitungOngkir(
      destinationId: 1234,
      cart: cartKosong(),
    );
    expect(opsi.single.id, 'jne-REG');
    expect(opsi.single.label, 'JNE · REG');
    expect(opsi.single.ongkir, 9000);
    expect(opsi.single.eta, 'ETD 2-3 HARI');
  });

  test('cari tujuan ter-map ke Destinasi', () async {
    final tokens = TokenStore();
    await tokens.write('tok');
    final paths = <String>[];
    final repo = ShippingRepository(
      tokens: tokens,
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          paths.add('${req.url.path}?${req.url.query}');
          return http.Response(
            jsonEncode({
              'destinations': [
                {'id': 1391, 'label': 'Bandungrejo, Mranggen, Demak'},
              ],
            }),
            200,
          );
        }),
      ),
    );
    final hasil = await repo.cariDestinasi('mranggen');
    expect(paths.single, '/shipping/destinations?q=mranggen');
    expect(hasil.single.idApi, 1391);
    expect(hasil.single.dariApi, isTrue);
    expect(hasil.single.label, contains('Bandungrejo'));
  });

  test('wilayah bertingkat ter-map ke Destinasi', () async {
    final tokens = TokenStore();
    await tokens.write('tok');
    final paths = <String>[];
    final repo = ShippingRepository(
      tokens: tokens,
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          paths.add('${req.url.path}?${req.url.query}');
          return http.Response(
            jsonEncode({
              'wilayah': [
                {'id': 12, 'nama': 'JAWA TENGAH'},
              ],
            }),
            200,
          );
        }),
      ),
    );
    final prov = await repo.ambilProvinsi();
    final kota = await repo.ambilKota(12);
    expect(paths, ['/shipping/provinces?', '/shipping/cities?provinceId=12']);
    expect(prov.single.idApi, 12);
    expect(prov.single.dariApi, isTrue);
    expect(kota.single.label, 'JAWA TENGAH');
  });

  test('daftar & simpan alamat ter-map benar', () async {
    final tokens = TokenStore();
    await tokens.write('tok');
    final bodies = <Map<String, dynamic>>[];
    final repo = AddressRepository(
      tokens: tokens,
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          if (req.url.path == '/addresses') {
            if (req.method == 'POST') {
              bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              return http.Response(jsonEncode({'id': 7, 'utama': true}), 201);
            }
            return http.Response(
              jsonEncode({
                'alamat': [
                  {
                    'id': 7,
                    'nama': 'Rama',
                    'telepon': '081234567890',
                    'alamat': 'Jl. Melati No. 5',
                    'destinationId': 5598,
                    'destinationLabel': 'SEMARANG TENGAH, KOTA SEMARANG, JAWA TENGAH',
                    'utama': true,
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'error': 'x'}), 404);
        }),
      ),
    );
    final daftar = await repo.daftar();
    expect(daftar.single.id, 7);
    expect(daftar.single.destinationId, 5598);
    expect(daftar.single.utama, isTrue);
    await repo.tambah(
      const Alamat(
        id: 0,
        nama: 'Rama',
        telepon: '081234567890',
        alamat: 'Jl. Melati No. 5',
        destinationId: 5598,
        destinationLabel: 'SEMARANG TENGAH',
        utama: false,
      ),
      jadiUtama: true,
    );
    expect(bodies.single['utama'], isTrue);
    expect(bodies.single['destinationId'], 5598);
  });

  test('server gagal -> ApiException (screen fallback ke tarif lokal)', () async {
    final tokens = TokenStore();
    await tokens.write('tok');
    final repo = ShippingRepository(
      tokens: tokens,
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async =>
            http.Response(jsonEncode({'error': 'Tarif ongkir sedang tidak tersedia'}), 502)),
      ),
    );
    await expectLater(
      repo.hitungOngkir(destinationId: 1234, cart: cartKosong()),
      throwsA(isA<ApiException>()),
    );
  });
}
