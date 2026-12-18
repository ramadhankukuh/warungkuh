import 'package:flutter/material.dart';

import '../api/admin_repository.dart';
import '../api/api_client.dart';
import '../data/products.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

/// 11. Beranda admin: ringkasan hari ini, perlu tindakan, dan menu kelola.
/// Data dari backend bila aktif, selain itu contoh/riwayat lokal.
class AdminHomePage extends StatefulWidget {
  const AdminHomePage({
    super.key,
    required this.onOpenOrders,
    required this.onOpenProducts,
    required this.onOpenCustomers,
    required this.onOpenReports,
    required this.onLogout,
  });

  /// Parameter berisi filter status awal halaman Pesanan
  /// ('menunggu' dari tombol Periksa, 'semua' dari menu Proses pesanan).
  final ValueChanged<String> onOpenOrders;
  final VoidCallback onOpenProducts;
  final VoidCallback onOpenCustomers;
  final ValueChanged<String> onOpenReports;
  final VoidCallback onLogout;

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  final AdminRepository _repo = AdminRepository();
  List<AdminTransaction>? _tx;
  List<AdminCustomer>? _customers;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    if (!_repo.aktif) return;
    try {
      final hasil = await Future.wait([
        _repo.reports(),
        _repo.customers(),
      ]);
      if (!mounted) return;
      setState(() {
        _tx = (hasil[0] as ({List<AdminTransaction> transaksi, int pendapatan}))
            .transaksi;
        _customers = hasil[1] as List<AdminCustomer>;
      });
    } on ApiException {
      // Offline/fallback contoh tetap tampil.
    }
  }

  List<AdminTransaction> get _semuaTx => _tx ?? adminTransactions();
  int get _jumlahKonsumen => _customers?.length ?? 0;

  @override
  Widget build(BuildContext context) {
    final today = adminToday();
    final transactions = _semuaTx;
    final todayTx = transactions.where((t) {
      return t.time.year == today.year &&
          t.time.month == today.month &&
          t.time.day == today.day;
    }).toList();
    final todayTotal = todayTx.fold<int>(0, (s, t) => s + t.total);
    final pending = transactions.where((t) => t.isWaiting).length;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              AdminHeader(
                title: 'Beranda',
                trailing: AppIconButton(
                  icon: Icons.logout,
                  semanticLabel: 'Logout',
                  onPressed: widget.onLogout,
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            label: 'Penjualan hari ini',
                            value: rupiah(todayTotal),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'Pesanan hari ini',
                            value: '${todayTx.length}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            label: 'Produk aktif',
                            value: '${kProducts.length}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'Konsumen',
                            value: '$_jumlahKonsumen',
                          ),
                        ),
                      ],
                    ),
                    if (pending > 0) ...[
                      const SizedBox(height: 12),
                      _PendingBanner(
                        count: pending,
                        onPeriksa: () => widget.onOpenOrders('menunggu'),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Kelola',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _ManageRow(
                            icon: Icons.local_shipping_outlined,
                            title: 'Proses pesanan',
                            subtitle: 'Verifikasi bayar, kirim, selesai',
                            onTap: () => widget.onOpenOrders('semua'),
                          ),
                          _ManageRow(
                            icon: Icons.inventory_2_outlined,
                            title: 'Kelola produk',
                            subtitle: 'Tambah, ubah, hapus menu',
                            onTap: widget.onOpenProducts,
                          ),
                          _ManageRow(
                            icon: Icons.people_outline,
                            title: 'Kelola konsumen',
                            subtitle: 'Data pelanggan dan riwayatnya',
                            onTap: widget.onOpenCustomers,
                          ),
                          _ManageRow(
                            icon: Icons.bar_chart_outlined,
                            title: 'Laporan penjualan global',
                            subtitle: 'Semua transaksi · Excel / PDF',
                            onTap: () => widget.onOpenReports('global'),
                          ),
                          _ManageRow(
                            icon: Icons.calendar_today_outlined,
                            title: 'Laporan penjualan periodik',
                            subtitle: 'Pilih rentang tanggal · Excel / PDF',
                            onTap: () => widget.onOpenReports('periodik'),
                            showDivider: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppText.captionStrong.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.mute,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.priceLarge.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.count, required this.onPeriksa});

  final int count;
  final VoidCallback onPeriksa;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.accentSoft,
      borderColor: AppColors.accentBorder,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count bukti pembayaran menunggu',
                  style: AppText.bodyStrong.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Cek foto transfer lalu setujui pesanan.',
                  style: AppText.caption.copyWith(
                    color: AppColors.accentTextMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppButton(
            label: 'Periksa',
            height: 44,
            fontSize: 13,
            radius: 10,
            expand: false,
            onPressed: onPeriksa,
          ),
        ],
      ),
    );
  }
}

class _ManageRow extends StatelessWidget {
  const _ManageRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: showDivider
              ? const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.line)),
                )
              : null,
          child: Row(
            children: [
              Icon(icon, size: 22, color: AppColors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppText.bodyStrong.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(subtitle, style: AppText.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.mute,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
