import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/admin_repository.dart';
import '../api/api_client.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/progres_pengiriman.dart';
import '../widgets/skeleton.dart';
import 'admin_widgets.dart';

/// Admin: proses pesanan konsumen — cek bukti transfer/QRIS lalu konfirmasi
/// atau tolak, kemas paket, serahkan ke kurir (status pengiriman berjalan
/// otomatis), selesaikan pesanan ambil di warung, atau batalkan.
class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key, this.initialFilter = 'semua'});

  final String initialFilter;

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  final AdminRepository _repo = AdminRepository();

  // Nilai filter = kode status DB ('semua' = tanpa filter, 'menunggu' = antrean).
  late String _filter = widget.initialFilter;

  // Jenis pengiriman: 'semua' | 'ekspedisi' | 'ambil' (ambil di warung).
  String _jenis = 'semua';
  List<AdminPesanan>? _daftar;
  String? _error;
  int _muatId = 0;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final id = ++_muatId;
    try {
      final data = await _repo.pesanan(
        status: _filter == 'semua' ? null : _filter,
        jenis: _jenis == 'semua' ? null : _jenis,
      );
      if (!mounted || id != _muatId) return;
      setState(() {
        _daftar = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || id != _muatId) return;
      setState(() {
        _daftar = const [];
        _error = e.message;
      });
    }
  }

  void _gantiFilter({String? status, String? jenis}) {
    setState(() {
      if (status != null) _filter = status;
      if (jenis != null) _jenis = jenis;
      _daftar = null;
      _error = null;
    });
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    final daftar = _daftar;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AdminHeader(title: 'Pesanan'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    for (final (i, chip) in const [
                      ('semua', 'Semua'),
                      ('menunggu', 'Menunggu'),
                      ('diproses', 'Diproses'),
                      ('selesai', 'Selesai'),
                      ('dibatalkan', 'Dibatalkan'),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      AppChip(
                        label: chip.$2,
                        selected: _filter == chip.$1,
                        onTap: () => _gantiFilter(status: chip.$1),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 0, 0),
                child: Row(
                  children: [
                    Text(
                      'Pengiriman',
                      style: AppText.caption.copyWith(color: AppColors.mute),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(right: 16),
                        child: Row(
                          children: [
                            for (final (i, chip) in const [
                              ('semua', 'Semua jenis'),
                              ('ekspedisi', 'Ekspedisi'),
                              ('ambil', 'Ambil di warung'),
                            ].indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              AppChip(
                                label: chip.$2,
                                selected: _jenis == chip.$1,
                                onTap: () => _gantiFilter(jenis: chip.$1),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: daftar == null
                    ? const SkeletonList()
                    : _error != null
                        ? AdminEmptyState(
                            icon: Icons.wifi_off_outlined,
                            message: 'Gagal memuat pesanan. ${_error!}',
                          )
                        : daftar.isEmpty
                            ? AdminEmptyState(
                                icon: Icons.receipt_long_outlined,
                                message: _jenis == 'semua'
                                    ? 'Belum ada pesanan di status ini.'
                                    : 'Belum ada pesanan ${_jenis == 'ambil' ? 'ambil di warung' : 'ekspedisi'} di status ini.',
                              )
                            : RefreshIndicator(
                                onRefresh: _muat,
                                child: ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                  itemCount: daftar.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, i) => _PesananCard(
                                    pesanan: daftar[i],
                                    onTap: () => _bukaProses(daftar[i]),
                                  ),
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _bukaProses(AdminPesanan p) async {
    final ubah = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.paper,
      barrierColor: AppColors.scrim,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetAnimationStyle,
      constraints: const BoxConstraints(maxWidth: 448),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (ctx) => _ProsesSheet(pesanan: p),
    );
    if (ubah == true) _muat();
  }
}

(Color, Color) _warnaStatus(AdminPesanan p) {
  if (p.selesai) return (AppColors.success, AppColors.successSoft);
  if (p.dibatalkan) return (AppColors.danger, AppColors.dangerSoft);
  return (AppColors.accentText, AppColors.accentSoft);
}

class _PesananCard extends StatelessWidget {
  const _PesananCard({required this.pesanan, required this.onTap});

  final AdminPesanan pesanan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = pesanan;
    final (foreground, background) = _warnaStatus(p);
    final progres = p.pengiriman;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  p.invoice,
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
                label: p.statusLabel,
                foreground: foreground,
                background: background,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${p.konsumen} · ${formatTanggal(p.tanggal)}',
            style: AppText.caption,
          ),
          const SizedBox(height: 6),
          Text(
            '${p.metodeLabel} · ${p.kurirLabel}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(color: AppColors.mute),
          ),
          if (progres != null) ...[
            const SizedBox(height: 4),
            Text(
              progres.detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(
                fontSize: 12,
                color: AppColors.accentText,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PriceText(
                  p.total,
                  style: AppText.price.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                p.noResi.isNotEmpty
                    ? 'Resi ${p.noResi}'
                    : (p.menunggu && p.buktiAda
                        ? 'Bukti siap dicek'
                        : 'Tap untuk proses'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.captionStrong.copyWith(
                  fontSize: 12,
                  color: (p.menunggu && p.buktiAda) || p.noResi.isEmpty
                      ? AppColors.accent
                      : AppColors.mute,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sheet proses: lihat bukti bayar + aksi sesuai status pesanan.
class _ProsesSheet extends StatefulWidget {
  const _ProsesSheet({required this.pesanan});

  final AdminPesanan pesanan;

  @override
  State<_ProsesSheet> createState() => _ProsesSheetState();
}

class _ProsesSheetState extends State<_ProsesSheet> {
  final AdminRepository _repo = AdminRepository();
  late final TextEditingController _resi =
      TextEditingController(text: widget.pesanan.noResi);

  Uint8List? _bukti;
  bool _memuatBukti = false;
  String? _galatBukti;

  /// Kode aksi yang sedang diproses (null = siap).
  String? _proses;

  @override
  void initState() {
    super.initState();
    if (widget.pesanan.buktiAda) _muatBukti();
  }

  @override
  void dispose() {
    _resi.dispose();
    super.dispose();
  }

  Future<void> _muatBukti() async {
    if (_memuatBukti) return;
    setState(() {
      _memuatBukti = true;
      _galatBukti = null;
    });
    try {
      final bytes = await _repo.buktiPesanan(widget.pesanan.id);
      if (!mounted) return;
      setState(() {
        _bukti = bytes;
        _memuatBukti = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _galatBukti = e.message;
        _memuatBukti = false;
      });
    }
  }

  Future<bool> _tanya(String judul, String pesan) async {
    final yes = await showDialog<bool>(
      context: context,
      animationStyle: kDialogAnimationStyle,
      builder: (ctx) => AlertDialog(
        title: Text(judul),
        content: Text(pesan),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: AppText.bodyStrong.copyWith(color: AppColors.mute),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Lanjutkan',
              style: AppText.bodyStrong.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _jalankan(
    String aksi,
    String pesanSukses, {
    String? noResi,
    String? konfirmasi,
  }) async {
    if (_proses != null) return;
    if (konfirmasi != null) {
      final yakin = await _tanya('Konfirmasi', konfirmasi);
      if (!yakin || !mounted) return;
    }
    setState(() => _proses = aksi);
    try {
      await _repo.prosesPesanan(
        widget.pesanan.id,
        aksi: aksi,
        noResi: noResi,
      );
      if (!mounted) return;
      showPillToast(context, pesanSukses);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _proses = null);
      showPillToast(context, e.message);
    }
  }

  Future<void> _perbesarBukti(Uint8List bytes) async {
    await showDialog<void>(
      context: context,
      barrierColor: AppColors.scrim,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: AppColors.ink,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Stack(
          children: [
            InteractiveViewer(
              maxScale: 4,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: AppIconButton(
                icon: Icons.close,
                semanticLabel: 'Tutup foto bukti',
                background: AppColors.ink,
                borderColor: AppColors.ink,
                color: Colors.white,
                bordered: false,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pesanan;
    final (foreground, background) = _warnaStatus(p);
    final sibuk = _proses != null;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.inputBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text('Proses ${p.invoice}', style: AppText.h3),
            const SizedBox(height: 4),
            Text(
              '${p.konsumen} · ${formatTanggal(p.tanggal)}',
              style: AppText.caption.copyWith(color: AppColors.mute),
            ),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InfoBaris(
                    label: 'Status',
                    child: StatusBadge(
                      label: p.statusLabel,
                      foreground: foreground,
                      background: background,
                    ),
                  ),
                  _InfoBaris(
                    label: 'Total',
                    child: PriceText(
                      p.total,
                      style: AppText.price.copyWith(fontSize: 15),
                    ),
                  ),
                  _InfoBaris(
                    label: 'Metode',
                    child: Text(
                      p.metodeLabel,
                      style: AppText.bodyStrong.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _InfoBaris(
                    label: 'Pengiriman',
                    child: Text(
                      p.kurirLabel,
                      style: AppText.bodyStrong.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (p.alamat.isNotEmpty)
                    _InfoBaris(
                      label: 'Alamat',
                      child: Text(
                        p.alamat,
                        style: AppText.body.copyWith(fontSize: 13),
                      ),
                    ),
                  if (p.noResi.isNotEmpty)
                    _InfoBaris(
                      label: 'No. resi',
                      child: Text(
                        p.noResi,
                        style: AppText.bodyStrong.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _judulSeksi(
              p.metode == 'midtrans' && !p.buktiAda
                  ? 'Pembayaran online'
                  : 'Bukti pembayaran',
            ),
            const SizedBox(height: 8),
            _buildBukti(p),
            if (p.pengiriman != null) ...[
              const SizedBox(height: 12),
              _judulSeksi('Progres pengiriman'),
              const SizedBox(height: 8),
              ProgresPengiriman(progres: p.pengiriman!),
              const SizedBox(height: 6),
              Text(
                'Status pengiriman berjalan otomatis (simulasi demo).',
                style: AppText.caption.copyWith(fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            ..._aksi(p, sibuk),
          ],
        ),
      ),
    );
  }

  Widget _judulSeksi(String teks) => Text(
        teks,
        style: AppText.label.copyWith(color: AppColors.mute),
      );

  Widget _buildBukti(AdminPesanan p) {
    if (!p.buktiAda) {
      final teks = p.metode == 'midtrans'
          ? 'Bayar online (Midtrans) — status berubah otomatis setelah pembayaran sukses.'
          : 'Pembeli belum mengunggah bukti pembayaran.';
      return Container(
        padding: const EdgeInsets.all(12),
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
                teks,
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
    if (_memuatBukti) {
      return const SkeletonBox(height: 140);
    }
    if (_galatBukti != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Gagal memuat foto bukti. $_galatBukti',
              style: AppText.body.copyWith(
                fontSize: 13,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _muatBukti,
              child: Text(
                'Coba lagi',
                style: AppText.bodyStrong.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final bytes = _bukti;
    if (bytes == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: 'Perbesar foto bukti pembayaran',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => _perbesarBukti(bytes),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: Image.memory(
                bytes,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                cacheWidth: 900,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ketuk foto untuk memperbesar.',
          style: AppText.caption.copyWith(fontSize: 12),
        ),
      ],
    );
  }

  List<Widget> _aksi(AdminPesanan p, bool sibuk) {
    final widgets = <Widget>[];
    void tambah(Widget w) {
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 8));
      widgets.add(w);
    }

    if (p.selesai) {
      tambah(
        Text(
          'Pesanan sudah selesai.',
          style: AppText.caption.copyWith(color: AppColors.mute),
        ),
      );
      return widgets;
    }
    if (p.dibatalkan) {
      tambah(
        Text(
          'Pesanan sudah dibatalkan.',
          style: AppText.caption.copyWith(color: AppColors.mute),
        ),
      );
      return widgets;
    }

    if (p.menunggu) {
      final manual = p.metode != 'midtrans';
      if (manual && !p.buktiAda) {
        tambah(
          Text(
            'Menunggu pembeli mengunggah bukti pembayaran.',
            style: AppText.caption.copyWith(color: AppColors.mute),
          ),
        );
      } else {
        tambah(
          AppButton(
            label: 'Konfirmasi Pembayaran',
            icon: Icons.verified_outlined,
            loading: _proses == 'verifikasi',
            onPressed: sibuk
                ? null
                : () => _jalankan(
                      'verifikasi',
                      'Pembayaran dikonfirmasi, pesanan diproses.',
                      konfirmasi:
                          'Konfirmasi pembayaran pesanan ini? Status berubah menjadi Diproses.',
                    ),
          ),
        );
      }
      if (manual && p.buktiAda) {
        tambah(
          AppButton(
            label: 'Tolak Bukti',
            icon: Icons.close,
            variant: AppButtonVariant.outline,
            loading: _proses == 'tolak_bukti',
            onPressed: sibuk
                ? null
                : () => _jalankan(
                      'tolak_bukti',
                      'Bukti ditolak. Pembeli bisa mengunggah ulang.',
                      konfirmasi:
                          'Tolak bukti pembayaran? Pembeli harus mengunggah ulang bukti.',
                    ),
          ),
        );
      }
    } else if (p.diproses) {
      if (p.isPickup) {
        tambah(
          Text(
            'Pesanan ambil di warung. Tandai selesai setelah pembeli mengambil paket.',
            style: AppText.caption.copyWith(color: AppColors.mute),
          ),
        );
        tambah(
          AppButton(
            label: 'Selesai (Sudah Diambil)',
            icon: Icons.check_circle_outline,
            loading: _proses == 'selesai',
            onPressed: sibuk
                ? null
                : () => _jalankan(
                      'selesai',
                      'Pesanan ditandai selesai.',
                      konfirmasi:
                          'Tandai pesanan ambil di warung ini sudah selesai?',
                    ),
          ),
        );
      } else if (p.perluDikemas) {
        tambah(
          Text(
            'Kemas paket lalu tandai siap diserahkan ke kurir.',
            style: AppText.caption.copyWith(color: AppColors.mute),
          ),
        );
        tambah(
          AppButton(
            label: 'Kemas Paket',
            icon: Icons.inventory_2_outlined,
            loading: _proses == 'kemas',
            onPressed: sibuk
                ? null
                : () => _jalankan('kemas', 'Paket ditandai sudah dikemas.'),
          ),
        );
      } else if (p.siapDikirim) {
        tambah(
          AppField(
            label: 'Nomor resi (opsional)',
            hint: 'Contoh: JNE1234567890',
            controller: _resi,
            textCapitalization: TextCapitalization.characters,
          ),
        );
        tambah(
          AppButton(
            label: 'Serahkan ke Kurir',
            icon: Icons.local_shipping_outlined,
            loading: _proses == 'kirim',
            onPressed: sibuk
                ? null
                : () => _jalankan(
                      'kirim',
                      'Paket diserahkan ke kurir. Pengiriman berjalan otomatis.',
                      noResi: _resi.text.trim(),
                      konfirmasi:
                          'Serahkan paket ke kurir? Status pengiriman akan berjalan otomatis (simulasi).',
                    ),
          ),
        );
      } else if (p.sedangDikirim) {
        tambah(
          Text(
            p.pengiriman?.selesai == true
                ? 'Paket sudah diterima pembeli.'
                : 'Paket sedang dikirim. Status berjalan otomatis hingga selesai.',
            style: AppText.caption.copyWith(color: AppColors.mute),
          ),
        );
      }
    }

    // Batalkan hanya selama paket belum diserahkan ke kurir.
    final bisaBatal = !p.selesai &&
        !p.dibatalkan &&
        p.dikirimAt == null &&
        p.pengiriman == null;
    if (bisaBatal) {
      tambah(
        AppButton(
          label: 'Batalkan Pesanan',
          icon: Icons.cancel_outlined,
          variant: AppButtonVariant.outline,
          loading: _proses == 'batal',
          onPressed: sibuk
              ? null
              : () => _jalankan(
                    'batal',
                    'Pesanan dibatalkan dan stok dikembalikan.',
                    konfirmasi:
                        'Batalkan pesanan ini? Stok produk akan dikembalikan.',
                  ),
        ),
      );
    }
    return widgets;
  }
}

class _InfoBaris extends StatelessWidget {
  const _InfoBaris({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: AppText.caption.copyWith(color: AppColors.mute),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: child),
          ),
        ],
      ),
    );
  }
}
