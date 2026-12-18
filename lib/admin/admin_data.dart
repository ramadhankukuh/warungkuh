import 'package:flutter/foundation.dart';

import '../api/admin_repository.dart';
import '../api/products_repository.dart';
import '../data/products.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/transaction_store.dart';

/// Data lokal area admin (fallback tanpa backend).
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

  Future<void> add(
    Product product, {
    Uint8List? gambarBytes,
    String? gambarNama,
  }) async {
    if (_repo.aktif) {
      final id = await _repo.tambahProduk(
        _input(product),
        gambar: product.imageUrl,
      );
      try {
        if (gambarBytes != null && gambarBytes.isNotEmpty) {
          await _repo.unggahGambarProduk(
            id,
            gambarBytes,
            gambarNama ?? 'produk.jpg',
          );
        }
      } finally {
        // Produk sudah tersimpan walau unggah foto gagal; segarkan daftar.
        await refreshProductsFromApi();
        notifyListeners();
      }
      return;
    }
    kProducts.add(product);
    notifyListeners();
  }

  Future<void> update(
    String id,
    Product product, {
    Uint8List? gambarBytes,
    String? gambarNama,
  }) async {
    if (_repo.aktif) {
      await _repo.ubahProduk(id, _input(product));
      try {
        if (gambarBytes != null && gambarBytes.isNotEmpty) {
          await _repo.unggahGambarProduk(
            id,
            gambarBytes,
            gambarNama ?? 'produk.jpg',
          );
        }
      } finally {
        await refreshProductsFromApi();
        notifyListeners();
      }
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

/// Tanggal acuan (hari ini, tanpa jam).
DateTime adminToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

AdminTransaction _fromReceipt(ReceiptData r) => AdminTransaction(
      invoice: r.invoice,
      time: r.time,
      total: r.total,
      customer: r.customer,
      method: r.method,
      status: r.status,
    );

/// Transaksi lokal: hanya data riwayat sesi berjalan (tanpa data contoh).
List<AdminTransaction> adminTransactions() {
  final live = TransactionStore.instance.items.map(_fromReceipt).toList()
    ..sort((a, b) => b.time.compareTo(a.time));
  return live;
}
