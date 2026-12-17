import 'package:flutter/material.dart';

import '../models/receipt.dart';
import '../models/transaction_store.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'nota_screen.dart';

/// 09. Riwayat belanja: filter Semua / Diproses / Selesai dan kartu nota.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _filter = 'semua';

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
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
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
                    final items = TransactionStore.instance.items
                        .where(_matches)
                        .toList();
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
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) =>
                          _HistoryCard(receipt: items[i]),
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
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => NotaScreen(data: receipt)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                foreground: ok ? AppColors.success : AppColors.accentText,
                background: ok ? AppColors.successSoft : AppColors.accentSoft,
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
          const SizedBox(height: 10),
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
}
