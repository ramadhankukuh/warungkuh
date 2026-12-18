import 'package:flutter/material.dart';

import '../api/admin_repository.dart';
import '../api/api_client.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'admin_widgets.dart';

/// Admin: proses pesanan konsumen — verifikasi bayar, kirim (isi resi),
/// tandai selesai. Status tersimpan di DB dan tampil di riwayat konsumen.
class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  final AdminRepository _repo = AdminRepository();

  // Nilai filter = kode status DB ('semua' = tanpa filter).
  String _filter = 'semua';
  List<AdminPesanan>? _daftar;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final data = await _repo.pesanan(
        status: _filter == 'semua' ? null : _filter,
      );
      if (!mounted) return;
      setState(() {
        _daftar = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _daftar = const [];
        _error = e.message;
      });
    }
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
                      ('menunggu_verifikasi', 'Menunggu verifikasi'),
                      ('diproses', 'Dalam pengiriman'),
                      ('selesai', 'Selesai'),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      AppChip(
                        label: chip.$2,
                        selected: _filter == chip.$1,
                        onTap: () {
                          setState(() => _filter = chip.$1);
                          _muat();
                        },
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: daftar == null
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? AdminEmptyState(
                            icon: Icons.wifi_off_outlined,
                            message: 'Gagal memuat pesanan. ${_error!}',
                          )
                        : daftar.isEmpty
                            ? const AdminEmptyState(
                                icon: Icons.receipt_long_outlined,
                                message: 'Belum ada pesanan di status ini.',
                              )
                            : RefreshIndicator(
                                onRefresh: _muat,
                                child: ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 12, 16, 24),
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

class _PesananCard extends StatelessWidget {
  const _PesananCard({required this.pesanan, required this.onTap});

  final AdminPesanan pesanan;
  final VoidCallback onTap;

  Color get _warnaStatus {
    if (pesanan.selesai) return AppColors.success;
    if (pesanan.dibatalkan) return AppColors.danger;
    return AppColors.accentText;
  }

  Color get _warnaLatar {
    if (pesanan.selesai) return AppColors.successSoft;
    if (pesanan.dibatalkan) return AppColors.dangerSoft;
    return AppColors.accentSoft;
  }

  @override
  Widget build(BuildContext context) {
    final p = pesanan;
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
                foreground: _warnaStatus,
                background: _warnaLatar,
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
            p.kurir.isEmpty
                ? 'Ambil di warung'
                : '${p.kurir.toUpperCase()} ${p.layanan}',
            style: AppText.caption.copyWith(color: AppColors.mute),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PriceText(
                  p.total,
                  style: AppText.price.copyWith(fontSize: 15),
                ),
              ),
              Text(
                p.noResi.isEmpty
                    ? 'Tap untuk proses'
                    : 'Resi ${p.noResi}',
                style: AppText.captionStrong.copyWith(
                  fontSize: 12,
                  color: p.noResi.isEmpty ? AppColors.accent : AppColors.mute,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sheet proses: pilih status berikutnya + isi nomor resi saat dikirim.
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
  late String _status = widget.pesanan.status;
  bool _simpan = false;

  @override
  void dispose() {
    _resi.dispose();
    super.dispose();
  }

  Future<void> _simpanStatus() async {
    if (_simpan) return;
    setState(() => _simpan = true);
    try {
      await _repo.prosesPesanan(
        widget.pesanan.id,
        status: _status,
        noResi: _resi.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _simpan = false);
      showPillToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pesanan;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 40,
              height: 4,
              alignment: Alignment.center,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.inputBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text('Proses ${p.invoice}', style: AppText.h3),
            const SizedBox(height: 4),
            Text(
              '${p.konsumen} · ${rupiah(p.total)} · ${p.metode == 'midtrans' ? 'Bayar online' : 'Transfer'}'
              '${p.buktiAda ? ' · bukti terunggah' : ''}',
              style: AppText.caption.copyWith(color: AppColors.mute),
            ),
            const SizedBox(height: 14),
            _PilihanStatus(
              label: 'Dalam pengiriman',
              hint: 'Paket diserahkan ke kurir (bisa isi resi)',
              value: 'diproses',
              grup: _status,
              onSelect: (v) => setState(() => _status = v),
            ),
            _PilihanStatus(
              label: 'Selesai',
              hint: 'Paket sudah diterima konsumen',
              value: 'selesai',
              grup: _status,
              onSelect: (v) => setState(() => _status = v),
            ),
            _PilihanStatus(
              label: 'Dibatalkan',
              hint: 'Pesanan batal (stok dikembalikan admin)',
              value: 'dibatalkan',
              grup: _status,
              onSelect: (v) => setState(() => _status = v),
            ),
            const SizedBox(height: 14),
            AppField(
              label: 'Nomor resi',
              hint: 'Contoh: JNE1234567890',
              controller: _resi,
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Simpan status',
              loading: _simpan,
              onPressed: _simpanStatus,
            ),
          ],
        ),
      ),
    );
  }
}

class _PilihanStatus extends StatelessWidget {
  const _PilihanStatus({
    required this.label,
    required this.hint,
    required this.value,
    required this.grup,
    required this.onSelect,
  });

  final String label;
  final String hint;
  final String value;
  final String grup;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final aktif = grup == value;
    return Semantics(
      button: true,
      selected: aktif,
      label: 'Status $label',
      excludeSemantics: true,
      onTap: () => onSelect(value),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onSelect(value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                Icon(
                  aktif ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 20,
                  color: aktif ? AppColors.accent : AppColors.inputBorder,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppText.bodyStrong.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(hint, style: AppText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
