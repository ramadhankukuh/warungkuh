import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/theme.dart';
import 'product_card.dart';

/// 05. Bottom sheet deskripsi produk: foto di atas, spesifikasi, aksi tambah.
class ProductDetailSheet extends StatelessWidget {
  const ProductDetailSheet({
    super.key,
    required this.product,
    required this.remaining,
    required this.onAdd,
  });

  final Product product;
  final int remaining;
  final VoidCallback onAdd;

  List<(String, String)> _specs() {
    if (product.category == 'minuman') {
      final isKopi = product.name.toLowerCase().contains('kopi');
      final isJumbo = product.name.toLowerCase().contains('jumbo');
      return [
        ('Ukuran', isJumbo ? 'Cup 22oz' : 'Cup 16oz'),
        ('Disajikan', isKopi ? 'Panas' : 'Dingin'),
        ('Gula', isKopi ? 'Tanpa gula' : 'Normal'),
      ];
    }
    return [
      ('Porsi', '1 porsi'),
      ('Disajikan', 'Hangat'),
      ('Isi', 'Sesuai menu'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final available = remaining > 0;
    final unit = product.category == 'minuman' ? 'cup' : 'porsi';
    final specs = _specs();

    return FractionallySizedBox(
      heightFactor: 0.78,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x33231A14),
              blurRadius: 32,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: Column(
          children: [
            SizedBox(
              height: 240,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductImage(
                    url: product.imageUrl,
                    fit: BoxFit.cover,
                    cacheWidth: 800,
                    alignment: const Alignment(0, -0.2),
                  ),
                  Positioned(
                    top: 8,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: AppIconButton(
                      icon: Icons.close,
                      semanticLabel: 'Tutup deskripsi',
                      onPressed: () => Navigator.of(context).pop(),
                      background: AppColors.surface,
                      borderColor: AppColors.surface,
                      color: AppColors.ink,
                      radius: 22,
                      size: 44,
                      iconSize: 20,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          constraints: const BoxConstraints(minHeight: 26),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Text(
                            product.categoryLabel,
                            style: const TextStyle(
                              fontFamily: AppText.family,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accentText,
                            ),
                          ),
                        ),
                        Text(
                          'Sisa $remaining $unit',
                          style: AppText.captionStrong,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(product.name, style: AppText.h1),
                    const SizedBox(height: 4),
                    PriceText(
                      product.price,
                      style: AppText.priceLarge.copyWith(
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(product.description, style: AppText.bodySoft),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 24,
                      runSpacing: 12,
                      children: [
                        for (final s in specs)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                s.$1,
                                style: AppText.caption.copyWith(
                                  color: AppColors.mute,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.$2,
                                style: AppText.captionStrong.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: AppColors.paper,
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: AppButton(
                        label: 'Tutup',
                        variant: AppButtonVariant.outline,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        label: available ? 'Tambah ke total' : 'Stok habis',
                        icon: Icons.add,
                        onPressed: available
                            ? () {
                                Navigator.of(context).pop();
                                onAdd();
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
