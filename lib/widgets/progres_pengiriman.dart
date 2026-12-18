import 'package:flutter/material.dart';

import '../models/receipt.dart';
import '../theme/theme.dart';

/// Timeline 4 tahap simulasi pengiriman ekspedisi:
/// diserahkan ke kurir -> dalam perjalanan -> tiba di tujuan -> diterima.
/// Dipakai di nota konsumen dan sheet proses admin.
class ProgresPengiriman extends StatelessWidget {
  const ProgresPengiriman({
    super.key,
    required this.progres,
    this.padding = const EdgeInsets.all(12),
  });

  final ProgresKirim progres;
  final EdgeInsetsGeometry padding;

  static const List<(IconData, String)> _tahap = [
    (Icons.inventory_2_outlined, 'Diserahkan ke kurir'),
    (Icons.local_shipping_outlined, 'Dalam perjalanan'),
    (Icons.location_on_outlined, 'Tiba di tujuan'),
    (Icons.check_circle_outline, 'Diterima pembeli'),
  ];

  @override
  Widget build(BuildContext context) {
    final aktif = progres.tahap.clamp(1, _tahap.length);
    return Semantics(
      container: true,
      label: 'Progres pengiriman: ${progres.label}. ${progres.detail}',
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.segmentBg,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    progres.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodyStrong.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Tahap $aktif/${progres.totalTahap}',
                  style: AppText.caption.copyWith(
                    fontSize: 12,
                    fontFeatures: AppText.tabular,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              progres.detail,
              style: AppText.caption.copyWith(
                fontSize: 12,
                color: AppColors.bodySoft,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _tahap.length; i++) ...[
                  if (i > 0)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 13),
                        child: Container(
                          height: 2,
                          color: i < aktif ? AppColors.accent : AppColors.line,
                        ),
                      ),
                    ),
                  _TahapDot(
                    icon: _tahap[i].$1,
                    label: _tahap[i].$2,
                    terjangkau: i < aktif,
                    selesai: i < aktif - 1 || (i == aktif - 1 && progres.selesai),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TahapDot extends StatelessWidget {
  const _TahapDot({
    required this.icon,
    required this.label,
    required this.terjangkau,
    required this.selesai,
  });

  final IconData icon;
  final String label;
  final bool terjangkau;
  final bool selesai;

  @override
  Widget build(BuildContext context) {
    final warna = !terjangkau
        ? AppColors.mute
        : (selesai ? AppColors.success : AppColors.accent);
    return SizedBox(
      width: 74,
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: terjangkau ? warna : AppColors.surface,
              border: Border.all(
                color: terjangkau ? warna : AppColors.inputBorder,
              ),
            ),
            child: Icon(
              icon,
              size: 16,
              color: terjangkau ? Colors.white : AppColors.mute,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppText.family,
              fontSize: 10.5,
              fontWeight: terjangkau ? FontWeight.w700 : FontWeight.w500,
              height: 1.25,
              color: terjangkau ? AppColors.ink : AppColors.mute,
            ),
          ),
        ],
      ),
    );
  }
}
