import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasaloka_pos/admin/admin_orders.dart';
import 'package:rasaloka_pos/api/admin_repository.dart';
import 'package:rasaloka_pos/api/api_client.dart';
import 'package:rasaloka_pos/api/token_store.dart';
import 'package:rasaloka_pos/theme/theme.dart';
import 'package:rasaloka_pos/utils/format.dart';
import 'package:rasaloka_pos/widgets/product_card.dart';

import 'helpers/secure_storage_mock.dart';

void main() {
  mockSecureStorage();

  setUp(() async {
    await TokenStore().write('tok');
  });

  test('parseWaktuServer: UTC tanpa Z dianggap UTC lalu dikonversi ke lokal',
      () {
    final d = parseWaktuServer('2026-12-18 10:30:00')!;
    expect(d.toUtc(), DateTime.utc(2026, 12, 18, 10, 30));
    expect(d, DateTime.utc(2026, 12, 18, 10, 30).toLocal());
    expect(
      parseWaktuServer('2026-12-18T10:30:00Z')!.toUtc(),
      DateTime.utc(2026, 12, 18, 10, 30),
    );
    expect(
      parseWaktuServer('2026-12-18T17:30:00+07:00')!.toUtc(),
      DateTime.utc(2026, 12, 18, 10, 30),
    );
    expect(parseWaktuServer(null), isNull);
    expect(parseWaktuServer(''), isNull);
    expect(parseWaktuServer('bukan tanggal'), isNull);
  });

  test('resolveGambarUrl: aset lokal, data URL, dan URL backend relatif', () {
    expect(
      resolveGambarUrl('assets/products/x.jpg', base: 'https://a.dev'),
      'assets/products/x.jpg',
    );
    expect(
      resolveGambarUrl('data:image/png;base64,AA==', base: 'https://a.dev'),
      'data:image/png;base64,AA==',
    );
    expect(
      resolveGambarUrl('/products/p1/gambar?v=abc', base: 'https://a.dev'),
      'https://a.dev/products/p1/gambar?v=abc',
    );
    expect(
      resolveGambarUrl('/products/p1/gambar?v=abc', base: 'https://a.dev/'),
      'https://a.dev/products/p1/gambar?v=abc',
    );
    expect(
      resolveGambarUrl('/products/p1/gambar?v=abc', base: ''),
      '/products/p1/gambar?v=abc',
    );
  });

  test('pesanan: filter status+jenis diteruskan & tanggal UTC -> lokal',
      () async {
    Uri? uri;
    final repo = AdminRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          uri = req.url;
          return http.Response(
            jsonEncode({
              'pesanan': [
                {
                  'id': 3,
                  'invoice': 'RL1812261',
                  'tanggal': '2026-12-18 10:30:00',
                  'konsumen': 'Rama',
                  'total': 5000,
                  'status': 'dibatalkan',
                  'metode': 'transfer',
                  'kanalBayar': 'transfer',
                  'kurir': null,
                  'layanan': null,
                  'tujuanLabel': 'Ambil di warung',
                  'alamat': '',
                  'noResi': null,
                  'buktiAda': false,
                },
              ],
            }),
            200,
          );
        }),
      ),
    );
    final items = await repo.pesanan(status: 'dibatalkan', jenis: 'ambil');
    expect(uri?.path, '/admin/orders');
    expect(uri?.queryParameters, {
      'status': 'dibatalkan',
      'jenis': 'ambil',
    });
    expect(items.single.dibatalkan, isTrue);
    expect(items.single.isPickup, isTrue);
    expect(items.single.tanggal.toUtc(), DateTime.utc(2026, 12, 18, 10, 30));
  });

  test('laporan periodik: tanggal UTC -> lokal', () async {
    final repo = AdminRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'transaksi': [
                {
                  'invoice': 'RL1812261',
                  'tanggal': '2026-12-18 10:30:00',
                  'total': 5000,
                  'konsumen': 'Rama',
                  'metode': 'transfer',
                  'status': 'diproses',
                },
              ],
              'pendapatan': 5000,
            }),
            200,
          );
        }),
      ),
    );
    final hasil = await repo.reports();
    expect(
      hasil.transaksi.single.time.toUtc(),
      DateTime.utc(2026, 12, 18, 10, 30),
    );
  });

  test('unggahGambarProduk: multipart dengan MIME gambar ke admin', () async {
    var path = '';
    var auth = '';
    var body = '';
    final repo = AdminRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          path = req.url.path;
          auth = req.headers['authorization'] ?? '';
          body = String.fromCharCodes(req.bodyBytes);
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      ),
    );
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2,
    ]);
    await repo.unggahGambarProduk('p7', png, 'foto.png');
    expect(path, '/admin/products/p7/gambar');
    expect(auth, 'Bearer tok');
    expect(body, contains('filename="foto.png"'));
    expect(body.toLowerCase(), contains('content-type: image/png'));
  });

  testWidgets('halaman Pesanan admin: chip status Dibatalkan + filter jenis',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const Scaffold(body: AdminOrdersPage()),
    ));
    // Offline: gagal memuat ditangani jadi state error (bukan exception).
    await tester.pumpAndSettle();

    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(find.text('Ekspedisi'), findsOneWidget);
    expect(find.text('Ambil di warung'), findsOneWidget);

    await tester.ensureVisible(find.text('Dibatalkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dibatalkan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
