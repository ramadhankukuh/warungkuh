import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';

import '../api/api_client.dart';
import '../api/orders_repository.dart';
import '../config.dart';
import '../models/receipt.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/nota_pdf.dart';
import '../widgets/common.dart';
import '../widgets/progres_pengiriman.dart';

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

  static const String _rekening = '1234 5678 90';

  final OrderRepository _orders = OrderRepository();

  AppLifecycleListener? _lifecycle;
  Timer? _poll;
  bool _mengunggah = false;

  @override
  void initState() {
    super.initState();
    if (data.orderId != null) {
      _lifecycle = AppLifecycleListener(onResume: _segarkanStatus);
    }
    _segarkanStatus();
    _aturPolling();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }

  /// Polling ringan selama pesanan masih berjalan agar simulasi pengiriman
  /// dan perubahan status dari webhook Midtrans ikut terlihat.
  void _aturPolling() {
    final perlu = data.orderId != null &&
        _orders.aktif &&
        !data.isCompleted &&
        !data.isCancelled;
    if (perlu && _poll == null) {
      _poll = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _segarkanStatus(),
      );
    } else if (!perlu) {
      _poll?.cancel();
      _poll = null;
    }
  }

  // Webhook Midtrans / simulasi pengiriman mengubah status di server.
  Future<void> _segarkanStatus() async {
    final id = data.orderId;
    if (id == null || !_orders.aktif) return;
    try {
      final baru = await _orders.detail(id);
      if (!mounted) return;
      final berubah = baru.status != data.status ||
          baru.pengiriman?.tahap != data.pengiriman?.tahap ||
          baru.proof != data.proof;
      if (berubah) setState(() => data = baru);
      _aturPolling();
    } on ApiException {
      // Offline: status terakhir tetap tampil.
    }
  }

  /// Unggah (ulang) bukti bayar manual setelah ditolak admin / belum sempat.
  Future<void> _unggahUlangBukti() async {
    final id = data.orderId;
    if (id == null || !_orders.aktif || _mengunggah) return;
    final sumber = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      barrierColor: AppColors.scrim,
      sheetAnimationStyle: kSheetAnimationStyle,
      constraints: const BoxConstraints(maxWidth: 448),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Unggah bukti pembayaran', style: AppText.h3),
            ),
            const SizedBox(height: 2),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('JPG atau PNG, maksimal 2 MB', style: AppText.caption),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text(
                'Pilih dari galeri',
                style: TextStyle(
                  fontFamily: AppText.family,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text(
                'Ambil foto',
                style: TextStyle(
                  fontFamily: AppText.family,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (sumber == null || !mounted) return;
    setState(() => _mengunggah = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: sumber,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) {
        if (mounted) setState(() => _mengunggah = false);
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        setState(() => _mengunggah = false);
        showPillToast(context, 'Ukuran foto melebihi 2 MB.');
        return;
      }
      await _orders.unggahBukti(id, bytes, file.name);
      final baru = await _orders.detail(id);
      if (!mounted) return;
      setState(() {
        data = baru;
        _mengunggah = false;
      });
      _aturPolling();
      showPillToast(context, 'Bukti pembayaran terunggah.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _mengunggah = false);
      showPillToast(context, e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _mengunggah = false);
      showPillToast(context, 'Tidak dapat membuka galeri atau kamera.');
    }
  }

  bool get _perluUnggahUlang =>
      _orders.aktif &&
      data.orderId != null &&
      data.isUnpaid &&
      data.method != 'Bayar online';

  String get _subtitle {
    if (data.isCancelled) {
      return 'Pesanan dibatalkan. Silakan buat pesanan baru bila masih dibutuhkan.';
    }
    if (data.isUnpaid) {
      return data.method == 'Bayar online'
          ? 'Selesaikan pembayaran online. Status diperbarui otomatis setelah pembayaran diterima.'
          : 'Selesaikan pembayaran lalu unggah foto bukti bayar di bawah.';
    }
    if (data.isWaiting) {
      return 'Bukti pembayaran sudah terunggah dan menunggu verifikasi admin.';
    }
    if (data.isCompleted) {
      return 'Pesanan sudah selesai. Terima kasih sudah berbelanja di RasaLoka.';
    }
    final p = data.pengiriman;
    if (p != null) return '${p.label}. ${p.detail}';
    if (data.status == 'Siap diambil') {
      return 'Pesanan siap diambil di warung. Tunjukkan nota ini saat pengambilan.';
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
            child: Align(
              alignment: Alignment.topCenter,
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
                      if (_perluUnggahUlang) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(AppRadius.input),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 20,
                                color: AppColors.accentText,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  data.method == 'QRIS'
                                      ? 'Selesaikan pembayaran QRIS, lalu unggah foto bukti pembayaran.'
                                      : 'Transfer ke BCA $_rekening a.n. RasaLoka, lalu unggah foto bukti pembayaran.',
                                  style: AppText.body.copyWith(
                                    fontSize: 13,
                                    color: AppColors.bodySoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        AppButton(
                          label: _mengunggah
                              ? 'Mengunggah bukti...'
                              : (data.proof.isEmpty
                                  ? 'Unggah Bukti Bayar'
                                  : 'Unggah Ulang Bukti Bayar'),
                          icon: Icons.upload_file_outlined,
                          variant: AppButtonVariant.outline,
                          loading: _mengunggah,
                          onPressed: _mengunggah ? null : _unggahUlangBukti,
                        ),
                      ],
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
    final statusColor = data.isCompleted
        ? AppColors.success
        : (data.isCancelled ? AppColors.danger : AppColors.accent);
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
        if (data.pengiriman != null) ...[
          const SizedBox(height: 10),
          ProgresPengiriman(progres: data.pengiriman!),
        ],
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
