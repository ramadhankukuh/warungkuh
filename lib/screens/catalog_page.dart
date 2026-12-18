import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/products_repository.dart';
import '../data/products.dart';
import '../models/cart.dart';
import '../models/product.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../env.dart';

/// 03. Tab Katalog: sapaan, tombol menu, cari, chip kategori, grid produk.
class CatalogPage extends StatefulWidget {
  const CatalogPage({
    super.key,
    required this.cart,
    required this.nama,
    required this.onMenu,
    required this.onAdd,
    required this.onRemove,
    required this.onDetail,
  });

  final Cart cart;
  final String nama;
  final VoidCallback onMenu;
  final ValueChanged<Product> onAdd;
  final ValueChanged<Product> onRemove;
  final ValueChanged<Product> onDetail;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _category = 'semua';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _muatProduk();
  }

  /// Katalog dari database via backend; offline -> aset lokal tetap tampil.
  Future<void> _muatProduk() async {
    final lama = kProducts.map((p) => p.id).join(',');
    final dariApi = await refreshProductsFromApi();
    if (!mounted) return;
    if (!dariApi && apiBaseUrl.isNotEmpty) {
      showPillToast(context, 'Server tidak terjangkau, menampilkan menu lokal');
    }
    if (dariApi && kProducts.map((p) => p.id).join(',') != lama) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<Product> get _filtered {
    final q = _query.trim().toLowerCase();
    return kProducts.where((p) {
      final okCategory = _category == 'semua' || p.category == _category;
      final okQuery = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.fullName.toLowerCase().contains(q) ||
          p.subtitle.toLowerCase().contains(q) ||
          p.categoryLabel.toLowerCase().contains(q);
      return okCategory && okQuery;
    }).toList();
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Halo, ${widget.nama}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.mute,
                  ),
                ),
                const Text('Mau oleh-oleh apa?', style: AppText.h2),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppIconButton(
            icon: Icons.more_vert,
            semanticLabel: 'Buka menu',
            onPressed: widget.onMenu,
          ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, size: 18, color: AppColors.mute),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _search,
                focusNode: _focus,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                style: AppText.body.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                ),
                cursorColor: AppColors.accent,
                decoration: const InputDecoration(
                  hintText: 'Cari lumpia, bandeng, wingko',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (_query.isNotEmpty)
              Semantics(
                button: true,
                label: 'Hapus pencarian',
                excludeSemantics: true,
                onTap: _clearSearch,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: _clearSearch,
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(
                        Icons.cancel,
                        size: 18,
                        color: AppColors.mute,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chips() {
    const options = <(String, String)>[
      ('semua', 'Semua'),
      ('camilan', 'Camilan'),
      ('minuman', 'Minuman'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              AppChip(
                label: options[i].$2,
                selected: _category == options[i].$1,
                onTap: () => setState(() => _category = options[i].$1),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final cols = w < 600 ? 2 : (w < 820 ? 3 : 4);
          const pad = 16.0;
          const gap = 12.0;
          final contentW = w > 900 ? 900.0 : w;
          final itemW = (contentW - pad * 2 - gap * (cols - 1)) / cols;
          final scaler = MediaQuery.textScalerOf(context);
          final textBlockH = math.max(
            44.0,
            scaler.scale(14) * 1.35 + 1 + scaler.scale(12) * 1.4,
          );
          final cardExtent = itemW +
              7 +
              textBlockH +
              2 +
              scaler.scale(15) * 1.3 +
              4;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _header()),
                  SliverToBoxAdapter(child: _searchBar()),
                  SliverToBoxAdapter(child: _chips()),
                  if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Text(
                            'Produk tidak ditemukan',
                            style: AppText.body.copyWith(color: AppColors.mute),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 20,
                          crossAxisSpacing: gap,
                          mainAxisExtent: cardExtent,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, i) {
                            final p = items[i];
                            return ListenableBuilder(
                              listenable: widget.cart,
                              builder: (context, _) => ProductCard(
                                product: p,
                                remaining: p.stock - widget.cart.qtyOf(p),
                                onAdd: () => widget.onAdd(p),
                                onRemove: () => widget.onRemove(p),
                                onDetail: () => widget.onDetail(p),
                              ),
                            );
                          },
                          childCount: items.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
