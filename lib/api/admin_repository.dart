import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../admin/admin_data.dart';
import '../models/receipt.dart';
import '../utils/format.dart';
import 'api_client.dart';
import 'token_store.dart';

/// Jalur admin: kelola produk, konsumen, dan laporan dari backend.
class AdminRepository {
  AdminRepository({ApiClient? client, TokenStore? tokens})
      : _client = client ?? ApiClient(),
        _tokens = tokens ?? TokenStore();

  final ApiClient _client;
  final TokenStore _tokens;

  bool get aktif => _client.aktif;

  Future<String?> _token() async {
    final token = await _tokens.read();
    if (token == null) throw ApiException('Sesi berakhir, silakan login ulang');
    return token;
  }

  // ---- Kelola produk ----

  Future<String> tambahProduk(ProductInput p, {required String gambar}) async {
    final data = await _client.postJson('/admin/products', {
      ...p.toJson(),
      'gambar': gambar,
    }, token: await _token());
    final id = (data is Map ? data['id'] : null)?.toString() ?? '';
    if (id.isEmpty) throw ApiException('Server tidak mengembalikan ID produk');
    return id;
  }

  /// Unggah/ganti foto produk (multipart, JPG/PNG/WEBP maks 2 MB).
  Future<void> unggahGambarProduk(
    String id,
    Uint8List bytes,
    String namaFile,
  ) async {
    await _client.postMultipart(
      '/admin/products/$id/gambar',
      fileField: 'file',
      bytes: bytes,
      filename: namaFile,
      token: await _token(),
    );
  }

  Future<void> ubahProduk(String id, ProductInput p) async {
    await _client.putJson('/admin/products/$id', p.toJson(),
        token: await _token());
  }

  Future<void> hapusProduk(String id) async {
    await _client.deleteJson('/admin/products/$id', token: await _token());
  }

  // ---- Konsumen & laporan ----

  /// Daftar pesanan konsumen untuk diproses.
  /// Filter [status] opsional ('menunggu' termasuk menunggu_bayar &
  /// menunggu_verifikasi, 'dibatalkan' termasuk kedaluwarsa).
  /// Filter [jenis] opsional: 'ekspedisi' atau 'ambil' (ambil di warung).
  Future<List<AdminPesanan>> pesanan({String? status, String? jenis}) async {
    final token = await _token();
    final q = <String, String>{
      if (status != null && status != 'semua') 'status': status,
      if (jenis != null && jenis != 'semua') 'jenis': jenis,
    };
    final path = q.isEmpty
        ? '/admin/orders'
        : '/admin/orders?${Uri(queryParameters: q).query}';
    final data = await _client.getJson(path, token: token);
    final list = (data['pesanan'] as List).cast<Map<String, dynamic>>();
    return list
        .map((j) {
          final progres = j['pengiriman'];
          return AdminPesanan(
            id: (j['id'] as num).toInt(),
            invoice: (j['invoice'] ?? '') as String,
            tanggal: parseWaktuServer(j['tanggal']) ?? DateTime.now(),
            konsumen: (j['konsumen'] ?? '') as String,
            total: (j['total'] as num?)?.toInt() ?? 0,
            status: (j['status'] ?? '') as String,
            metode: (j['metode'] ?? '') as String,
            kanalBayar: (j['kanalBayar'] ?? '') as String,
            kurir: (j['kurir'] ?? '') as String,
            layanan: (j['layanan'] ?? '') as String,
            tujuanLabel: (j['tujuanLabel'] ?? '') as String,
            alamat: (j['alamat'] ?? '') as String,
            noResi: (j['noResi'] ?? '') as String,
            buktiAda: (j['buktiAda'] ?? false) as bool,
            dikemasAt: parseWaktuServer(j['dikemasAt']),
            dikirimAt: parseWaktuServer(j['dikirimAt']),
            pengiriman: progres is Map
                ? ProgresKirim.fromJson(progres.cast<String, dynamic>())
                : null,
          );
        })
        .toList();
  }

  /// Proses pesanan: verifikasi / tolak_bukti / kemas / kirim / selesai / batal.
  Future<void> prosesPesanan(
    int id, {
    required String aksi,
    String? noResi,
  }) async {
    await _client.putJson(
      '/admin/orders/$id',
      {'aksi': aksi, if (noResi != null && noResi.isNotEmpty) 'noResi': noResi},
      token: await _token(),
    );
  }

  /// Foto bukti pembayaran (JPG/PNG) milik satu pesanan.
  Future<Uint8List> buktiPesanan(int id) async {
    return _client.getBytes('/admin/orders/$id/bukti', token: await _token());
  }

  Future<List<AdminCustomer>> customers() async {
    final data = await _client.getJson('/admin/customers', token: await _token());
    final list = (data['customers'] as List).cast<Map<String, dynamic>>();
    return list
        .where((j) => (j['role'] ?? '') != 'admin')
        .map((j) => AdminCustomer(
              nama: (j['nama'] ?? '') as String,
              username: (j['username'] ?? '-') as String,
              orders: (j['orders'] as num?)?.toInt() ?? 0,
              totalSpend: (j['total_spend'] as num?)?.toInt() ?? 0,
              phone: ((j['telepon'] ?? '') as String).isEmpty
                  ? '-'
                  : (j['telepon']) as String,
              address: ((j['alamat'] ?? '') as String).isEmpty
                  ? '-'
                  : (j['alamat']) as String,
            ))
        .toList();
  }

