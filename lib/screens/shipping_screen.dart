import 'package:flutter/material.dart';

import '../config.dart';
import '../data/shipping.dart';
import '../models/cart.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/launcher.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/shell_widgets.dart';
import 'payment_screen.dart';

/// 06. Checkout langkah 1: ringkasan pesanan, tujuan, paket pengiriman.
class ShippingScreen extends StatefulWidget {
  const ShippingScreen({
    super.key,
    required this.cart,
    required this.customerName,
  });

  final Cart cart;
  final String customerName;

  @override
  State<ShippingScreen> createState() => _ShippingScreenState();
}

class _ShippingScreenState extends State<ShippingScreen> {
  final TextEditingController _address = TextEditingController();
  ShippingDestination _destination = kShippingDestinations[1];
  ShippingPackage _paket = kShippingPackages.first;

  int get _ongkir => _paket.costTo(_destination);
  int get _total => widget.cart.subtotal + _ongkir;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _pilihTujuan() async {
    final picked = await showModalBottomSheet<ShippingDestination>(
      context: context,
      backgroundColor: AppColors.paper,
      barrierColor: AppColors.scrim,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetAnimationStyle,
      constraints: const BoxConstraints(maxWidth: 448),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.72;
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
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pilih tujuan pengiriman',
                          style: AppText.h3,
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
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    itemCount: kShippingDestinations.length,
                    itemBuilder: (context, i) {
                      final d = kShippingDestinations[i];
                      final selected = d.label == _destination.label;
                      return _DestinationTile(
                        destination: d,
                        selected: selected,
                        onTap: () => Navigator.of(ctx).pop(d),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _destination = picked);
    }
  }

  void _pilihDiPeta() {
    openExternal(
      context,
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': '${_destination.label}, Jawa Tengah',
      }),
    );
  }

  void _lanjut() {
    if (widget.cart.isEmpty) {
      showPillToast(context, 'Keranjang masih kosong.');
      return;
    }
    final alamat = _address.text.trim();
    if (!_paket.isPickup && alamat.isEmpty) {
      showPillToast(context, 'Isi alamat pengiriman dulu.');
      return;
    }
    Navigator.of(context).push<void>(
      fadeRoute<void>(
        builder: (_) => PaymentScreen(
          cart: widget.cart,
          customerName: widget.customerName,
          paket: _paket,
          tujuan: _destination,
          address: alamat.isEmpty ? 'Ambil di warung, $kStoreAddress' : alamat,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Column(
        children: [
          const CheckoutAppBar(title: 'Pengiriman', step: 1),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Pesanan',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 8),
                      _OrderCard(cart: widget.cart),
                      const SizedBox(height: 16),
                      Text(
                        'Tujuan pengiriman',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 8),
                      AppField(
                        label: 'Alamat lengkap',
                        hint: 'Jalan, nomor rumah, RT/RW',
                        controller: _address,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.fullStreetAddress],
                        showLabel: false,
                      ),
                      const SizedBox(height: 8),
                      _DestinationBox(
                        label: _destination.label,
                        onTap: _pilihTujuan,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            '± ${_destination.jarakLabel} dari warung',
                            style: AppText.caption,
                          ),
                          Semantics(
                            button: true,
                            label: 'Pilih di peta',
                            excludeSemantics: true,
                            onTap: _pilihDiPeta,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: _pilihDiPeta,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 44),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 8,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          size: 16,
                                          color: AppColors.accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Pilih di peta',
                                          style: AppText.captionStrong.copyWith(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.accent,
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
                      const SizedBox(height: 12),
                      Text(
                        'Jenis paket',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < kShippingPackages.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _PackageOption(
                          paket: kShippingPackages[i],
                          selected: kShippingPackages[i].id == _paket.id,
                          ongkir:
                              kShippingPackages[i].costTo(_destination),
                          onTap: () => setState(() {
                            _paket = kShippingPackages[i];
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          _BottomBar(
            caption:
                'Total · ongkir ${_ongkir == 0 ? 'Gratis' : rupiah(_ongkir)}',
            total: _total,
            label: 'Ke pembayaran',
            onTap: _lanjut,
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.cart});

  final Cart cart;

  @override
  Widget build(BuildContext context) {
    final lines = cart.lines;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (var i = 0; i < lines.length; i++)
            Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: i == lines.length - 1
                  ? null
                  : const BoxDecoration(
                      border: Border(bottom: BorderSide(color: AppColors.line)),
                    ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: ProductImage(
                        url: lines[i].product.imageUrl,
                        cacheWidth: 120,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          lines[i].product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${lines[i].qty} × ${rupiah(lines[i].product.price)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rupiah(lines[i].total),
                    style: AppText.bodyStrong.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppText.tabular,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DestinationBox extends StatelessWidget {
  const _DestinationBox({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Pilih tujuan, saat ini $label',
      excludeSemantics: true,
      onTap: onTap,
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
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: AppColors.mute,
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

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final ShippingDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tambahan = destination.faktorJarak == 0
        ? 'tanpa tambahan'
        : '+${rupiah(destination.faktorJarak)}';
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${destination.label}, ± ${destination.jarakLabel} dari warung, $tambahan',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          destination.label,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '± ${destination.jarakLabel} dari warung · $tambahan',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 20,
                    color: selected ? AppColors.accent : AppColors.inputBorder,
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

class _PackageOption extends StatelessWidget {
  const _PackageOption({
    required this.paket,
    required this.selected,
    required this.ongkir,
    required this.onTap,
  });

  final ShippingPackage paket;
  final bool selected;
  final int ongkir;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${paket.label}, ${paket.eta}, ongkir '
          '${paket.isPickup || ongkir == 0 ? 'gratis' : rupiah(ongkir)}',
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
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(
                        color: selected
                            ? AppColors.accent
                            : AppColors.inputBorder,
                        width: selected ? 6 : 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          paket.label,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(paket.eta, style: AppText.caption),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (paket.isPickup || ongkir == 0)
                    Text(
                      'Gratis',
                      style: AppText.price.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  else
                    PriceText(
                      ongkir,
                      style: AppText.price.copyWith(fontSize: 14),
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

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.caption,
    required this.total,
    required this.label,
    required this.onTap,
  });

  final String caption;
  final int total;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
                        ),
                        const SizedBox(height: 2),
                        PriceText(total, style: AppText.priceLarge),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 168,
                    child: AppButton(label: label, onPressed: onTap),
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
