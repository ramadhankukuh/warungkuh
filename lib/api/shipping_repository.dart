import '../models/cart.dart';
import 'api_client.dart';
import 'token_store.dart';

/// Tujuan pengiriman: dari API RajaOngkir ([idApi] != null) atau tabel lokal.
class Destinasi {
  const Destinasi({
    required this.label,
    this.idApi,
    this.jarakKm,
    this.faktorJarak,
  });

  final int? idApi;
  final String label;

  /// Hanya untuk tujuan lokal (tarif perkiraan).
  final double? jarakKm;
  final int? faktorJarak;

  bool get dariApi => idApi != null;

  String get jarakLabel =>
      '${jarakKm?.toStringAsFixed(1).replaceAll('.', ',') ?? ''} km';
}

/// Satu pilihan paket/kurir beserta ongkir final.
class OpsiPaket {
  const OpsiPaket({
    required this.id,
    required this.label,
    required this.eta,
    required this.ongkir,
    this.isPickup = false,
    this.kurir,
    this.layanan,
  });

  final String id;
  final String label;
  final String eta;
  final int ongkir;
  final bool isPickup;

  /// Terisi hanya untuk opsi dari API (kurir RajaOngkir).
  final String? kurir;
  final String? layanan;
}

/// Sumber data ongkir: backend (RajaOngkir). Fallback tabel lokal ada di screen.
class ShippingRepository {
  ShippingRepository({ApiClient? client, TokenStore? tokens})
      : _client = client ?? ApiClient(),
        _tokens = tokens ?? TokenStore();

  final ApiClient _client;
  final TokenStore _tokens;

  /// Cari tujuan (level sub-district) via backend.
  Future<List<Destinasi>> cariDestinasi(String q) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.getJson(
      '/shipping/destinations?q=${Uri.encodeQueryComponent(q)}',
      token: token,
    );
    final list = (data['destinations'] as List).cast<Map<String, dynamic>>();
    return list
        .map((j) => Destinasi(
              idApi: (j['id'] as num).toInt(),
              label: (j['label'] ?? '') as String,
            ))
        .toList();
  }

  /// Daftar wilayah (provinsi/kota/kecamatan) untuk pilihan bertingkat.
  Future<List<Destinasi>> ambilWilayah(String path) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.getJson('/shipping/$path', token: token);
    final list = (data['wilayah'] as List).cast<Map<String, dynamic>>();
    return list
        .map((j) => Destinasi(
              idApi: (j['id'] as num).toInt(),
              label: (j['nama'] ?? '') as String,
            ))
        .toList();
  }

  Future<List<Destinasi>> ambilProvinsi() => ambilWilayah('provinces');

  Future<List<Destinasi>> ambilKota(int provinceId) =>
      ambilWilayah('cities?provinceId=$provinceId');

  Future<List<Destinasi>> ambilKecamatan(int cityId) =>
      ambilWilayah('districts?cityId=$cityId');

  /// Opsi kurir + tarif dari backend; berat dihitung server dari produk.
  Future<List<OpsiPaket>> hitungOngkir({
    required int destinationId,
    required Cart cart,
  }) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.postJson(
      '/shipping/cost',
      {
        'destinationId': destinationId,
        'items': [
          for (final l in cart.lines)
            {'produkId': l.product.id, 'qty': l.qty},
        ],
      },
      token: token,
    );
    final list = (data['options'] as List).cast<Map<String, dynamic>>();
    return list
        .map((j) => OpsiPaket(
              id: '${j['kode']}-${j['layanan']}',
              label: '${j['kurir']} · ${j['layanan']}',
              eta: 'ETD ${j['etd']}',
              ongkir: (j['tarif'] as num).toInt(),
              kurir: (j['kurir'] ?? '') as String,
              layanan: (j['layanan'] ?? '') as String,
            ))
        .toList();
  }
}