  /// Laporan transaksi (global, atau periodik bila [from]/[to] diisi).
  Future<({List<AdminTransaction> transaksi, int pendapatan})> reports({
    DateTime? from,
    DateTime? to,
  }) async {
    final token = await _token();
    final data = (from != null && to != null)
        ? await _client.getJson(
            '/admin/reports/periodic'
            '?from=${_tgl(from)}&to=${_tgl(to)}',
            token: token,
          )
        : await _client.getJson('/admin/reports/global', token: token);
    final list = (data['transaksi'] as List).cast<Map<String, dynamic>>();
    return (
      transaksi: list.map(_dariJson).toList(),
      pendapatan: (data['pendapatan'] as num?)?.toInt() ?? 0,
    );
  }

  AdminTransaction _dariJson(Map<String, dynamic> j) => AdminTransaction(
        invoice: (j['invoice'] ?? '') as String,
        time: parseWaktuServer(j['tanggal']) ?? DateTime.now(),
        total: (j['total'] as num?)?.toInt() ?? 0,
        customer: (j['konsumen'] ?? '-') as String,
        method: switch ((j['metode'] ?? '') as String) {
          'cod' => 'Bayar di tempat',
          'midtrans' => 'Bayar online',
          _ => 'Transfer BCA',
        },
        status: switch ((j['status'] ?? '') as String) {
          'diproses' => 'Diproses',
          'selesai' => 'Selesai',
          'dibatalkan' || 'kedaluwarsa' => 'Dibatalkan',
          _ => 'Menunggu verifikasi',
        },
      );
}

String _tgl(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Satu pesanan konsumen di antrean admin.
class AdminPesanan {
  const AdminPesanan({
    required this.id,
    required this.invoice,
    required this.tanggal,
    required this.konsumen,
    required this.total,
    required this.status,
    required this.metode,
    required this.kanalBayar,
    required this.kurir,
    required this.layanan,
    required this.tujuanLabel,
    required this.alamat,
    required this.noResi,
    required this.buktiAda,
    this.dikemasAt,
    this.dikirimAt,
    this.pengiriman,
  });

  final int id;
  final String invoice;
  final DateTime tanggal;
  final String konsumen;
  final int total;

  /// Kode status DB: menunggu_bayar/menunggu_verifikasi/diproses/selesai/...
  final String status;
  final String metode;

  /// 'qris' / 'transfer' untuk bayar manual; payment_type Midtrans bila online.
  final String kanalBayar;
  final String kurir;
  final String layanan;
  final String tujuanLabel;
  final String alamat;
  final String noResi;
  final bool buktiAda;
  final DateTime? dikemasAt;
  final DateTime? dikirimAt;
  final ProgresKirim? pengiriman;

  bool get isPickup => kurir.isEmpty;
  bool get selesai => status == 'selesai';
  bool get dibatalkan => status == 'dibatalkan' || status == 'kedaluwarsa';
  bool get menunggu =>
      status == 'menunggu_bayar' || status == 'menunggu_verifikasi';
  bool get diproses => status == 'diproses';
  bool get perluDikemas => diproses && !isPickup && dikemasAt == null;
  bool get siapDikirim =>
      diproses && !isPickup && dikemasAt != null && dikirimAt == null;
  bool get sedangDikirim =>
      !isPickup && dikirimAt != null && (diproses || selesai);

  String get metodeLabel => switch (metode) {
        'midtrans' => 'Bayar online (Midtrans)',
        _ => kanalBayar == 'qris' ? 'QRIS' : 'Transfer BCA',
      };

  String get kurirLabel => isPickup
      ? 'Ambil di warung'
      : '${kurir.toUpperCase()} $layanan${tujuanLabel.isEmpty ? '' : ' · $tujuanLabel'}';

  String get statusLabel {
    if (dibatalkan) return 'Dibatalkan';
    if (selesai) return 'Selesai';
    if (status == 'menunggu_bayar') return 'Menunggu bayar';
    if (status == 'menunggu_verifikasi') return 'Menunggu verifikasi';
    if (status == 'diproses') {
      if (pengiriman != null) return pengiriman!.label;
      if (isPickup) return 'Siap diambil';
      return dikemasAt == null ? 'Perlu dikemas' : 'Siap diserahkan';
    }
    return status;
  }
}

/// Field produk untuk POST/PUT admin.
class ProductInput {
  const ProductInput({
    required this.nama,
    required this.subtitle,
    required this.kategori,
    required this.harga,
    required this.stok,
    required this.deskripsi,
  });

  final String nama;
  final String subtitle;
  final String kategori;
  final int harga;
  final int stok;
  final String deskripsi;

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'subtitle': subtitle,
        'kategori': kategori,
        'harga': harga,
        'stok': stok,
        'deskripsi': deskripsi,
      };
}

/// Byte Excel tabel sederhana (baris pertama = header).
Uint8List excelBytes(List<List<String>> rows) {
  final excel = Excel.createExcel();
  final sheet = excel['Laporan'];
  for (final r in rows) {
    sheet.appendRow([for (final c in r) TextCellValue(c)]);
  }
  return Uint8List.fromList(excel.save()!);
}
