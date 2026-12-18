import 'api_client.dart';
import 'token_store.dart';

/// Satu alamat pengiriman tersimpan milik konsumen.
class Alamat {
  const Alamat({
    required this.id,
    required this.nama,
    required this.telepon,
    required this.alamat,
    required this.destinationId,
    required this.destinationLabel,
    required this.utama,
  });

  final int id;
  final String nama;
  final String telepon;
  final String alamat;
  final int destinationId;
  final String destinationLabel;
  final bool utama;

  factory Alamat.fromJson(Map<String, dynamic> j) => Alamat(
        id: (j['id'] as num).toInt(),
        nama: (j['nama'] ?? '') as String,
        telepon: (j['telepon'] ?? '') as String,
        alamat: (j['alamat'] ?? '') as String,
        destinationId: (j['destinationId'] as num).toInt(),
        destinationLabel: (j['destinationLabel'] ?? '') as String,
        utama: (j['utama'] ?? false) as bool,
      );

  Map<String, dynamic> toJson({bool? jadiUtama}) => {
        'nama': nama,
        'telepon': telepon,
        'alamat': alamat,
        'destinationId': destinationId,
        'destinationLabel': destinationLabel,
        if (jadiUtama != null) 'utama': jadiUtama,
      };
}

/// Sumber data alamat tersimpan: backend (/addresses).
class AddressRepository {
  AddressRepository({ApiClient? client, TokenStore? tokens})
      : _client = client ?? ApiClient(),
        _tokens = tokens ?? TokenStore();

  final ApiClient _client;
  final TokenStore _tokens;

  Future<List<Alamat>> daftar() async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    final data = await _client.getJson('/addresses', token: token);
    final list = (data['alamat'] as List).cast<Map<String, dynamic>>();
    return list.map(Alamat.fromJson).toList();
  }

  Future<void> tambah(Alamat a, {bool jadiUtama = false}) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    await _client.postJson('/addresses', a.toJson(jadiUtama: jadiUtama), token: token);
  }

  Future<void> ubah(Alamat a, {bool jadiUtama = false}) async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    await _client.putJson('/addresses/${a.id}', a.toJson(jadiUtama: jadiUtama), token: token);
  }
}
