import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:warungkuh_pos/api/api_client.dart';
import 'package:warungkuh_pos/api/products_repository.dart';
import 'package:warungkuh_pos/data/products.dart';

void main() {
  Map<String, dynamic> produkJson(String id) => {
        'id': id,
        'nama': 'Uji $id',
        'nama_lengkap': 'Uji Lengkap $id',
        'subtitle': 'sub',
        'kategori': 'minuman',
        'kategori_label': 'Minuman segar',
        'harga': 9000,
        'stok': 3,
        'deskripsi': 'desc',
        'gambar': 'assets/products/es_teh_jumbo.jpg',
      };

  test('produk dari API ter-map ke model', () async {
    final repo = ProductsRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async => http.Response(
            jsonEncode({'products': [produkJson('p9')]}), 200)),
      ),
    );
    final hasil = await repo.fetchProducts();
    expect(hasil, isNotNull);
    expect(hasil!.single.id, 'p9');
    expect(hasil.single.name, 'Uji p9');
    expect(hasil.single.price, 9000);
    expect(hasil.single.stock, 3);
    expect(hasil.single.category, 'minuman');
  });

  test('server error -> null (fallback aset lokal)', () async {
    final repo = ProductsRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async => http.Response('upss', 500)),
      ),
    );
    expect(await repo.fetchProducts(), isNull);
  });

  test('mode offline (tanpa API_BASE_URL) -> null tanpa panggil jaringan', () async {
    final repo = ProductsRepository(client: ApiClient(baseUrl: ''));
    expect(await repo.fetchProducts(), isNull);
    expect(kProducts.length, 6);
  });
}
