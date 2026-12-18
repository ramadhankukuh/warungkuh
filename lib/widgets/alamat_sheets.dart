import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/addresses_repository.dart';
import '../api/shipping_repository.dart';
import '../data/shipping.dart';
import '../env.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'common.dart';
import 'skeleton.dart';

/// Widget pilih & kelola alamat tersimpan plus pilihan wilayah bertingkat
/// (Provinsi -> Kota/Kab -> Kecamatan). Dipakai layar checkout & halaman akun.

class WilayahBox extends StatelessWidget {
  const WilayahBox({super.key, required this.label, required this.onTap});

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
class AlamatCard extends StatelessWidget {
  const AlamatCard({super.key, required this.alamat, required this.muat, required this.onTap});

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
class AlamatSheet extends StatefulWidget {
  const AlamatSheet({super.key, required this.terpilih});

  final Alamat? terpilih;

  @override
  State<AlamatSheet> createState() => AlamatSheetState();
}

class AlamatSheetState extends State<AlamatSheet> {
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
      builder: (ctx) => FormAlamatSheet(awal: awal),
    );
    if (hasil == null || !mounted) return;
    if (awal == null) {
      Navigator.of(context).pop(hasil);
      return;
    }
    _muatDaftar();
  }

  /// Jadikan alamat utama; daftar lalu dimuat ulang.
  Future<void> _jadikanUtama(Alamat a) async {
    try {
      await _repo.ubah(a, jadiUtama: true);
      if (!mounted) return;
      setState(() => _terpilihId = -1);
      _muatDaftar();
    } on ApiException catch (e) {
      if (!mounted) return;
      showPillToast(context, e.message);
    }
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
                      padding: EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Column(
                        children: [
                          SkeletonBox(height: 64),
                          SizedBox(height: 8),
                          SkeletonBox(height: 64),
                        ],
                      ),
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
                      AlamatTile(
                        alamat: a,
                        selected: a.id == _terpilihId,
                        onPilih: () => Navigator.of(context).pop(a),
                        onUbah: () => _bukaForm(a),
                        onJadikanUtama: a.utama ? null : () => _jadikanUtama(a),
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

/// Baris alamat pada sheet: radio pilih + tombol ubah + set utama + badge Utama.
class AlamatTile extends StatelessWidget {
  const AlamatTile({
    super.key,
    required this.alamat,
    required this.selected,
    required this.onPilih,
    required this.onUbah,
    this.onJadikanUtama,
  });

  final Alamat alamat;
  final bool selected;
  final VoidCallback onPilih;
  final VoidCallback onUbah;

  /// Null = sudah utama (tombol disembunyikan).
  final VoidCallback? onJadikanUtama;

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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: 'Ubah alamat ${a.nama}',
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: onUbah,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 40),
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
                      if (onJadikanUtama != null)
                        Semantics(
                          button: true,
                          label: 'Jadikan alamat ${a.nama} utama',
                          excludeSemantics: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: onJadikanUtama,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 40),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  'Jadikan Utama',
                                  style: AppText.captionStrong.copyWith(
                                    fontSize: 13,
                                    color: AppColors.mute,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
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
class FormAlamatSheet extends StatefulWidget {
  const FormAlamatSheet({super.key, this.awal});

  final Alamat? awal;

  @override
  State<FormAlamatSheet> createState() => FormAlamatSheetState();
}

class FormAlamatSheetState extends State<FormAlamatSheet> {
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
      builder: (ctx) => TujuanSheet(initialLabel: _wilayah?.label ?? ''),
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
              WilayahBox(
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


/// Sheet pilih tujuan bertingkat: Provinsi -> Kota/Kab -> Kecamatan
/// (ID kecamatan dipakai untuk tarif resmi RajaOngkir). Tujuan lokal
/// (perkiraan) tetap tersedia sebagai cadangan saat offline.
class TujuanSheet extends StatefulWidget {
  const TujuanSheet({super.key, required this.initialLabel});

  final String initialLabel;

  @override
  State<TujuanSheet> createState() => TujuanSheetState();
}

class TujuanSheetState extends State<TujuanSheet> {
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
                      padding: EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Column(
                        children: [
                          SkeletonBox(height: 52),
                          SizedBox(height: 8),
                          SkeletonBox(height: 52),
                          SizedBox(height: 8),
                          SkeletonBox(height: 52),
                        ],
                      ),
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
