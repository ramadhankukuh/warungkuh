import 'dart:typed_data';

import '../models/cart.dart';
import '../models/receipt.dart';
import 'api_client.dart';
import 'token_store.dart';

/// Pesanan (tabel jual + detailjual) dari backend. Mode lokal ada di TransactionStore.
class OrderRepository {
  OrderRepository({ApiClient? client, TokenStore? tokens})
      : _client = client ?? ApiClient(),
        _tokens = tokens ?? TokenStore();

  static OrderRepository instance = OrderRepository();

  final ApiClient _client;
  final TokenStore _tokens;

  bool get aktif => _client.aktif;

  /// Buat pesanan: server menghitung ulang harga, stok, dan ongkir.
  /// Bila metode midtrans, backend mengembalikan [redirectUrl] Snap (sandbox).
  Future<({ReceiptData pesanan, String? redirectUrl})> buatPesanan({
    required Cart cart,
    required String tujuanLabel,
    required String alamat,
    required String metode,
    int? destinationId,
    String? paketLokalId,
    String? kurir,
    String? layanan,
    String? kanal,
  }) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.postJson('/orders', {
      'items': [
        for (final l in cart.lines) {'produkId': l.product.id, 'qty': l.qty},
      ],
      'tujuanLabel': tujuanLabel,
      'alamat': alamat,
      'metode': metode,
      if (kanal != null) 'kanal': kanal,
      if (destinationId != null) 'destinationId': destinationId,
      if (paketLokalId != null) 'paketLokalId': paketLokalId,
      if (kurir != null) 'kurir': kurir,
      if (layanan != null) 'layanan': layanan,
    }, token: token);
    return (
      pesanan: _dariJson((data['pesanan'] as Map).cast<String, dynamic>()),
      redirectUrl: data['redirectUrl'] as String?,
    );
  }

  /// Riwayat belanja, terbaru di atas.
  Future<List<ReceiptData>> riwayat() async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.getJson('/orders', token: token);
    final list = (data['pesanan'] as List).cast<Map<String, dynamic>>();
    return [for (final j in list) _dariJson(j)];
  }

  /// Detail satu pesanan; dipakai nota untuk menyegarkan status setelah
  /// kembali dari halaman pembayaran Midtrans.
  Future<ReceiptData> detail(int orderId) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.getJson('/orders/$orderId', token: token);
    return _dariJson((data['pesanan'] as Map).cast<String, dynamic>());
  }

  /// Unggah foto bukti pembayaran (maks 2 MB, gambar).
  Future<void> unggahBukti(int orderId, Uint8List bytes, String namaFile) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    await _client.postMultipart(
      '/orders/$orderId/proof',
      fileField: 'file',
      bytes: bytes,
      filename: namaFile,
      token: token,
    );
  }

  /// Status/metode server dipetakan ke label UI nota.
  ReceiptData _dariJson(Map<String, dynamic> j) {
    final kurir = j['kurir'] as String?;
    final progresJson = j['pengiriman'];
    final progres = progresJson is Map
        ? ProgresKirim.fromJson(progresJson.cast<String, dynamic>())
        : null;
    final statusKode = (j['status'] ?? '') as String;
    final dikemas = j['dikemasAt'] != null;
    final statusLabel = switch (statusKode) {
      'menunggu_bayar' => 'Menunggu pembayaran',
      'menunggu_verifikasi' => 'Menunggu verifikasi',
      'diproses' => progres?.label ??
          (kurir == null
              ? 'Siap diambil'
              : (dikemas ? 'Menunggu kurir' : 'Sedang dikemas')),
      'selesai' => 'Selesai',
      'dibatalkan' || 'kedaluwarsa' => 'Dibatalkan',
      _ => 'Menunggu pembayaran',
    };
    return ReceiptData(
      orderId: (j['id'] as num?)?.toInt(),
      invoice: (j['invoice'] ?? '') as String,
      time: DateTime.tryParse((j['tanggal'] ?? '') as String)?.toLocal() ??
          DateTime.now(),
      customer: (j['namaKonsumen'] ?? '') as String,
      lines: [
        for (final l in (j['lines'] as List).cast<Map<String, dynamic>>())
          ReceiptLine(
            name: (l['nama'] ?? '') as String,
            qty: (l['qty'] as num).toInt(),
            price: (l['harga'] as num).toInt(),
          ),
      ],
      subtotal: (j['subtotal'] as num).toInt(),
      shippingCost: (j['ongkir'] as num).toInt(),
      total: (j['total'] as num).toInt(),
      shippingPackage: kurir == null ? 'Ambil di warung' : '$kurir · ${j['layanan']}',
      shippingEta: j['etd'] == null ? '' : 'ETD ${j['etd']}',
      destination: (j['tujuanLabel'] ?? '') as String,
      address: (j['alamat'] ?? '') as String,
      method: switch ((j['metode'] ?? '') as String) {
        'midtrans' => 'Bayar online',
        _ => (j['kanalBayar'] ?? '') == 'qris' ? 'QRIS' : 'Transfer BCA',
      },
      status: statusLabel,
      proof: j['buktiAda'] == true ? 'terunggah' : '',
      resi: (j['noResi'] ?? '') as String,
      pengiriman: progres,
    );
  }
}
