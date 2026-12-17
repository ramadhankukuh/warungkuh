import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/theme.dart';

/// Gambar produk offline dengan fallback jika aset bermasalah.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.alignment = Alignment.center,
  });

  final String url;
  final BoxFit fit;
  final int? cacheWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      url,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      errorBuilder: (context, error, stack) => Container(
        color: AppColors.photoBg,
        alignment: Alignment.center,
        child: const Icon(
          Icons.fastfood_outlined,
          size: 36,
          color: AppColors.mute,
        ),
      ),
    );
  }
}

/// Kartu produk 03: gambar persegi, stepper di atas gambar bila qty > 0,
/// nama + chevron membuka deskripsi, harga tabular.
/// - ketuk FOTO   -> tambah 1
/// - tahan FOTO   -> kurangi 1
/// - ketuk NAMA   -> deskripsi produk
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.remaining,
    required this.onAdd,
    required this.onRemove,
    required this.onDetail,
  });

  final Product product;
  final int remaining;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final soldOut = remaining <= 0;
    final qty = product.stock - remaining;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  button: true,
                  label: soldOut
                      ? 'Foto ${product.name}, stok habis'
                      : 'Foto ${product.name}, ketuk untuk tambah',
                  hint: soldOut ? null : 'Tahan untuk kurangi',
                  excludeSemantics: true,
                  onTap: onAdd,
                  onLongPress: onRemove,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onAdd,
                    onLongPress: onRemove,
                    child: ProductImage(
                      url: product.imageUrl,
                      cacheWidth: 400,
                    ),
                  ),
                ),
                if (soldOut)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        'Habis',
                        style: AppText.captionStrong.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ),
                if (qty <= 0)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: IgnorePointer(
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                else
                  Positioned(
                    left: 8,
                    bottom: 4,
                    child: SizedBox(
                      width: 106,
                      height: 44,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 4,
                            bottom: 4,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.chip),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _StepperButton(
                                icon: Icons.remove,
                                color: AppColors.mute,
                                semanticLabel: 'Kurangi ${product.name}',
                                onTap: onRemove,
                              ),
                              SizedBox(
                                width: 18,
                                height: 44,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '$qty',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: AppText.family,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                        fontFeatures: AppText.tabular,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _StepperButton(
                                icon: Icons.add,
                                color: AppColors.accent,
                                semanticLabel: 'Tambah ${product.name}',
                                onTap: onAdd,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 7),
        Semantics(
          button: true,
          label: 'Lihat deskripsi ${product.name}',
          excludeSemantics: true,
          onTap: onDetail,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onDetail,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.title,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right,
                        size: 14,
                        color: AppColors.mute,
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    product.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        PriceText(product.price),
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.color,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: Icon(icon, size: 16, color: color)),
        ),
      ),
    );
  }
}
