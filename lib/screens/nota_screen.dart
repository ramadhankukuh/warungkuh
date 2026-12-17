import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../api/api_client.dart';
import '../api/orders_repository.dart';
import '../config.dart';
import '../models/receipt.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/nota_pdf.dart';
import '../widgets/common.dart';

/// 08. Nota pesanan: konfirmasi pesanan diterima dan rincian nota.
/// Setelah bayar di browser Midtrans, status di sini menyegarkan sendiri
/// saat aplikasi kembali aktif (webhook mengubah status di server).
class NotaScreen extends StatefulWidget {
  const NotaScreen({super.key, required this.data, this.fresh = false});

  /// true bila baru selesai checkout (tampilkan banner sukses).
  final bool fresh;

  final ReceiptData data;

  @override
  State<NotaScreen> createState() => _NotaScreenState();
}

class _NotaScreenState extends State<NotaScreen> {
  late ReceiptData data = widget.data;

  final OrderRepository _orders = OrderRepository();

  late final AppLifecycleListener? _lifecycle = data.orderId == null
      ? null
      : AppLifecycleListener(onResume: _segarkanStatus);

  @override
  void initState() {
    super.initState();
    _segarkanStatus();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  // Webhook Midtrans mengubah status di server; tarik ulang saat app aktif lagi.
  Future<void> _segarkanStatus() async {
    final id = data.orderId;
    if (id == null || !_orders.aktif) return;
    try {
      final baru = await _orders.detail(id);
      if (!mounted || baru.status == data.status) return;
      setState(() => data = baru);
    } on ApiException {
      // Offline: status terakhir tetap tampil.
    }
  }

  String get _subtitle {
    if (data.isWaiting) {
      return 'Bukti pembayaran sudah terunggah dan menunggu verifikasi admin.';
    }
    if (data.method == 'Bayar di tempat') {
      return 'Pesananmu sedang diproses dan dibayar tunai saat pesanan tiba.';
    }
    if (data.isCompleted) {
      return 'Pesanan sudah selesai. Terima kasih sudah berbelanja di WarungKuh.';
    }
    return 'Pesananmu sedang diproses.';
  }

  Future<void> _simpanPdf(BuildContext context) async {
    try {
      final bytes = await buatPdfNota(data);
      await Printing.sharePdf(bytes: bytes, filename: 'nota-${data.invoice}.pdf');
    } catch (_) {
      if (context.mounted) showPillToast(context, 'Gagal membuat PDF nota.');
    }
  }

  Future<void> _cetak(BuildContext context) async {
    try {
      await Printing.layoutPdf(onLayout: (_) => buatPdfNota(data));
    } catch (_) {
      if (context.mounted) showPillToast(context, 'Gagal membuka dialog cetak.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Column(
        children: [
          if (!widget.fresh)
            SafeArea(
              bottom: false,
              child: SizedBox(
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          tooltip: 'Kembali',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.chevron_left,
                            size: 24,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          'Nota',
                          style: TextStyle(
                            fontFamily: AppText.family,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.18,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    widget.fresh ? 28 : 12,
                    16,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.fresh) ...[
                        Center(
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              color: AppColors.successSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check,
                              size: 26,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Pesanan diterima',
                          textAlign: TextAlign.center,
                          style: AppText.h2,
                        ),
                        const SizedBox(height: 4),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: Text(
                              _subtitle,
                              textAlign: TextAlign.center,
                              style: AppText.body.copyWith(
                                fontSize: 13,
                                height: 1.5,
                                color: AppColors.mute,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ] else
                        const SizedBox(height: 4),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: _NotaContent(data: data),
                      ),
                      if (widget.fresh) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: Semantics(
                            button: true,
                            label: 'Kembali ke katalog',
                            excludeSemantics: true,
                            onTap: () => Navigator.of(context).pop(),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => Navigator.of(context).pop(),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 44),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      'Kembali ke katalog',
                                      style: AppText.bodyStrong.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 148,
                          child: AppButton(
                            label: 'Simpan PDF',
                            variant: AppButtonVariant.outline,
                            icon: Icons.download_outlined,
                            onPressed: () => _simpanPdf(context),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppButton(
                            label: 'Cetak nota',
                            icon: Icons.print_outlined,
                            onPressed: () => _cetak(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotaContent extends StatelessWidget {
  const _NotaContent({required this.data});

  final ReceiptData data;

  TextStyle get _valueStyle => const TextStyle(
        fontFamily: AppText.family,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.55,
        color: AppColors.ink,
      );

  @override
  Widget build(BuildContext context) {
    final statusColor =
        data.isCompleted ? AppColors.success : AppColors.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Image.asset(
              'assets/logo.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
              cacheWidth: 80,
              semanticLabel: 'Logo $kStoreName',
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kStoreName,
                    style: AppText.bodyStrong.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(kStoreAddress, style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
        const DashedLine(),
        _NotaRow(
          label: 'No. nota',
          child: Text(
            data.invoice,
            style: _valueStyle.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: AppText.tabular,
            ),
          ),
        ),
        _NotaRow(
          label: 'Tanggal',
          child: Text(
            formatDateTime(data.time),
            style: _valueStyle.copyWith(fontFeatures: AppText.tabular),
          ),
        ),
        _NotaRow(
          label: 'Pelanggan',
          child: Text(data.customer, style: _valueStyle),
        ),
        const DashedLine(),
        for (final l in data.lines)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: l.name, style: _valueStyle),
                      TextSpan(
                        text: ' ${l.qty} ×',
                        style: _valueStyle.copyWith(
                          fontWeight: FontWeight.w500,
                          color: AppColors.mute,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatAngka(l.total),
                style: _valueStyle.copyWith(fontFeatures: AppText.tabular),
              ),
            ],
          ),
        const DashedLine(),
        _NotaRow(
          label: 'Subtotal',
          child: Text(
            formatAngka(data.subtotal),
            style: _valueStyle.copyWith(fontFeatures: AppText.tabular),
          ),
        ),
        _NotaRow(
          label: 'Ongkir · ${data.shippingPackage}',
          child: Text(
            data.shippingCost == 0
                ? 'Gratis'
                : formatAngka(data.shippingCost),
            style: _valueStyle.copyWith(fontFeatures: AppText.tabular),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                'Total',
                style: AppText.priceMedium.copyWith(
                  fontSize: 17,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: PriceText(
                  data.total,
                  style: AppText.priceMedium.copyWith(
                    fontSize: 17,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
        const DashedLine(),
        _NotaRow(
          label: 'Metode',
          child: Text(data.method, style: _valueStyle),
        ),
        _NotaRow(
          label: 'Status',
          child: Text(
            data.status,
            textAlign: TextAlign.right,
            style: _valueStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _NotaRow extends StatelessWidget {
  const _NotaRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final labelStyle = AppText.body.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.55,
      color: AppColors.mute,
    );
    if (MediaQuery.textScalerOf(context).scale(13) > 17) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: labelStyle),
          Align(alignment: Alignment.centerLeft, child: child),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(label, style: labelStyle),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: Align(alignment: Alignment.topRight, child: child),
        ),
      ],
    );
  }
}
