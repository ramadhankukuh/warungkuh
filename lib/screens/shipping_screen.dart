import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/addresses_repository.dart';
import '../api/shipping_repository.dart';
import '../config.dart';
import '../data/shipping.dart';
import '../env.dart';
import '../models/cart.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/launcher.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/shell_widgets.dart';
import 'payment_screen.dart';
import '../widgets/alamat_sheets.dart';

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
  final ShippingRepository _shipping = ShippingRepository();
  final AddressRepository _addresses = AddressRepository();

  // Mode lokal (tarif perkiraan) atau mode API (RajaOngkir via backend).
  ShippingDestination _destLokal = kShippingDestinations[1];
  Destinasi? _destApi;
  List<OpsiPaket> _opsiApi = const [];
  String _paketId = 'reguler';
  bool _muatTarif = false;

  // Alamat tersimpan (mode backend); null = belum ada/belum dipilih.
  Alamat? _alamatPilih;
  bool _alamatMuat = apiBaseUrl.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (apiBaseUrl.isNotEmpty) _muatAlamat();
  }

  /// Muat alamat tersimpan; alamat utama (urutan dari server) langsung dipakai.
  Future<void> _muatAlamat() async {
    try {
      final daftar = await _addresses.daftar();
      if (!mounted) return;
      setState(() {
        _alamatMuat = false;
        if (daftar.isNotEmpty && _alamatPilih == null) {
          final a = daftar.first;
          _alamatPilih = a;
          _destApi = Destinasi(idApi: a.destinationId, label: a.destinationLabel);
          _destLokal = kShippingDestinations[1];
          _paketId = '';
          _muatTarif = true;
        }
      });
      if (_muatTarif) _muatOngkirApi();
    } on ApiException {
      if (!mounted) return;
      setState(() => _alamatMuat = false);
    }
  }

  /// Sheet "Pilih Alamat": daftar alamat tersimpan + ubah + tambah baru.
  Future<void> _pilihAlamat() async {
    final picked = await showModalBottomSheet<Alamat>(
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
      builder: (ctx) => AlamatSheet(terpilih: _alamatPilih),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _alamatPilih = picked;
      _destApi = Destinasi(idApi: picked.destinationId, label: picked.destinationLabel);
      _destLokal = kShippingDestinations[1];
      _paketId = '';
      _muatTarif = true;
    });
    _muatOngkirApi();
  }

  bool get _online => apiBaseUrl.isNotEmpty;

  /// Mode server tapi alamat belum dipilih: opsi ekspedisi disembunyikan.
  bool get _alamatKosong => _online && _alamatPilih == null;

  List<OpsiPaket> get _opsiLokal => [
        for (final p in kShippingPackages)
          OpsiPaket(
            id: p.id,
            label: p.label,
            eta: p.eta,
            ongkir: p.costTo(_destLokal),
            isPickup: p.isPickup,
          ),
      ];

  List<OpsiPaket> get _daftarPaket {
    if (_alamatKosong) return const [];
    return _destApi != null ? _opsiApi : _opsiLokal;
  }

  /// Opsi kurir non-pickup dikelompokkan per kurir (JNE, J&T, dst).
  Map<String, List<OpsiPaket>> get _grupEkspedisi {
    final map = <String, List<OpsiPaket>>{};
    for (final o in _daftarPaket.where((o) => !o.isPickup)) {
      map.putIfAbsent(o.kurir ?? '', () => []).add(o);
    }
    return map;
  }

  List<OpsiPaket> get _opsiPickup =>
      _daftarPaket.where((o) => o.isPickup).toList();

  OpsiPaket? get _paketPilihan {
    final list = _daftarPaket;
    if (list.isEmpty) return null;
    for (final o in list) {
      if (o.id == _paketId) return o;
    }
    return list.first;
  }

  OpsiPaket get _paket =>
      _paketPilihan ??
      const OpsiPaket(id: '', label: '-', eta: '', ongkir: 0);

  String get _destLabel => _destApi?.label ??
      (_online ? _alamatPilih?.destinationLabel ?? 'Pilih alamat dulu' : _destLokal.label);
  int get _ongkir => _alamatKosong ? 0 : _paket.ongkir;
  int get _total => widget.cart.subtotal + _ongkir;

  /// Total berat pesanan (gram) = berat produk x qty; patokan tarif ongkir.
  int get _beratTotalGram => widget.cart.lines.fold<int>(
      0, (s, l) => s + l.product.beratGram * l.qty);

  String get _beratLabel {
    final g = _beratTotalGram;
    return g >= 1000
        ? '${(g / 1000).toStringAsFixed(1).replaceAll('.', ',')} kg'
        : '$g gr';
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _pilihTujuan() async {
    final picked = await showModalBottomSheet<Destinasi>(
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
      builder: (ctx) => TujuanSheet(initialLabel: _destLabel),
    );
    if (picked == null || !mounted) return;
    if (picked.dariApi) {
      setState(() {
        _destApi = picked;
        _destLokal = kShippingDestinations[1];
        _paketId = '';
        _muatTarif = true;
      });
      await _muatOngkirApi();
    } else {
      final asli = kShippingDestinations.firstWhere(
        (d) => d.label == picked.label,
        orElse: () => kShippingDestinations[1],
      );
      setState(() {
        _destApi = null;
        _destLokal = asli;
        _paketId =
            kShippingPackages.any((p) => p.id == _paketId) ? _paketId : 'reguler';
      });
    }
  }

  /// Tarif resmi dari RajaOngkir; gagal -> kembali ke tarif lokal.
  Future<void> _muatOngkirApi() async {
    final d = _destApi;
    final idApi = d?.idApi;
    if (idApi == null) return;
    try {
      final opsi = await _shipping.hitungOngkir(
        destinationId: idApi,
        cart: widget.cart,
      );
      if (!mounted) return;
      setState(() {
        _opsiApi = [
          ...opsi,
          const OpsiPaket(
            id: 'ambil',
            label: 'Ambil di warung',
            eta: 'Siap dalam 10 menit',
            ongkir: 0,
            isPickup: true,
          ),
        ];
        _muatTarif = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() {
        _muatTarif = false;
        _destApi = null;
        _destLokal = kShippingDestinations[1];
        _paketId = 'reguler';
      });
      showPillToast(context, 'Tarif server gagal, memakai tarif lokal (perkiraan)');
    }
  }

  void _pilihDiPeta() {
    openExternal(
      context,
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': '$_destLabel, Jawa Tengah',
      }),
    );
  }

  void _lanjut() {
    if (widget.cart.isEmpty) {
      showPillToast(context, 'Keranjang masih kosong.');
      return;
    }
    if (_online && _alamatMuat) {
      showPillToast(context, 'Alamat masih dimuat, tunggu sebentar.');
      return;
    }
    final pilihan = _paketPilihan;
    if (pilihan == null || _muatTarif) {
      showPillToast(context, 'Tarif pengiriman masih dimuat, tunggu sebentar.');
      return;
    }
    final ambil = pilihan.isPickup;
    String alamat;
    if (apiBaseUrl.isNotEmpty) {
      final a = _alamatPilih;
      if (!ambil && a == null) {
        showPillToast(context, 'Pilih alamat pengiriman dulu.');
        return;
      }
      alamat = ambil
          ? 'Ambil di warung, $kStoreAddress'
          : '${a!.nama}, ${a.telepon} · ${a.alamat}';
    } else {
      alamat = _address.text.trim();
      if (!ambil && alamat.isEmpty) {
        showPillToast(context, 'Isi alamat pengiriman dulu.');
        return;
      }
      if (ambil) alamat = 'Ambil di warung, $kStoreAddress';
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PaymentScreen(
          cart: widget.cart,
          customerName: widget.customerName,
          ongkir: _ongkir,
          paketLabel: pilihan.label,
          paketEta: pilihan.eta,
          tujuanLabel: _destLabel,
          address: alamat,
          destinationId: _destApi?.idApi,
          paketLokalId: _destApi == null ? pilihan.id : null,
          kurir: pilihan.kurir,
          layanan: pilihan.layanan,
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
          const CheckoutAppBar(title: 'Checkout', step: 1),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (apiBaseUrl.isNotEmpty) ...[
                        AlamatCard(
                          alamat: _alamatPilih,
                          muat: _alamatMuat,
                          onTap: _pilihAlamat,
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        'Pesanan',
                        style: AppText.label.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 8),
                      _OrderCard(cart: widget.cart),
                      const SizedBox(height: 16),
                      if (apiBaseUrl.isNotEmpty)
                        const SizedBox.shrink()
                      else ...[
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
                        WilayahBox(
                          label: _destLabel,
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
                              _destApi != null
                                  ? 'Tarif resmi RajaOngkir'
                                  : '± ${_destLokal.jarakLabel} dari warung',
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
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Pengiriman', style: AppText.label),
                          Flexible(
                            child: Semantics(
                              label:
                                  'Berat total $_beratLabel, mempengaruhi ongkir',
                              child: Text(
                                'Berat Total: $_beratLabel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption
                                    .copyWith(color: AppColors.mute),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_muatTarif || (_online && _alamatMuat))
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_alamatKosong)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.segmentBg,
                            borderRadius: BorderRadius.circular(AppRadius.input),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 20,
                                color: AppColors.mute,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Isi alamat pengiriman dulu untuk melihat pilihan ekspedisi.',
                                  style: AppText.body.copyWith(
                                    fontSize: 13,
                                    color: AppColors.bodySoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        if (_opsiPickup.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                            child: Text(
                              'Ambil sendiri di warung',
                              style: AppText.label
                                  .copyWith(color: AppColors.mute),
                            ),
                          ),
                          for (final o in _opsiPickup) ...[
                            _PackageOption(
                              label: o.label,
                              eta: o.eta,
                              ongkir: o.ongkir,
                              isPickup: o.isPickup,
                              selected: o.id == _paket.id,
                              onTap: () => setState(() => _paketId = o.id),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                        if (_grupEkspedisi.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                            child: Text(
                              'Pilihan ekspedisi',
                              style: AppText.label
                                  .copyWith(color: AppColors.mute),
                            ),
                          ),
                          for (final g in _grupEkspedisi.entries) ...[
                            if (g.key.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                                child: Text(
                                  g.key,
                                  style: AppText.captionStrong.copyWith(
                                    fontSize: 12,
                                    color: AppColors.mute,
                                  ),
                                ),
                              ),
                            for (final o in g.value) ...[
                              _PackageOption(
                                label: o.label,
                                eta: o.eta,
                                ongkir: o.ongkir,
                                isPickup: o.isPickup,
                                selected: o.id == _paket.id,
                                onTap: () => setState(() => _paketId = o.id),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          _BottomBar(
            caption: _alamatKosong
                ? 'Total · ongkir dihitung setelah pilih alamat'
                : 'Total · ongkir ${_ongkir == 0 ? 'Gratis' : rupiah(_ongkir)}',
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
                  Flexible(
                    child: Text(
                      rupiah(lines[i].total),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppText.tabular,
                      ),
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


class _PackageOption extends StatelessWidget {
  const _PackageOption({
    required this.label,
    required this.eta,
    required this.ongkir,
    required this.isPickup,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String eta;
  final int ongkir;
  final bool isPickup;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $eta, ongkir '
          '${isPickup || ongkir == 0 ? 'gratis' : rupiah(ongkir)}',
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
                          label,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(eta, style: AppText.caption),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isPickup || ongkir == 0)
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
