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
  bool _alamatMuat = false;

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
      builder: (ctx) => _AlamatSheet(terpilih: _alamatPilih),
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

  List<OpsiPaket> get _daftarPaket =>
      _destApi != null ? _opsiApi : _opsiLokal;

  /// Paket dikelompokkan per kurir (JNE apa saja, J&T apa saja, dst);
  /// "Ambil di warung" selalu paling atas.
  Map<String, List<OpsiPaket>> get _grupPaket {
    final map = <String, List<OpsiPaket>>{};
    final pickup = _daftarPaket.where((o) => o.isPickup).toList();
    if (pickup.isNotEmpty) map['Ambil sendiri di warung'] = pickup;
    for (final o in _daftarPaket.where((o) => !o.isPickup)) {
      map.putIfAbsent(o.kurir ?? 'Paket warung (perkiraan)', () => []).add(o);
    }
    return map;
  }

  OpsiPaket get _paket {
    final list = _daftarPaket;
    for (final o in list) {
      if (o.id == _paketId) return o;
    }
    return list.first;
  }

  String get _destLabel => _destApi?.label ?? _destLokal.label;
  int get _ongkir => _paket.ongkir;
  int get _total => widget.cart.subtotal + _ongkir;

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
      builder: (ctx) => _TujuanSheet(initialLabel: _destLabel),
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
    final ambil = _paket.isPickup;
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
      fadeRoute<void>(
        builder: (_) => PaymentScreen(
          cart: widget.cart,
          customerName: widget.customerName,
          ongkir: _ongkir,
          paketLabel: _paket.label,
          paketEta: _paket.eta,
          tujuanLabel: _destLabel,
          address: alamat,
          destinationId: _destApi?.idApi,
          paketLokalId: _destApi == null ? _paket.id : null,
          kurir: _paket.kurir,
          layanan: _paket.layanan,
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
                      if (apiBaseUrl.isNotEmpty) ...[
                        _AlamatCard(
                          alamat: _alamatPilih,
                          muat: _alamatMuat,
                          onTap: _pilihAlamat,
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
                          ],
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
                        _DestinationBox(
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
                        children: [
                          Expanded(
                            child: Text(
                              'Jenis paket',
                              style: AppText.label.copyWith(color: AppColors.mute),
                            ),
                          ),
                          if (apiBaseUrl.isNotEmpty && _destApi != null)
                            AppIconButton(
                              icon: Icons.refresh,
                              semanticLabel: 'Cek ulang ongkir',
                              onPressed: _muatTarif ? null : _muatOngkirApi,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_muatTarif)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else
                        for (final g in _grupPaket.entries) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                            child: Text(
                              g.key,
                              style: AppText.label.copyWith(color: AppColors.mute),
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

/// Kartu alamat di atas layar pengiriman (gaya marketplace):
/// nama + telepon + alamat tersimpan, tap untuk membuka "Pilih Alamat".
class _AlamatCard extends StatelessWidget {
  const _AlamatCard({required this.alamat, required this.muat, required this.onTap});

  final Alamat? alamat;
  final bool muat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = alamat;
    final label = muat
        ? 'Memuat alamat'
        : (a == null ? 'Tambah alamat pengiriman' : '${a.nama}, ${a.telepon}');
    return Semantics(
      button: true,
      label: 'Pilih alamat, saat ini $label',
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
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 22,
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: muat
                        ? Text(label, style: AppText.caption)
                        : a == null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Tambah alamat pengiriman',
                                    style: AppText.bodyStrong.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Pilih provinsi, kota, kecamatan untuk tarif resmi',
                                    style: AppText.caption,
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${a.nama}  (${a.telepon})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.bodyStrong.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    a.alamat,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.caption,
                                  ),
                                  Text(
                                    a.destinationLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.caption.copyWith(
                                      color: AppColors.mute,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.keyboard_arrow_right,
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

/// Sheet "Pilih Alamat": daftar alamat tersimpan (pilih/ubah) + tambah baru.
class _AlamatSheet extends StatefulWidget {
  const _AlamatSheet({required this.terpilih});

  final Alamat? terpilih;

  @override
  State<_AlamatSheet> createState() => _AlamatSheetState();
}

class _AlamatSheetState extends State<_AlamatSheet> {
  final AddressRepository _repo = AddressRepository();
  List<Alamat>? _daftar;
  String? _error;
  int _terpilihId = -1;

  @override
  void initState() {
    super.initState();
    _terpilihId = widget.terpilih?.id ?? -1;
    _muatDaftar();
  }

  Future<void> _muatDaftar() async {
    try {
      final daftar = await _repo.daftar();
      if (!mounted) return;
      setState(() {
        _daftar = daftar;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  /// Buka form; alamat baru langsung dipakai (pop dengan hasilnya).
  Future<void> _bukaForm([Alamat? awal]) async {
    final hasil = await showModalBottomSheet<Alamat>(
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
      builder: (ctx) => _FormAlamatSheet(awal: awal),
    );
    if (hasil == null || !mounted) return;
    if (awal == null) {
      Navigator.of(context).pop(hasil);
      return;
    }
    _muatDaftar();
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.72;
    final daftar = _daftar;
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
                  const Expanded(
                    child: Text(
                      'Pilih Alamat',
                      style: AppText.h3,
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    bordered: false,
                    background: Colors.transparent,
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Text(
                        _error!,
                        style: AppText.caption.copyWith(color: AppColors.mute),
                      ),
                    )
                  else if (daftar == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (daftar.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Text(
                        'Belum ada alamat tersimpan.',
                        style: AppText.caption.copyWith(color: AppColors.mute),
                      ),
                    )
                  else
                    for (final a in daftar)
                      _AlamatTile(
                        alamat: a,
                        selected: a.id == _terpilihId,
                        onPilih: () => Navigator.of(context).pop(a),
                        onUbah: () => _bukaForm(a),
                      ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: AppButton(
                label: 'Tambah Alamat Baru',
                icon: Icons.add,
                onPressed: () => _bukaForm(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris alamat pada sheet: radio pilih + tombol ubah + badge Utama.
class _AlamatTile extends StatelessWidget {
  const _AlamatTile({
    required this.alamat,
    required this.selected,
    required this.onPilih,
    required this.onUbah,
  });

  final Alamat alamat;
  final bool selected;
  final VoidCallback onPilih;
  final VoidCallback onUbah;

  @override
  Widget build(BuildContext context) {
    final a = alamat;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Alamat ${a.nama}, ${a.alamat}, ${a.destinationLabel}',
      excludeSemantics: true,
      onTap: onPilih,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPilih,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20,
                      color: selected ? AppColors.accent : AppColors.inputBorder,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${a.nama}  (${a.telepon})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.bodyStrong.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (a.utama) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.accent),
                                ),
                                child: Text(
                                  'Utama',
                                  style: AppText.caption.copyWith(
                                    fontSize: 11,
                                    color: AppColors.accent,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.alamat,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
                        ),
                        Text(
                          a.destinationLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: AppColors.mute,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'Ubah alamat ${a.nama}',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onUbah,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Ubah',
                            style: AppText.captionStrong.copyWith(
                              fontSize: 13,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                      ),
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

/// Form tambah/ubah alamat: nama lengkap, nomor telepon, alamat, wilayah.
class _FormAlamatSheet extends StatefulWidget {
  const _FormAlamatSheet({this.awal});

  final Alamat? awal;

  @override
  State<_FormAlamatSheet> createState() => _FormAlamatSheetState();
}

class _FormAlamatSheetState extends State<_FormAlamatSheet> {
  final AddressRepository _repo = AddressRepository();
  late final TextEditingController _nama =
      TextEditingController(text: widget.awal?.nama ?? '');
  late final TextEditingController _telepon =
      TextEditingController(text: widget.awal?.telepon ?? '');
  late final TextEditingController _alamat =
      TextEditingController(text: widget.awal?.alamat ?? '');
  Destinasi? _wilayah;
  bool _simpan = false;

  @override
  void initState() {
    super.initState();
    final a = widget.awal;
    if (a != null) {
      _wilayah = Destinasi(idApi: a.destinationId, label: a.destinationLabel);
    }
  }

  @override
  void dispose() {
    _nama.dispose();
    _telepon.dispose();
    _alamat.dispose();
    super.dispose();
  }

  Future<void> _pilihWilayah() async {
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
      builder: (ctx) => _TujuanSheet(initialLabel: _wilayah?.label ?? ''),
    );
    if (picked == null || !picked.dariApi || !mounted) return;
    setState(() => _wilayah = picked);
  }

  Future<void> _simpanAlamat() async {
    final nama = _nama.text.trim();
    final telepon = _telepon.text.trim();
    final alamatText = _alamat.text.trim();
    final wilayah = _wilayah;
    if (nama.isEmpty) {
      showPillToast(context, 'Isi nama lengkap dulu.');
      return;
    }
    if (telepon.replaceAll(RegExp(r'[^0-9]'), '').length < 8) {
      showPillToast(context, 'Nomor telepon tidak valid.');
      return;
    }
    if (alamatText.isEmpty) {
      showPillToast(context, 'Isi alamat lengkap dulu.');
      return;
    }
    if (wilayah?.idApi == null) {
      showPillToast(context, 'Pilih provinsi, kota, dan kecamatan dulu.');
      return;
    }
    setState(() => _simpan = true);
    final hasil = Alamat(
      id: widget.awal?.id ?? 0,
      nama: nama,
      telepon: telepon,
      alamat: alamatText,
      destinationId: wilayah!.idApi!,
      destinationLabel: wilayah.label,
      utama: widget.awal?.utama ?? false,
    );
    try {
      if (widget.awal == null) {
        await _repo.tambah(hasil);
      } else {
        await _repo.ubah(hasil);
      }
      if (!mounted) return;
      Navigator.of(context).pop(hasil);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _simpan = false);
      showPillToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.awal == null ? 'Tambah Alamat Baru' : 'Ubah Alamat',
                      style: AppText.h3,
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    bordered: false,
                    background: Colors.transparent,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppField(
                label: 'Nama lengkap',
                hint: 'Nama penerima',
                controller: _nama,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: 8),
              AppField(
                label: 'Nomor telepon',
                hint: '08xx',
                controller: _telepon,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
              ),
              const SizedBox(height: 8),
              AppField(
                label: 'Alamat lengkap',
                hint: 'Jalan, nomor rumah, RT/RW',
                controller: _alamat,
                maxLines: 2,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.fullStreetAddress],
              ),
              const SizedBox(height: 8),
              _DestinationBox(
                label: _wilayah?.label ?? 'Pilih provinsi, kota, kecamatan',
                onTap: _pilihWilayah,
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Simpan Alamat',
                onPressed: _simpan ? null : _simpanAlamat,
                loading: _simpan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $subtitle',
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
                          label,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(subtitle, style: AppText.caption),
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

/// Sheet pilih tujuan bertingkat: Provinsi -> Kota/Kab -> Kecamatan
/// (ID kecamatan dipakai untuk tarif resmi RajaOngkir). Tujuan lokal
/// (perkiraan) tetap tersedia sebagai cadangan saat offline.
class _TujuanSheet extends StatefulWidget {
  const _TujuanSheet({required this.initialLabel});

  final String initialLabel;

  @override
  State<_TujuanSheet> createState() => _TujuanSheetState();
}

class _TujuanSheetState extends State<_TujuanSheet> {
  final ShippingRepository _shipping = ShippingRepository();
  Destinasi? _prov;
  Destinasi? _kota;
  List<Destinasi> _wilayah = const [];
  bool _memuat = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (apiBaseUrl.isEmpty) {
      _error = 'Butuh koneksi backend untuk pilih tujuan resmi.';
    } else {
      _muat(_shipping.ambilProvinsi);
    }
  }

  Future<void> _muat(Future<List<Destinasi>> Function() ambil) async {
    setState(() {
      _memuat = true;
      _error = null;
    });
    try {
      final hasil = await ambil();
      if (!mounted) return;
      setState(() {
        _wilayah = hasil;
        _memuat = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _error = e.message;
      });
    }
  }

  void _pilihWilayah(Destinasi d) {
    final tahap = _prov == null ? 0 : (_kota == null ? 1 : 2);
    if (tahap == 0) {
      _prov = d;
      _muat(() => _shipping.ambilKota(d.idApi!));
    } else if (tahap == 1) {
      _kota = d;
      _muat(() => _shipping.ambilKecamatan(d.idApi!));
    } else {
      Navigator.of(context).pop(Destinasi(
        idApi: d.idApi,
        label: '${d.label}, ${_kota!.label}, ${_prov!.label}',
      ));
    }
  }

  void _kembaliKe(int tahap) {
    setState(() {
      _prov = tahap == 0 ? null : _prov;
      _kota = tahap <= 1 ? null : _kota;
      _wilayah = const [];
      _error = null;
    });
    _muat(tahap == 0 ? _shipping.ambilProvinsi : () => _shipping.ambilKota(_prov!.idApi!));
  }

  List<Destinasi> get _lokal => [
        for (final d in kShippingDestinations)
          Destinasi(
            label: d.label,
            jarakKm: d.jarakKm,
            faktorJarak: d.faktorJarak,
          ),
      ];

  String get _judulDaftar =>
      _prov == null ? 'Pilih provinsi' : (_kota == null ? 'Pilih kota/kabupaten' : 'Pilih kecamatan');

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.72;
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
                    onPressed: () => Navigator.of(context).pop(),
                    bordered: false,
                    background: Colors.transparent,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _TahapChip(
                    label: 'Provinsi',
                    aktif: _prov == null,
                    onTap: _prov == null ? null : () => _kembaliKe(0),
                  ),
                  const _TahapPemisah(),
                  _TahapChip(
                    label: 'Kota/Kab',
                    aktif: _prov != null && _kota == null,
                    onTap: _prov != null && _kota != null ? () => _kembaliKe(1) : null,
                  ),
                  const _TahapPemisah(),
                  _TahapChip(label: 'Kecamatan', aktif: _kota != null, onTap: null),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                children: [
                  if (_memuat)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Text(
                          '$_error Tarif lokal tetap bisa dipilih.',
                          style: AppText.caption.copyWith(color: AppColors.mute),
                        ),
                      )
                    else if (_wilayah.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Text(
                          'Data tidak ditemukan.',
                          style: AppText.caption.copyWith(color: AppColors.mute),
                        ),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                        child: Text(_judulDaftar, style: AppText.label),
                      ),
                      for (final d in _wilayah)
                        _DestinationTile(
                          label: d.label,
                          subtitle: _subJudulWilayah(),
                          selected: false,
                          onTap: () => _pilihWilayah(d),
                        ),
                    ],
                  ],
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
                    child: Text(
                      'Tujuan lokal (perkiraan)',
                      style: AppText.label,
                    ),
                  ),
                  for (final d in _lokal)
                    _DestinationTile(
                      label: d.label,
                      subtitle: _subtileText(d),
                      selected: !d.dariApi && d.label == widget.initialLabel,
                      onTap: () => Navigator.of(context).pop(d),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _subJudulWilayah() {
    if (_kota != null) return 'Kecamatan di ${_kota!.label}';
    if (_prov != null) return 'Kabupaten/Kota di ${_prov!.label}';
    return 'Provinsi · tarif resmi RajaOngkir';
  }

  String _subtileText(Destinasi d) {
    final tambahan = (d.faktorJarak ?? 0) == 0
        ? 'tanpa tambahan'
        : '+${rupiah(d.faktorJarak!)}';
    return '± ${d.jarakLabel} dari warung · $tambahan (perkiraan)';
  }
}

/// Satu langkah pada breadcrumb pilihan wilayah.
class _TahapChip extends StatelessWidget {
  const _TahapChip({required this.label, required this.aktif, required this.onTap});

  final String label;
  final bool aktif;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final warna = aktif
        ? AppColors.accent
        : (onTap != null ? AppColors.mute : AppColors.inputBorder);
    return Semantics(
      button: onTap != null,
      label: 'Tahap $label',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Text(
              label,
              style: AppText.captionStrong.copyWith(
                fontSize: 13,
                fontWeight: aktif ? FontWeight.w800 : FontWeight.w600,
                color: warna,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TahapPemisah extends StatelessWidget {
  const _TahapPemisah();

  @override
  Widget build(BuildContext context) {
    return const Text(
      '›',
      style: AppText.caption,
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
