import '../data/products.dart';
import '../models/product.dart';
import 'api_client.dart';

/// Sumber data produk dari backend, dengan fallback aset lokal.
class ProductsRepository {
  ProductsRepository({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  /// Mengembalikan null bila offline/gagal (pemanggil tetap memakai aset lokal).
  Future<List<Product>?> fetchProducts() async {
    if (!_client.aktif) return null;
    try {
      final data = await _client.getJson('/products');
      final list = (data['products'] as List).cast<Map<String, dynamic>>();
      return list.map(_dariJson).toList();
    } on ApiException {
      return null;
    }
  }

  Product _dariJson(Map<String, dynamic> j) => Product(
        id: j['id'] as String,
        name: j['nama'] as String,
        fullName: j['nama_lengkap'] as String,
        subtitle: (j['subtitle'] ?? '') as String,
        category: j['kategori'] as String,
        categoryLabel: (j['kategori_label'] ?? '') as String,
        price: (j['harga'] as num).toInt(),
        stock: (j['stok'] as num).toInt(),
        beratGram: (j['berat_gram'] as num?)?.toInt() ?? 400,
        description: (j['deskripsi'] ?? '') as String,
        imageUrl: j['gambar'] as String,
      );
}

/// Muat produk dari API ke kProducts (di tempat); gagal -> aset lokal tetap.
Future<bool> refreshProductsFromApi() async {
  final dariApi = await ProductsRepository().fetchProducts();
  if (dariApi == null || dariApi.isEmpty) return false;
  kProducts
    ..clear()
    ..addAll(dariApi);
  return true;
}
