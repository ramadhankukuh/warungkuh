import 'package:flutter/foundation.dart';

import '../api/admin_repository.dart';
import '../api/products_repository.dart';
import '../data/products.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/transaction_store.dart';

/// Data lokal area admin (belum memakai backend).
class AdminCustomer {
  const AdminCustomer({
    required this.nama,
    required this.username,
    required this.orders,
    required this.totalSpend,
    required this.phone,
    required this.address,
  });

  final String nama;
  final String username;
  final int orders;
  final int totalSpend;
  final String phone;
  final String address;

  String get initial =>
      nama.trim().isEmpty ? '?' : nama.trim().substring(0, 1).toUpperCase();
}

class AdminTransaction {
  const AdminTransaction({
    required this.invoice,
    required this.time,
    required this.total,
    required this.customer,
    required this.method,
    required this.status,
  });

  final String invoice;
  final DateTime time;
  final int total;
  final String customer;
  final String method;
  final String status;

  bool get isWaiting => status == 'Menunggu verifikasi';
}

/// Daftar produk yang bisa dikelola admin. Backend bila aktif, selain itu lokal.
class AdminCatalog extends ChangeNotifier {
  AdminCatalog._();
  static final AdminCatalog instance = AdminCatalog._();

  final AdminRepository _repo = AdminRepository();

  bool get apiAktif => _repo.aktif;

  List<Product> get products => kProducts;

  String nextId() {
    var max = 0;
    for (final p in kProducts) {
      final n = int.tryParse(p.id.replaceAll(RegExp(r'[^0-9]'), ''));
      if (n != null && n > max) max = n;
    }
    return 'p${max + 1}';
  }

  ProductInput _input(Product p) => ProductInput(
        nama: p.name,
        subtitle: p.subtitle,
        kategori: p.category,
        harga: p.price,
        stok: p.stock,
        deskripsi: p.description,
      );

  Future<void> add(Product product) async {
    if (_repo.aktif) {
      await _repo.tambahProduk(_input(product), gambar: product.imageUrl);
      await refreshProductsFromApi();
      notifyListeners();
      return;
    }
    kProducts.add(product);
    notifyListeners();
  }

  Future<void> update(String id, Product product) async {
    if (_repo.aktif) {
      await _repo.ubahProduk(id, _input(product));
      await refreshProductsFromApi();
      notifyListeners();
      return;
    }
    final i = kProducts.indexWhere((p) => p.id == id);
    if (i < 0) return;
    kProducts[i] = product;
    notifyListeners();
  }

  Future<void> remove(String id) async {
    if (_repo.aktif) {
      await _repo.hapusProduk(id);
      await refreshProductsFromApi();
      notifyListeners();
      return;
    }
    kProducts.removeWhere((p) => p.id == id);
    notifyListeners();
  }
}

const List<AdminCustomer> kSampleCustomers = [
  AdminCustomer(
    nama: 'Rama',
    username: 'rama',
    orders: 4,
    totalSpend: 108500,
    phone: '0812-3456-7890',
    address: 'Bandungrejo, Mranggen, Demak',
  ),
  AdminCustomer(
    nama: 'Sari Wulandari',
    username: 'sariw',
    orders: 7,
    totalSpend: 183000,
    phone: '0813-2211-4455',
    address: 'Mranggen, Demak',
  ),
  AdminCustomer(
    nama: 'Budi Santoso',
    username: 'budis',
    orders: 3,
    totalSpend: 61500,
    phone: '0857-8899-1122',
    address: 'Karangawen, Demak',
  ),
  AdminCustomer(
    nama: 'Dewi Lestari',
    username: 'dewil',
    orders: 5,
    totalSpend: 94000,
    phone: '0878-3344-7788',
    address: 'Pedurungan, Semarang',
  ),
  AdminCustomer(
    nama: 'Andi Pratama',
    username: 'andip',
    orders: 2,
    totalSpend: 37500,
    phone: '0821-5566-3344',
    address: 'Demak Kota',
  ),
];

/// Jam contoh transaksi hari ini dan hari-hari sebelumnya.
const List<int> _todayAmounts = [
  26000,
  41500,
  18000,
  35000,
  22500,
  15000,
  28000,
  19500,
  32000,
  12000,
  25000,
  16500,
  21500,
  14500,
  30000,
  18500,
  17000,
  19500,
];

const List<int> _earlierAmounts = [
  78000,
  92000,
  65000,
  105000,
  74000,
  96000,
  83000,
  125000,
  62000,
  110000,
  88000,
  76000,
  99000,
  81000,
  118000,
  67000,
  94000,
  79000,
  108000,
  41500,
];

const List<int> _earlierDayOffsets = [
  1,
  1,
  2,
  3,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  9,
  10,
  11,
  12,
  12,
  13,
  14,
  15,
  16,
];

/// Tanggal acuan data contoh (hari ini, tanpa jam).
DateTime adminToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

List<AdminTransaction> _buildSampleTransactions() {
  final today = adminToday();
  final raw = <({DateTime time, int total})>[];

  for (var i = 0; i < _todayAmounts.length; i++) {
    final hour = 17 - (i * 30) ~/ 60;
    final minute = 30 - (i * 30) % 60;
    raw.add((
      time: today.add(Duration(hours: hour, minutes: minute)),
      total: _todayAmounts[i],
    ));
  }
  for (var i = 0; i < _earlierAmounts.length; i++) {
    final offset = _earlierDayOffsets[i];
    raw.add((
      time: today.subtract(Duration(days: offset, hours: -(9 + (i % 8)))),
      total: _earlierAmounts[i],
    ));
  }

  raw.sort((a, b) => b.time.compareTo(a.time));

  final methods = ['Transfer BCA', 'QRIS', 'Bayar di tempat'];
  const names = [
    'Rama',
    'Sari Wulandari',
    'Budi Santoso',
    'Dewi Lestari',
    'Andi Pratama',
  ];

  final out = <AdminTransaction>[];
  for (var i = 0; i < raw.length; i++) {
    final seq = 42 - i;
    final t = raw[i];
    out.add(
      AdminTransaction(
        invoice: 'WK-${t.time.year}-${seq.toString().padLeft(4, '0')}',
        time: t.time,
        total: t.total,
        customer: names[i % names.length],
        method: methods[i % methods.length],
        status: i < 2 ? 'Menunggu verifikasi' : 'Selesai',
      ),
    );
  }
  return out;
}

AdminTransaction _fromReceipt(ReceiptData r) => AdminTransaction(
      invoice: r.invoice,
      time: r.time,
      total: r.total,
      customer: r.customer,
      method: r.method,
      status: r.status,
    );

/// Semua transaksi lokal: data contoh ditimpa transaksi sesi berjalan
/// (invoice yang sama memakai data terbaru).
List<AdminTransaction> adminTransactions() {
  final sample = _buildSampleTransactions();
  final live = TransactionStore.instance.items.map(_fromReceipt).toList();
  if (live.isEmpty) return sample;

  final byInvoice = <String, AdminTransaction>{
    for (final t in sample) t.invoice: t,
    for (final t in live) t.invoice: t,
  };
  final merged = byInvoice.values.toList()
    ..sort((a, b) => b.time.compareTo(a.time));
  return merged;
}
