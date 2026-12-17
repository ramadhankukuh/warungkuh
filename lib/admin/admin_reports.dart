import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../api/admin_repository.dart';
import '../api/api_client.dart';
import '../theme/theme.dart';
import '../utils/ekspor_laporan.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

/// 14. Laporan penjualan global & periodik dengan grafik mingguan,
/// tabel transaksi, dan export Excel / PDF yang bisa dibuka.
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key, this.initialMode = 'periodik'});

  final String initialMode;

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  late String _mode = widget.initialMode;
  late DateTime _from = adminToday().subtract(const Duration(days: 16));
  late DateTime _to = adminToday();
  bool _mengirim = false;

  final AdminRepository _repo = AdminRepository();
  List<AdminTransaction>? _tx;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    if (!_repo.aktif) return;
    try {
      final hasil = await _repo.reports();
      if (!mounted) return;
      setState(() => _tx = hasil.transaksi);
    } on ApiException {
      // Offline -> contoh/riwayat lokal tetap tampil.
    }
  }

  bool get _isPeriodic => _mode == 'periodik';

  List<AdminTransaction> get _semua => _tx ?? adminTransactions();

  List<AdminTransaction> get _filtered {
    final all = _semua;
    if (!_isPeriodic) return all;
    final start = DateTime(_from.year, _from.month, _from.day);
    final endExclusive = DateTime(_to.year, _to.month, _to.day)
        .add(const Duration(days: 1));
    return all
        .where((t) => !t.time.isBefore(start) && t.time.isBefore(endExclusive))
        .toList();
  }

  Future<void> _pickFrom() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(2020),
      lastDate: adminToday().add(const Duration(days: 365)),
      helpText: 'Pilih tanggal mulai',
    );
    if (picked == null || !mounted) return;
    if (picked.isAfter(_to)) {
      showPillToast(context, 'Tanggal mulai melewati tanggal akhir.');
      return;
    }
    setState(() => _from = picked);
  }

  Future<void> _pickTo() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _to,
      firstDate: DateTime(2020),
      lastDate: adminToday().add(const Duration(days: 365)),
      helpText: 'Pilih tanggal akhir',
    );
    if (picked == null || !mounted) return;
    if (picked.isBefore(_from)) {
      showPillToast(context, 'Tanggal akhir sebelum tanggal mulai.');
      return;
    }
    setState(() => _to = picked);
  }

  Future<void> _export(String format) async {
    if (_mengirim) return;
    final tx = _filtered;
    try {
      setState(() => _mengirim = true);
      final rows = <List<String>>[
        ['No. Nota', 'Tanggal', 'Konsumen', 'Metode', 'Status', 'Total'],
        for (final t in tx)
          [
            t.invoice,
            formatTanggal(t.time),
            t.customer,
            t.method,
            t.status,
            formatAngka(t.total),
          ],
      ];
      final total = tx.fold<int>(0, (s, t) => s + t.total);
      final periode = _isPeriodic
          ? '${formatTanggalSlash(_from)} – ${formatTanggalSlash(_to)}'
          : 'Semua transaksi';
      if (format == 'Excel') {
        await bagikanFile(
          nama: 'laporan-warungkuh.xlsx',
          bytes: excelBytes(rows),
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
      } else {
        final bytes = await buatPdfTabel(
          judul: 'Laporan Penjualan WarungKuh',
          subjudul: '$periode · ${tx.length} transaksi',
          headers: rows.first,
          rows: rows.sublist(1),
          footnote: 'Total: ${rupiah(total)}',
        );
        await Printing.sharePdf(bytes: bytes, filename: 'laporan-warungkuh.pdf');
      }
      if (!mounted) return;
      showPillToast(context, 'Laporan $format siap dibagikan.');
    } catch (_) {
      if (!mounted) return;
      showPillToast(context, 'Gagal menyiapkan laporan $format.');
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = _filtered;
    final total = tx.fold<int>(0, (s, t) => s + t.total);
    final buckets = _buildBuckets(tx);

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AdminHeader(title: 'Laporan penjualan'),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                            child: _ModeSegment(
                              mode: _mode,
                              onChanged: (m) => setState(() => _mode = m),
                            ),
                          ),
                          if (_isPeriodic)
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _DateBox(
                                      label: 'Dari',
                                      date: _from,
                                      onTap: _pickFrom,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _DateBox(
                                      label: 'Sampai',
                                      date: _to,
                                      onTap: _pickTo,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _SummaryCard(
                                    label: 'Total penjualan',
                                    child: PriceText(
                                      total,
                                      style: AppText.priceLarge.copyWith(
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 104,
                                  child: _SummaryCard(
                                    label: 'Transaksi',
                                    child: Text(
                                      '${tx.length}',
                                      style: AppText.priceLarge.copyWith(
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                            child: _WeeklyChart(buckets: buckets),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                    if (tx.isEmpty)
                      const SliverToBoxAdapter(
                        child: AdminEmptyState(
                          icon: Icons.receipt_long_outlined,
                          message: 'Tidak ada transaksi di periode ini.',
                        ),
                      )
                    else ...[
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: _TableHeader(),
                        ),
                      ),
                      SliverList.builder(
                        itemCount: tx.length,
                        itemBuilder: (context, i) => _TableRow(
                          tx: tx[i],
                          isLast: i == tx.length - 1,
                        ),
                      ),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                ),
              ),
              _ExportBar(
                onExcel: () => _export('Excel'),
                onPdf: () => _export('PDF'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_ChartBucket> _buildBuckets(List<AdminTransaction> tx) {
    DateTime start;
    DateTime end;
    if (_isPeriodic) {
      start = DateTime(_from.year, _from.month, _from.day);
      end = DateTime(_to.year, _to.month, _to.day);
    } else if (tx.isEmpty) {
      return const [];
    } else {
      final earliest = tx
          .map((t) => t.time)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final latest =
          tx.map((t) => t.time).reduce((a, b) => a.isAfter(b) ? a : b);
      start = DateTime(earliest.year, earliest.month, earliest.day);
      end = DateTime(latest.year, latest.month, latest.day);
    }

    final totalDays = end.difference(start).inDays + 1;
    if (totalDays <= 0) return const [];

    var spans = <({DateTime start, DateTime end})>[];
    var cursor = start;
    while (!cursor.isAfter(end)) {
      var bucketEnd = cursor.add(const Duration(days: 6));
      if (bucketEnd.isAfter(end)) bucketEnd = end;
      spans.add((start: cursor, end: bucketEnd));
      cursor = bucketEnd.add(const Duration(days: 1));
    }
    // Batasi jumlah batang agar tetap terbaca pada layar sempit.
    if (spans.length > 6) {
      final per = (totalDays / 6).ceil();
      spans = [];
      for (var i = 0; i < 6; i++) {
        final s = start.add(Duration(days: i * per));
        if (s.isAfter(end)) break;
        var e = start.add(Duration(days: (i + 1) * per - 1));
        if (e.isAfter(end)) e = end;
        spans.add((start: s, end: e));
      }
    }

    return [
      for (final s in spans)
        _ChartBucket(
          start: s.start,
          end: s.end,
          total: tx
              .where((t) {
                final d = DateTime(t.time.year, t.time.month, t.time.day);
                return !d.isBefore(s.start) && !d.isAfter(s.end);
              })
              .fold<int>(0, (sum, t) => sum + t.total),
        ),
    ];
  }
}

class _ChartBucket {
  const _ChartBucket({
    required this.start,
    required this.end,
    required this.total,
  });

  final DateTime start;
  final DateTime end;
  final int total;
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({required this.mode, required this.onChanged});

  final String mode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.segmentBg,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentTab(
              label: 'Global',
              selected: mode == 'global',
              onTap: () => onChanged('global'),
            ),
          ),
          Expanded(
            child: _SegmentTab(
              label: 'Periodik',
              selected: mode == 'periodik',
              onTap: () => onChanged('periodik'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border: selected
                      ? Border.all(color: AppColors.line)
                      : null,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppText.family,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? AppColors.ink : AppColors.mute,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = formatTanggalSlash(date);
    return Semantics(
      button: true,
      label: 'Tanggal $label, $value',
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: AppText.small.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.mute,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppText.family,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                      color: AppColors.ink,
                      fontFeatures: AppText.tabular,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: child,
          ),
        ],
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.buckets});

  final List<_ChartBucket> buckets;

  String _label(_ChartBucket b) {
    final sameMonth = b.start.month == b.end.month;
    if (b.start.day == b.end.day) {
      return '${b.end.day} ${bulanSingkat(b.end)}';
    }
    if (sameMonth) {
      return '${b.start.day}–${b.end.day} ${bulanSingkat(b.end)}';
    }
    return '${b.start.day} ${bulanSingkat(b.start)}–'
        '${b.end.day} ${bulanSingkat(b.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final maxTotal = buckets.fold<int>(
      0,
      (m, b) => b.total > m ? b.total : m,
    );
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: buckets.isEmpty
          ? const SizedBox(
              height: 96,
              child: Center(
                child: Text(
                  'Belum ada data untuk digrafikkan.',
                  style: AppText.caption,
                ),
              ),
            )
          : Column(
              children: [
                Container(
                  height: 76,
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.line)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < buckets.length; i++) ...[
                        if (i > 0) const SizedBox(width: 14),
                        Expanded(
                          child: _ChartBar(
                            total: buckets[i].total,
                            maxTotal: maxTotal,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 0; i < buckets.length; i++) ...[
                      if (i > 0) const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _label(buckets[i]),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.small.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.mute,
                            fontFeatures: AppText.tabular,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
    );
  }
}

class _ChartBar extends StatelessWidget {
  const _ChartBar({required this.total, required this.maxTotal});

  final int total;
  final int maxTotal;

  @override
  Widget build(BuildContext context) {
    final ratio = maxTotal <= 0 ? 0.0 : total / maxTotal;
    final barHeight = total <= 0 ? 2.0 : (ratio * 50).clamp(6.0, 50.0);
    return Semantics(
      label: 'Penjualan ${rupiah(total)}',
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupiahRingkas(total),
              maxLines: 1,
              style: AppText.small.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
                fontFeatures: AppText.tabular,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: double.infinity,
            height: barHeight,
            decoration: BoxDecoration(
              color: total <= 0 ? AppColors.line : AppColors.accent,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final style = AppText.captionStrong.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.mute,
    );
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.tableHeader,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        border: Border(
          top: BorderSide(color: AppColors.line),
          left: BorderSide(color: AppColors.line),
          right: BorderSide(color: AppColors.line),
          bottom: BorderSide(color: AppColors.line),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      height: 34,
      child: Row(
        children: [
          Expanded(flex: 46, child: Text('No. nota', style: style)),
          Expanded(flex: 22, child: Text('Tanggal', style: style)),
          Expanded(
            flex: 32,
            child: Text('Total', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({required this.tx, required this.isLast});

  final AdminTransaction tx;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    const invoiceStyle = TextStyle(
      fontFamily: AppText.family,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
      fontFeatures: AppText.tabular,
    );
    const cellStyle = TextStyle(
      fontFamily: AppText.family,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppColors.ink,
      fontFeatures: AppText.tabular,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(
            left: BorderSide(color: AppColors.line),
            right: BorderSide(color: AppColors.line),
            bottom: BorderSide(color: AppColors.line),
          ),
          borderRadius: isLast
              ? const BorderRadius.vertical(bottom: Radius.circular(14))
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              flex: 46,
              child: Text(
                tx.invoice,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: invoiceStyle,
              ),
            ),
            Expanded(
              flex: 22,
              child: Text(
                formatHariBulan(tx.time),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: cellStyle,
              ),
            ),
            Expanded(
              flex: 32,
              child: Text(
                formatAngka(tx.total),
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: invoiceStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportBar extends StatelessWidget {
  const _ExportBar({required this.onExcel, required this.onPdf});

  final VoidCallback onExcel;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Excel',
                icon: Icons.download_outlined,
                variant: AppButtonVariant.outline,
                onPressed: onExcel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: 'PDF',
                icon: Icons.download_outlined,
                onPressed: onPdf,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
