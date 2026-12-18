import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasaloka_pos/api/admin_repository.dart';
import 'package:rasaloka_pos/api/api_client.dart';
import 'package:rasaloka_pos/api/token_store.dart';
import 'package:rasaloka_pos/utils/ekspor_laporan.dart';

import 'helpers/secure_storage_mock.dart';

void main() {
  mockSecureStorage();

  setUp(() async {
    await TokenStore().write('tok');
  });

  test('tambahProduk kirim body lengkap ke /admin/products', () async {
    var path = '';
    Map<String, dynamic>? body;
    final repo = AdminRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          path = req.url.path;
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'id': 'p7'}), 201);
        }),
      ),
    );
    final id = await repo.tambahProduk(
      const ProductInput(
        nama: 'Es Jeruk',
        subtitle: 'Peras',
        kategori: 'minuman',
        harga: 6000,
        stok: 10,
        deskripsi: 'Jeruk peras',
      ),
      gambar: 'assets/products/es_teh_jumbo.jpg',
    );
    expect(id, 'p7');
    expect(path, '/admin/products');
    expect(body?['nama'], 'Es Jeruk');
    expect(body?['harga'], 6000);
    expect(body?['gambar'], contains('assets/'));
  });

  test('customers ter-map ke AdminCustomer', () async {
    final repo = AdminRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'customers': [
                {
                  'id': 2,
                  'nama': 'Rama',
                  'username': 'rama',
                  'role': 'konsumen',
                  'telepon': '0812',
                  'alamat': 'Mranggen',
                  'orders': 4,
                  'total_spend': 108500,
                },
                {
                  'id': 1,
                  'nama': 'Admin',
                  'username': 'admin',
                  'role': 'admin',
                  'orders': 0,
                  'total_spend': 0,
                },
              ],
            }),
            200,
          );
        }),
      ),
    );
    final items = await repo.customers();
    expect(items.length, 1); // admin dihilangkan
    expect(items.single.orders, 4);
    expect(items.single.totalSpend, 108500);
  });

  test('reports global + periodik ter-map', () async {
    var path = '';
    final repo = AdminRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          path = '${req.url.path}?${req.url.query}';
          return http.Response(
            jsonEncode({
              'transaksi': [
                {
                  'invoice': 'WK-2026-0001',
                  'tanggal': '2026-12-18 10:30:00',
                  'total': 18500,
                  'konsumen': 'Rama',
                  'metode': 'cod',
                  'status': 'diproses',
                },
              ],
              'pendapatan': 18500,
            }),
            200,
          );
        }),
      ),
    );
    final global = await repo.reports();
    expect(path, '/admin/reports/global?');
    expect(global.transaksi.single.invoice, 'WK-2026-0001');
    expect(global.transaksi.single.status, 'Diproses');
    expect(global.pendapatan, 18500);

    final periodik = await repo.reports(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 18),
    );
    expect(periodik.transaksi.single.customer, 'Rama');
  });

  test('excelBytes: xlsx valid (zip PK)', () {
    final bytes = excelBytes([
      ['No', 'Total'],
      ['WK-1', '10000'],
    ]);
    expect(bytes.length, greaterThan(100));
    expect(String.fromCharCodes(bytes.sublist(0, 2)), 'PK');
  });

  test('buatPdfTabel: PDF valid', () async {
    final bytes = await buatPdfTabel(
      judul: 'Laporan Penjualan WarungKuh',
      subjudul: 'Semua transaksi · 1 transaksi',
      headers: ['No. Nota', 'Total'],
      rows: const [
        ['WK-2026-0001', '18.500'],
      ],
      footnote: 'Total: Rp18.500',
    );
    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
  });
}
