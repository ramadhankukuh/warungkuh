import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Placeholder abu-abu berkilau saat konten dimuat (pengganti spinner).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 10,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kilau = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _kilau.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _kilau,
        builder: (context, _) {
          // Pita terang bergerak dari kiri ke kanan.
          final t = _kilau.value * 4;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(-2 + t, 0),
                end: Alignment(-1 + t, 0),
                colors: const [
                  AppColors.segmentBg,
                  AppColors.surface,
                  AppColors.segmentBg,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Kartu kerangka untuk daftar pesanan/riwayat.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonBox(width: 118, height: 14),
              Spacer(),
              SkeletonBox(width: 76, height: 20, radius: AppRadius.badge),
            ],
          ),
          SizedBox(height: 10),
          SkeletonBox(width: 172, height: 12),
          SizedBox(height: 10),
          SkeletonBox(height: 12),
          SizedBox(height: 6),
          SkeletonBox(width: 220, height: 12),
        ],
      ),
    );
  }
}

/// Daftar kartu kerangka; dipakai saat memuat pesanan/riwayat.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 4,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 24),
  });

  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => const SkeletonCard(),
      ),
    );
  }
}
