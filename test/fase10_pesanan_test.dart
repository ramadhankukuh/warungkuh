import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasaloka_pos/api/api_client.dart';
import 'package:rasaloka_pos/api/orders_repository.dart';
import 'package:rasaloka_pos/api/token_store.dart';
import 'package:rasaloka_pos/models/cart.dart';
import 'package:rasaloka_pos/models/product.dart';
import 'package:rasaloka_pos/models/receipt.dart';
import 'package:rasaloka_pos/utils/nota_pdf.dart';

import 'helpers/secure_storage_mock.dart';

Product produk() => Product(
      id: 'p1',
      name: 'Es Teh Manis',
      fullName: 'Es Teh Manis Jumbo',
      subtitle: 'Segar',
      category: 'minuman',
      categoryLabel: 'Minuman',
      price: 5000,
      stock: 10,
      description: 'Teh melati manis dingin',
      imageUrl: 'assets/products/es_teh.jpg',
    );

Cart cartSatu() => Cart()..add(produk());

Map<String, dynamic> pesananJson() => {
      'id': 7,
      'invoice': 'WK-2026-0001',
      'tanggal': '2026-12-18 10:30:00',
      'namaKonsumen': 'Rama',
      'subtotal': 5000,
      'ongkir': 9000,
      'total': 14000,
      'kurir': 'JNE',
      'layanan': 'REG',
      'etd': '2-3 HARI',
      'tujuanLabel': 'Pedurungan, Semarang',
      'alamat': 'Jl. Melati 12',
      'metode': 'transfer',
      'status': 'menunggu_bayar',
      'buktiAda': false,
      'lines': [
        {'nama': 'Es Teh Manis', 'harga': 5000, 'qty': 1, 'total': 5000},
      ],
    };

void main() {
  mockSecureStorage();

  setUp(() async {
    // Token harus ada agar repository mau memanggil backend.
    await TokenStore().write('tok');
  });

  test('buatPesanan ter-map ke ReceiptData', () async {
    var path = '';
    String? kanalTerkirim;
    final repo = OrderRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          path = req.url.path;
          kanalTerkirim =
              (jsonDecode(req.body) as Map<String, dynamic>)['kanal'] as String?;
          return http.Response(jsonEncode({'pesanan': pesananJson()}), 201);
        }),
      ),
    );
    final hasil = await repo.buatPesanan(
      cart: cartSatu(),
      tujuanLabel: 'Pedurungan, Semarang',
      alamat: 'Jl. Melati 12',
      metode: 'transfer',
      kanal: 'qris',
      destinationId: 1391,
      kurir: 'jne',
      layanan: 'REG',
    );
    final receipt = hasil.pesanan;
    expect(path, '/orders');
    expect(kanalTerkirim, 'qris');
    expect(receipt.orderId, 7);
    expect(receipt.invoice, 'WK-2026-0001');
    expect(receipt.total, 14000);
    expect(receipt.shippingPackage, 'JNE · REG');
    expect(receipt.shippingEta, 'ETD 2-3 HARI');
    expect(receipt.method, 'Transfer BCA');
    expect(receipt.status, 'Menunggu pembayaran');
    expect(receipt.isUnpaid, isTrue);
    expect(receipt.lines.single.name, 'Es Teh Manis');
  });

  test('pengiriman & kanal bayar dari server ter-map ke label UI', () async {
    final repo = OrderRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          final j = pesananJson()
            ..['status'] = 'diproses'
            ..['kanalBayar'] = 'qris'
            ..['dikemasAt'] = '2026-12-18 10:35:00'
            ..['dikirimAt'] = '2026-12-18 10:40:00'
            ..['pengiriman'] = {
              'tahap': 2,
              'totalTahap': 4,
              'label': 'Dalam pengiriman',
              'detail': 'Paket dalam perjalanan menuju tujuan.',
              'selesai': false,
            };
          return http.Response(jsonEncode({'pesanan': j}), 200);
        }),
      ),
    );
    final r = await repo.detail(7);
    expect(r.method, 'QRIS');
    expect(r.status, 'Dalam pengiriman');
    expect(r.pengiriman?.tahap, 2);
    expect(r.pengiriman?.detail, contains('perjalanan'));
  });

  test('buatPesanan midtrans: redirectUrl Snap diteruskan', () async {
    final repo = OrderRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'pesanan': pesananJson(),
              'redirectUrl': 'https://app.sandbox.midtrans.com/snap/v2/vtweb/abc',
            }),
            201,
          );
        }),
      ),
    );
    final hasil = await repo.buatPesanan(
      cart: cartSatu(),
      tujuanLabel: 'Pedurungan, Semarang',
      alamat: 'Jl. Melati 12',
      metode: 'midtrans',
      paketLokalId: 'reguler',
    );
    expect(hasil.redirectUrl, startsWith('https://app.sandbox.midtrans.com'));
    expect(hasil.pesanan.method, 'Transfer BCA'); // 'transfer' di json pesanan
  });

  test('riwayat: status server ter-map ke label UI', () async {
    final repo = OrderRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          return http.Response(
            jsonEncode({'pesanan': [pesananJson()]}),
            200,
          );
        }),
      ),
    );
    final items = await repo.riwayat();
    expect(items.single.isCompleted, isFalse);
  });

  test('server gagal -> ApiException', () async {
    final repo = OrderRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async =>
            http.Response(jsonEncode({'error': 'Stok p1 tidak cukup'}), 409)),
      ),
    );
    await expectLater(
      repo.buatPesanan(
        cart: cartSatu(),
        tujuanLabel: 'x',
        alamat: 'y',
        metode: 'cod',
        paketLokalId: 'reguler',
      ),
      throwsA(isA<ApiException>()),
    );
  });

  test('unggahBukti: multipart ke /orders/:id/proof', () async {
    var path = '';
    var oke = false;
    final repo = OrderRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        // MockClient handler menerima Request biasa; isinya multipart body.
        client: MockClient((req) async {
          path = req.url.path;
          final body = String.fromCharCodes(req.bodyBytes);
          oke = req.headers['authorization'] == 'Bearer tok' &&
              body.contains('filename="bukti.jpg"') &&
              body.toLowerCase().contains('content-type: image/jpeg');
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      ),
    );
    await repo.unggahBukti(7, Uint8List.fromList([1, 2, 3]), 'bukti.jpg');
    expect(path, '/orders/7/proof');
    expect(oke, isTrue);
  });

  test('buatPdfNota: hasil PDF valid', () async {
    final bytes = await buatPdfNota(ReceiptData(
      invoice: 'WK-2026-0001',
      time: DateTime(2026, 12, 18, 10, 30),
      customer: 'Rama',
      lines: const [ReceiptLine(name: 'Es Teh Manis', qty: 2, price: 5000)],
      subtotal: 10000,
      shippingCost: 8500,
      total: 18500,
      shippingPackage: 'Reguler',
      shippingEta: 'Tiba 2–3 jam',
      destination: 'Pedurungan, Semarang',
      address: 'Jl. Melati 12',
      method: 'Transfer BCA',
      status: 'Diproses',
    ));
    expect(bytes.length, greaterThan(100));
    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
  });
}
