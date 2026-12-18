import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../api/orders_repository.dart';
import '../models/cart.dart';
import '../models/receipt.dart';
import '../models/transaction_store.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/launcher.dart';
import '../widgets/common.dart';
import '../widgets/shell_widgets.dart';
import 'nota_screen.dart';

/// 07. Checkout langkah 2: total, metode pembayaran, unggah bukti.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.cart,
    required this.customerName,
    required this.ongkir,
    required this.paketLabel,
    required this.paketEta,
    required this.tujuanLabel,
    required this.address,
    this.destinationId,
    this.paketLokalId,
    this.kurir,
    this.layanan,
  });

  final Cart cart;
  final String customerName;

  /// Ongkir final (lokal/perkiraan atau hasil RajaOngkir via backend).
  final int ongkir;
  final String paketLabel;
  final String paketEta;
  final String tujuanLabel;
  final String address;

  /// Terisi saat tarif resmi RajaOngkir dipakai; [paketLokalId] untuk tarif lokal.
  final int? destinationId;
  final String? paketLokalId;
  final String? kurir;
  final String? layanan;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const String _rekening = '1234 5678 90';

  String _method = 'transfer';
  Uint8List? _proofBytes;
  String? _proofPath;
  String? _proofName;
  bool _mengirim = false;

  final OrderRepository _orders = OrderRepository();

  int get _ongkir => widget.ongkir;
  int get _total => widget.cart.subtotal + _ongkir;
  bool get _needsProof => _method != 'midtrans';

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _copyRekening() async {
    await Clipboard.setData(const ClipboardData(text: _rekening));
    if (!mounted) return;
    showPillToast(context, 'Nomor rekening disalin.');
  }

  Future<void> _pickProof(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        showPillToast(context, 'Ukuran foto melebihi 2 MB.');
        return;
      }
      setState(() {
        _proofBytes = bytes;
        _proofPath = file.path;
        _proofName = file.name;
      });
    } catch (_) {
      if (!mounted) return;
      showPillToast(
        context,
        source == ImageSource.camera
            ? 'Kamera tidak tersedia di perangkat ini.'
            : 'Tidak dapat membuka galeri.',
      );
    }
  }

  void _hapusBukti() {
    setState(() {
      _proofBytes = null;
      _proofPath = null;
      _proofName = null;
    });
  }

  Future<void> _konfirmasi() async {
    if (widget.cart.isEmpty) {
      showPillToast(context, 'Keranjang masih kosong.');
      return;
    }
    if (_needsProof && _proofBytes == null) {
      showPillToast(context, 'Unggah foto bukti pembayaran dulu.');
      return;
    }
    if (_mengirim) return;

    // Bayar online hanya lewat server (Midtrans sandbox).
    if (_method == 'midtrans' && !_orders.aktif) {
      showPillToast(context, 'Bayar online butuh koneksi ke server.');
      return;
    }

    // Jalur server: pesanan dibuat di backend (harga/ongkir dihitung ulang server).
    if (_orders.aktif) {
      setState(() => _mengirim = true);
      try {
        final hasil = await _orders.buatPesanan(
          cart: widget.cart,
          tujuanLabel: widget.tujuanLabel,
          alamat: widget.address,
          // QRIS manual tetap jalur transfer (bukti diunggah, diverifikasi admin).
          metode: _method == 'midtrans' ? 'midtrans' : 'transfer',
          kanal: _method == 'qris' ? 'qris' : null,
          destinationId: widget.destinationId,
          paketLokalId: widget.paketLokalId,
          kurir: widget.kurir,
          layanan: widget.layanan,
        );
        var receipt = hasil.pesanan;
        final idPesanan = receipt.orderId;
        String? peringatanBukti;
        if (_needsProof && _proofBytes != null && idPesanan != null) {
          try {
            await _orders.unggahBukti(
              idPesanan,
              _proofBytes!,
              _proofName ?? 'bukti.jpg',
            );
            // Ambil ulang agar status & bukti terbaru ikut tampil di nota.
            receipt = await _orders.detail(idPesanan);
          } on ApiException catch (e) {
            // Pesanan tetap dibuat; beri tahu pembeli dan bukti bisa diunggah
            // ulang dari halaman nota/riwayat.
            peringatanBukti = e.message;
          }
        }
        // Midtrans: buka halaman pembayaran Snap (sandbox) di browser.
        final snap = hasil.redirectUrl;
        if (snap != null && mounted) {
          await openExternal(
            context,
            Uri.parse(snap),
            failMessage: 'Gagal membuka halaman pembayaran, cek riwayat belanja.',
          );
          if (!mounted) return;
          showPillToast(context, 'Status bayar berubah setelah pembayaran selesai.');
        }
        widget.cart.checkout();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          fadeRoute<void>(
            builder: (_) => NotaScreen(data: receipt, fresh: true),
          ),
          (route) => route.isFirst,
        );
        if (peringatanBukti != null) {
          // Tampilkan di atas nota agar pembeli tahu bukti perlu diunggah ulang.
          showPillToast(
            context,
            'Pesanan dibuat, tetapi bukti gagal diunggah: $peringatanBukti',
          );
        }
      } on ApiException catch (e) {
        if (!mounted) return;
        showPillToast(context, e.message);
      } finally {
        if (mounted) setState(() => _mengirim = false);
      }
      return;
    }

    // Jalur lokal (mode offline/demo tanpa server).
    final methodLabel = switch (_method) {
      'transfer' => 'Transfer BCA',
      _ => 'QRIS',
    };
    final now = DateTime.now();
    final receipt = ReceiptData(
      invoice: TransactionStore.instance.nextInvoice(now),
      time: now,
      customer: widget.customerName,
      lines: [
        for (final l in widget.cart.lines)
          ReceiptLine(name: l.product.name, qty: l.qty, price: l.product.price),
      ],
      subtotal: widget.cart.subtotal,
      shippingCost: _ongkir,
      total: _total,
      shippingPackage: widget.paketLabel,
      shippingEta: widget.paketEta,
      destination: widget.tujuanLabel,
      address: widget.address,
      method: methodLabel,
      status: _needsProof ? 'Menunggu verifikasi' : 'Diproses',
      proof: _proofPath ?? '',
    );

    TransactionStore.instance.add(receipt);
    widget.cart.checkout();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      fadeRoute<void>(
        builder: (_) => NotaScreen(data: receipt, fresh: true),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = widget.cart.subtotal;
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Column(
        children: [
          const CheckoutAppBar(title: 'Checkout', step: 2),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink,
                          borderRadius:
                              BorderRadius.circular(AppRadius.card),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total transaksi',
                              style: AppText.caption.copyWith(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.8),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            PriceText(
                              _total,
                              style: AppText.priceHero.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Pesanan ${rupiah(subtotal)} + ongkir '
                              '${_ongkir == 0 ? 'Gratis' : rupiah(_ongkir)}',
                              style: AppText.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Metode pembayaran',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 8),
                      _MethodTransfer(
                        selected: _method == 'transfer',
                        rekening: _rekening,
                        onTap: () => setState(() => _method = 'transfer'),
                        onCopy: _copyRekening,
                      ),
                      const SizedBox(height: 8),
                      _MethodRow(
                        title: 'QRIS',
                        selected: _method == 'qris',
                        onTap: () => setState(() => _method = 'qris'),
                      ),
                      const SizedBox(height: 8),
                      _MethodRow(
                        title: 'Bayar online',
                        trailing: 'QRIS · VA · e-wallet',
                        selected: _method == 'midtrans',
                        onTap: () => setState(() => _method = 'midtrans'),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bukti pembayaran',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 8),
                      _buildProofSection(),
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
                    child: AppButton(
                      label: 'Konfirmasi pembayaran',
                      onPressed: _mengirim ? null : _konfirmasi,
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

  Widget _buildProofSection() {
    if (!_needsProof) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.segmentBg,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.payments_outlined,
              size: 20,
              color: AppColors.mute,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Bayar tunai ke kurir saat pesanan tiba. Tidak perlu unggah bukti.',
                style: AppText.body.copyWith(
                  fontSize: 13,
                  color: AppColors.bodySoft,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_proofBytes == null) {
      return _DashedBox(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.upload_outlined,
                size: 24,
                color: AppColors.accent,
              ),
              const SizedBox(height: 4),
              Text(
                'Unggah foto bukti transfer',
                textAlign: TextAlign.center,
                style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              const Text(
                'JPG atau PNG, maksimal 2 MB',
                textAlign: TextAlign.center,
                style: AppText.caption,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _SmallButton(
                    label: 'Dari galeri',
                    onTap: () => _pickProof(ImageSource.gallery),
                  ),
                  _SmallButton(
                    label: 'Ambil foto',
                    onTap: () => _pickProof(ImageSource.camera),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final kb = (_proofBytes!.lengthInBytes / 1024).round();
    final nama = _proofName ?? 'bukti.jpg';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.line),
          ),
          child: Stack(
            children: [
              Image.memory(
                _proofBytes!,
                width: double.infinity,
                height: 160,
                fit: BoxFit.cover,
                cacheWidth: 900,
              ),
              Positioned(
                top: 8,
                right: 8,
                child: AppIconButton(
                  icon: Icons.close,
                  semanticLabel: 'Hapus foto bukti',
                  onPressed: _hapusBukti,
                  size: 44,
                  iconSize: 18,
                  radius: 22,
                  background: AppColors.surface,
                  borderColor: AppColors.surface,
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xD9231A14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 16,
                        color: AppColors.accentSoft,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Bukti terunggah · $nama ($kb KB)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppText.family,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SmallButton(
              label: 'Ganti dari galeri',
              onTap: () => _pickProof(ImageSource.gallery),
            ),
            _SmallButton(
              label: 'Ambil foto ulang',
              onTap: () => _pickProof(ImageSource.camera),
            ),
          ],
        ),
      ],
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.inputBorder,
          width: selected ? 6 : 1.5,
        ),
      ),
    );
  }
}

class _MethodRow extends StatelessWidget {
  const _MethodRow({
    required this.title,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String? trailing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? AppColors.accentSoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: BorderSide(
            color: selected ? AppColors.accent : AppColors.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  _RadioDot(selected: selected),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text(
                          title,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (trailing != null)
                          Text(
                            trailing!,
                            style: AppText.caption.copyWith(fontSize: 12),
                          ),
                      ],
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

class _MethodTransfer extends StatelessWidget {
  const _MethodTransfer({
    required this.selected,
    required this.rekening,
    required this.onTap,
    required this.onCopy,
  });

  final bool selected;
  final String rekening;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: selected ? AppColors.accentSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.line,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              selected: selected,
              label: 'Transfer bank',
              excludeSemantics: true,
              onTap: onTap,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        _RadioDot(selected: selected),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Transfer bank',
                            style: AppText.bodyStrong.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (selected)
              Padding(
                padding: const EdgeInsets.fromLTRB(46, 0, 14, 14),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'BCA a.n. RasaLoka',
                              style: TextStyle(
                                fontFamily: AppText.family,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                                color: AppColors.mute,
                              ),
                            ),
                            Text(
                              rekening,
                              style: const TextStyle(
                                fontFamily: AppText.family,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                                height: 1.35,
                                color: AppColors.ink,
                                fontFeatures: AppText.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SmallButton(label: 'Salin', onTap: onCopy),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: AppText.captionStrong.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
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

class _DashedBox extends StatelessWidget {
  const _DashedBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DashedBorderPainter(
        color: AppColors.inputBorder,
        radius: AppRadius.card,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: child,
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 1.5;
    const dash = 6.0;
    const gap = 4.0;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end =
            distance + dash > metric.length ? metric.length : distance + dash;
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
