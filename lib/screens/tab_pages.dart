import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/orders_repository.dart';
import '../models/receipt.dart';
import '../models/transaction_store.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/launcher.dart';
import '../widgets/common.dart';
import '../widgets/skeleton.dart';
import 'nota_screen.dart';

/// 09. Riwayat belanja: filter Semua / Diproses / Selesai dan kartu nota.
/// Backend bila API aktif, selain itu riwayat lokal (TransactionStore).
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _filter = 'semua';
  final OrderRepository _orders = OrderRepository();
  List<ReceiptData>? _api;
  String? _galat;

  @override
  void initState() {
    super.initState();
    if (_orders.aktif) _muat();
  }

  Future<void> _muat() async {
    try {
      final items = await _orders.riwayat();
      if (!mounted) return;
      setState(() {
        _api = items;
        _galat = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _galat = e.message);
      showPillToast(context, '${e.message} Menampilkan riwayat lokal.');
    }
  }

  bool _matches(ReceiptData r) {
    switch (_filter) {
      case 'diproses':
        return !r.isCompleted;
      case 'selesai':
        return r.isCompleted;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Text('Riwayat belanja', style: AppText.h1),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    AppChip(
                      label: 'Semua',
                      selected: _filter == 'semua',
                      onTap: () => setState(() => _filter = 'semua'),
                    ),
                    const SizedBox(width: 8),
                    AppChip(
                      label: 'Diproses',
                      selected: _filter == 'diproses',
                      onTap: () => setState(() => _filter = 'diproses'),
                    ),
                    const SizedBox(width: 8),
                    AppChip(
                      label: 'Selesai',
                      selected: _filter == 'selesai',
                      onTap: () => setState(() => _filter = 'selesai'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: TransactionStore.instance,
                  builder: (context, _) {
                    if (_orders.aktif && _api == null && _galat == null) {
                      return const SkeletonList(count: 3);
                    }
                    // Server gagal -> tampilkan riwayat lokal sebagai cadangan.
                    final items =
                        (_api ?? TransactionStore.instance.items).where(_matches).toList();
                    if (items.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.receipt_long_outlined,
                                size: 48,
                                color: AppColors.mute,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _filter == 'semua'
                                    ? 'Belum ada riwayat belanja.'
                                    : 'Belum ada pesanan di status ini.',
                                textAlign: TextAlign.center,
                                style: AppText.body.copyWith(
                                  color: AppColors.mute,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: _muat,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) =>
                            _HistoryCard(receipt: items[i]),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.receipt});

  final ReceiptData receipt;

  @override
  Widget build(BuildContext context) {
    final summary = receipt.lines.map((l) => '${l.name} ×${l.qty}').join(', ');
    final ok = receipt.isCompleted;
    final cancelled = receipt.isCancelled;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push<void>(
        fadeRoute<void>(builder: (_) => NotaScreen(data: receipt)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  receipt.invoice,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppText.family,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    fontFeatures: AppText.tabular,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: receipt.status,
                foreground: ok
                    ? AppColors.success
                    : (cancelled ? AppColors.danger : AppColors.accentText),
                background: ok
                    ? AppColors.successSoft
                    : (cancelled
                        ? AppColors.dangerSoft
                        : AppColors.accentSoft),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(formatTanggal(receipt.time), style: AppText.caption),
          const SizedBox(height: 8),
          Text(
            summary,
            style: AppText.body.copyWith(fontSize: 13, height: 1.45),
          ),
          if (receipt.pengiriman != null) ...[
            const SizedBox(height: 4),
            Text(
              receipt.pengiriman!.detail,
              style: AppText.caption.copyWith(
                fontSize: 12,
                color: AppColors.accentText,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (receipt.resi.isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Resi ${receipt.resi}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: 'Lacak paket resi ${receipt.resi}',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => openExternal(context, _urlLacak(receipt)),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          'Lacak Paket',
                          style: AppText.captionStrong.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              Expanded(
                child: PriceText(
                  receipt.total,
                  style: AppText.price.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Lihat nota',
                style: AppText.bodyStrong.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tautan pelacak resi kurir; kurir tak dikenal -> pencarian Google.
  Uri _urlLacak(ReceiptData r) {
    final kurir = r.shippingPackage.split('·').first.trim().toLowerCase();
    final resi = Uri.encodeComponent(r.resi);
    return switch (kurir) {
      'jne' => Uri.https('www.jne.co.id', '/id/id/track_trace', {'awb': r.resi}),
      'jnt' => Uri.https('www.jet.co.id', '/track'),
      'sicepat' => Uri.https('sicepat.com', '/checkAwb/$resi'),
      'wahana' => Uri.https('www.wahana.com', '/'),
      _ => Uri.https('www.google.com', '/search', {'q': '$kurir lacak resi $resi'}),
    };
  }
}
