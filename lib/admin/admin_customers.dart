import 'package:flutter/material.dart';

import '../api/admin_repository.dart';
import '../api/api_client.dart';
import '../services/auth_service.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

/// 13. Kelola konsumen: daftar pelanggan lokal, cari, dan detail singkat.
class AdminCustomersPage extends StatefulWidget {
  const AdminCustomersPage({super.key});

  @override
  State<AdminCustomersPage> createState() => _AdminCustomersPageState();
}

class _AdminCustomersPageState extends State<AdminCustomersPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  List<AdminCustomer> _customers = List.of(kSampleCustomers);

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    // Backend: data konsumen nyata (jumlah pesanan + total belanja).
    final repo = AdminRepository();
    if (repo.aktif) {
      try {
        final customers = await repo.customers();
        if (!mounted) return;
        setState(() => _customers = customers);
        return;
      } on ApiException {
        // Server gagal -> jatuh ke jalur lokal di bawah.
      }
    }
    try {
      final accounts = await AuthService.registeredAccounts();
      if (!mounted) return;
      final merged = List<AdminCustomer>.of(kSampleCustomers);
      final usernames =
          merged.map((c) => c.username.toLowerCase()).toSet();
      for (final a in accounts) {
        if (a.role == 'admin') continue;
        final u = a.username.trim();
        if (u.isEmpty || usernames.contains(u.toLowerCase())) continue;
        usernames.add(u.toLowerCase());
        merged.add(
          AdminCustomer(
            nama: a.nama,
            username: u,
            orders: 0,
            totalSpend: 0,
            phone: '-',
            address: '-',
          ),
        );
      }
      setState(() => _customers = merged);
    } catch (_) {
      // Data contoh tetap tampil bila akun lokal tidak terbaca.
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AdminCustomer> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _customers;
    return _customers
        .where((c) =>
            c.nama.toLowerCase().contains(q) ||
            c.username.toLowerCase().contains(q))
        .toList();
  }

  void _showDetail(AdminCustomer customer) {
    final tx = adminTransactions()
        .where((t) => t.customer == customer.nama)
        .take(5)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      barrierColor: AppColors.scrim,
      sheetAnimationStyle: kSheetAnimationStyle,
      constraints: const BoxConstraints(maxWidth: 448),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.8;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.inputBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                  child: Row(
                    children: [
                      _Avatar(customer: customer, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(customer.nama, style: AppText.h3),
                            Text(
                              '@${customer.username}',
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                      AppIconButton(
                        icon: Icons.close,
                        semanticLabel: 'Tutup',
                        onPressed: () => Navigator.of(ctx).pop(),
                        bordered: false,
                        background: Colors.transparent,
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _DetailStat(
                                      label: 'Pesanan',
                                      value: '${customer.orders}',
                                    ),
                                  ),
                                  Expanded(
                                    child: _DetailStat(
                                      label: 'Total belanja',
                                      value: rupiah(customer.totalSpend),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 20),
                              _DetailRow(label: 'No. HP', value: customer.phone),
                              const SizedBox(height: 6),
                              _DetailRow(
                                label: 'Alamat',
                                value: customer.address,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Riwayat pesanan',
                          style: AppText.label.copyWith(color: AppColors.mute),
                        ),
                        const SizedBox(height: 8),
                        if (tx.isEmpty)
                          Text(
                            'Belum ada riwayat pesanan.',
                            style: AppText.body.copyWith(
                              color: AppColors.mute,
                              fontSize: 13,
                            ),
                          )
                        else
                          AppCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (var i = 0; i < tx.length; i++)
                                  Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 52),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: i == tx.length - 1
                                        ? null
                                        : const BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                color: AppColors.line,
                                              ),
                                            ),
                                          ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                tx[i].invoice,
                                                style: AppText.captionStrong
                                                    .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.ink,
                                                  fontFeatures:
                                                      AppText.tabular,
                                                ),
                                              ),
                                              Text(
                                                '${formatHariBulan(tx[i].time)} · ${tx[i].status}',
                                                style: AppText.caption,
                                              ),
                                            ],
                                          ),
                                        ),
                                        PriceText(
                                          tx[i].total,
                                          style: AppText.price
                                              .copyWith(fontSize: 13),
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
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              AdminHeader(
                title: 'Kelola konsumen',
                subtitle: '${_customers.length} konsumen terdaftar',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: AdminSearchField(
                  controller: _search,
                  hint: 'Cari nama atau username',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: items.isEmpty
                    ? const AppCard(
                        padding: EdgeInsets.zero,
                        child: AdminEmptyState(
                          icon: Icons.people_outline,
                          message: 'Konsumen tidak ditemukan.',
                        ),
                      )
                    : AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < items.length; i++)
                              _CustomerRow(
                                customer: items[i],
                                showDivider: i != items.length - 1,
                                onTap: () => _showDetail(items[i]),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.customer, this.size = 44});

  final AdminCustomer customer;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.accentSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        customer.initial,
        style: TextStyle(
          fontFamily: AppText.family,
          fontSize: size * 0.39,
          fontWeight: FontWeight.w800,
          color: AppColors.accentText,
        ),
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({
    required this.customer,
    required this.showDivider,
    required this.onTap,
  });

  final AdminCustomer customer;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${customer.nama}, @${customer.username}, '
          '${customer.orders} pesanan, ${rupiah(customer.totalSpend)}',
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
          decoration: showDivider
              ? const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.line)),
                )
              : null,
          child: Row(
            children: [
              _Avatar(customer: customer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      customer.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title,
                    ),
                    Text(
                      '@${customer.username} · ${customer.orders} pesanan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              PriceText(
                customer.totalSpend,
                style: AppText.price.copyWith(fontSize: 13),
              ),
              const SizedBox(width: 12),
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

class _DetailStat extends StatelessWidget {
  const _DetailStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.caption),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppText.price.copyWith(fontSize: 16),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(label, style: AppText.body.copyWith(
            fontSize: 13,
            color: AppColors.mute,
            fontWeight: FontWeight.w500,
          )),
        ),
        Expanded(
          child: Text(
            value,
            style: AppText.bodyStrong.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
