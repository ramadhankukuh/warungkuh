import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/addresses_repository.dart';
import '../env.dart';
import '../services/auth_service.dart';
import '../theme/theme.dart';
import '../widgets/alamat_sheets.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

/// 10. Tab Akun: profil, alamat pengiriman, update user & password, logout.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.onProfileChanged});

  final VoidCallback? onProfileChanged;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  UserProfile? _profile;
  Alamat? _alamatUtama;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    if (apiBaseUrl.isNotEmpty) _muatAlamatUtama();
  }

  Future<void> _loadProfile() async {
    final p = await AuthService.profile();
    if (!mounted) return;
    setState(() {
      _profile = p;
    });
  }

  /// Alamat utama untuk pratinjau; daftar lengkap dikelola di sheet.
  Future<void> _muatAlamatUtama() async {
    try {
      final daftar = await AddressRepository().daftar();
      if (!mounted) return;
      setState(() {
        _alamatUtama = daftar.isEmpty ? null : daftar.first;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() => _alamatUtama = null);
    }
  }

  /// Buka pengelolaan alamat (pilih/ubah/set utama/tambah).
  Future<void> _kelolaAlamat() async {
    await showModalBottomSheet<Alamat>(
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
      builder: (ctx) => AlamatSheet(terpilih: _alamatUtama),
    );
    if (!mounted) return;
    _muatAlamatUtama();
  }

  /// Buka form update user & password di dalam sheet.
  Future<void> _bukaFormUser() async {
    final ok = await showModalBottomSheet<bool>(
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
      builder: (ctx) => const _FormUserSheet(),
    );
    if (ok == true && mounted) {
      widget.onProfileChanged?.call();
      _loadProfile();
    }
  }

  Future<void> _logout() async {
    final yes = await showDialog<bool>(
      context: context,
      animationStyle: kDialogAnimationStyle,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan keluar dari akun ini.'),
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
              'Keluar',
              style: AppText.bodyStrong.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await AuthService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      fadeRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final nama = (profile?.nama ?? '').trim();
    final initial = nama.isEmpty ? '?' : nama.substring(0, 1).toUpperCase();
    final username = profile?.username ?? '';

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
            children: [
              const Text('Akun', style: AppText.h1),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontFamily: AppText.family,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nama.isEmpty ? 'Konsumen' : nama,
                          style: AppText.priceMedium,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '@$username · masuk dengan username',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(
                            fontSize: 13,
                            color: AppColors.mute,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (apiBaseUrl.isNotEmpty) ...[
                Text(
                  'Alamat pengiriman',
                  style: AppText.label.copyWith(color: AppColors.mute),
                ),
                const SizedBox(height: 10),
                AlamatCard(
                  alamat: _alamatUtama,
                  muat: false,
                  onTap: _kelolaAlamat,
                ),
                const SizedBox(height: 24),
              ],
              Text(
                'Keamanan akun',
                style: AppText.label.copyWith(color: AppColors.mute),
              ),
              const SizedBox(height: 10),
              _MenuRow(
                icon: Icons.manage_accounts_outlined,
                title: 'Update user & password',
                subtitle: username.isEmpty
                    ? 'Ganti username dan password'
                    : 'Username: $username',
                onTap: _bukaFormUser,
              ),
              const SizedBox(height: 28),
              Container(height: 1, color: AppColors.line),
              const SizedBox(height: 4),
              Semantics(
                button: true,
                label: 'Logout',
                excludeSemantics: true,
                onTap: _logout,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _logout,
                    child: SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.logout,
                            size: 22,
                            color: AppColors.danger,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Logout',
                              style: AppText.bodyStrong.copyWith(
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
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
}

/// Baris menu gaya kartu (sama seperti AlamatCard).
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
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
                  Icon(icon, size: 22, color: AppColors.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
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

/// Sheet update user & password (password opsional).
class _FormUserSheet extends StatefulWidget {
  const _FormUserSheet();

  @override
  State<_FormUserSheet> createState() => _FormUserSheetState();
}

class _FormUserSheetState extends State<_FormUserSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _user = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _obscure1 = true;
  bool _obscure2 = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _isiProfile();
  }

  Future<void> _isiProfile() async {
    final p = await AuthService.profile();
    if (!mounted) return;
    setState(() => _user.text = p.username);
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService.updateCredentials(
        username: _user.text.trim(),
        password: _pass.text.isEmpty ? null : _pass.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showPillToast(context, e.message);
      return;
    }
    if (!mounted) return;
    showPillToast(context, 'User & password berhasil diperbarui');
    Navigator.of(context).pop(true);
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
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
                const Text('Update User & Password', style: AppText.h3),
                const SizedBox(height: 14),
                AppField(
                  label: 'Username',
                  controller: _user,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.length < 3) {
                      return 'Username minimal 3 karakter';
                    }
                    if (t.contains(' ')) return 'Username tanpa spasi';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                AppField(
                  label: 'Password baru',
                  controller: _pass,
                  obscureText: _obscure1,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  helperText:
                      'Kosongkan bila tidak ingin ganti password (minimal 6 karakter).',
                  suffix: IconButton(
                    tooltip: _obscure1
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    icon: Icon(
                      _obscure1
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.mute,
                    ),
                    onPressed: () => setState(() => _obscure1 = !_obscure1),
                  ),
                  validator: (v) {
                    // Kosong = biarkan password lama.
                    if (v != null && v.isNotEmpty && v.length < 6) {
                      return 'Password minimal 6 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                AppField(
                  label: 'Ulangi password',
                  controller: _pass2,
                  obscureText: _obscure2,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  onFieldSubmitted: (_) => _update(),
                  suffix: IconButton(
                    tooltip: _obscure2
                        ? 'Tampilkan ulangi password'
                        : 'Sembunyikan ulangi password',
                    icon: Icon(
                      _obscure2
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.mute,
                    ),
                    onPressed: () => setState(() => _obscure2 = !_obscure2),
                  ),
                  validator: (v) {
                    if (_pass.text.isEmpty) return null;
                    if (v == null || v.isEmpty) {
                      return 'Ulangi password wajib diisi';
                    }
                    if (v != _pass.text) {
                      return 'Password tidak sama';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Batal',
                        variant: AppButtonVariant.outline,
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        label: 'Simpan',
                        loading: _busy,
                        onPressed: _update,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
