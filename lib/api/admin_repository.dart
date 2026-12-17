import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../admin/admin_data.dart';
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

  Future<void> tambahProduk(ProductInput p, {required String gambar}) async {
    await _client.postJson('/admin/products', {
      ...p.toJson(),
      'gambar': gambar,
    }, token: await _token());
  }

  Future<void> ubahProduk(String id, ProductInput p) async {
    await _client.putJson('/admin/products/$id', p.toJson(),
        token: await _token());
  }

  Future<void> hapusProduk(String id) async {
    await _client.deleteJson('/admin/products/$id', token: await _token());
  }

  // ---- Konsumen & laporan ----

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
        time: DateTime.tryParse((j['tanggal'] ?? '') as String)?.toLocal() ??
            DateTime.now(),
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
