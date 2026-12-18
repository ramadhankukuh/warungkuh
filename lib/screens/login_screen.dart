import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../admin/admin_shell.dart';
import '../api/api_client.dart';
import '../services/auth_service.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';

/// 02. Login & daftar dengan segmented control dan opsi Google/Facebook (UI).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.startInRegister = false});

  final bool startInRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();

  late bool _isRegister = widget.startInRegister;
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _nama.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _toast(String msg) => showPillToast(context, msg);

  /// Arahkan sesuai role (dipakai semua jalur login).
  Future<void> _masuk() async {
    final admin = await AuthService.isAdmin();
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.of(context).pushReplacement(
      fadeRoute<void>(
        builder: (_) =>
            admin ? const AdminShell() : const DashboardScreen(),
      ),
    );
  }

  /// Login Google: minta ID token lalu kirim ke backend untuk diverifikasi.
  Future<void> _loginGoogle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final clientId = await AuthService.googleClientId();
      if (clientId.isEmpty) {
        throw ApiException('Login Google belum dikonfigurasi (isi GOOGLE_CLIENT_ID di server, lihat docs/setup-auth.md)');
      }
      final signIn = GoogleSignIn.instance;
      await signIn.initialize(serverClientId: clientId);
      if (!signIn.supportsAuthenticate()) {
        throw ApiException('Perangkat tidak mendukung login Google');
      }
      final akun = await signIn.authenticate();
      final idToken = akun.authentication.idToken;
      if (idToken == null) {
        throw ApiException('Gagal mendapatkan token Google');
      }
      await AuthService.loginWithGoogle(idToken);
      await _masuk();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(e.message);
    } on GoogleSignInException catch (e) {
      debugPrint('GoogleSignInException: ${e.code} ${e.description}');
      if (!mounted) return;
      setState(() => _busy = false);
      final detail = (e.description ?? '').trim();
      _toast(switch (e.code) {
        GoogleSignInExceptionCode.canceled =>
          'Login Google dibatalkan / OAuth belum cocok. Cek package + SHA-1 Android di Google Cloud.',
        GoogleSignInExceptionCode.clientConfigurationError =>
          'Konfigurasi OAuth Google salah (package, SHA-1, atau client ID).',
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google Sign-In tidak tersedia di perangkat ini (cek Play Services).',
        GoogleSignInExceptionCode.uiUnavailable =>
          'Tidak bisa menampilkan pilihan akun Google.',
        _ => 'Login Google gagal (${e.code.name})'
            '${detail.isEmpty ? '' : ': $detail'}',
      });
    } on PlatformException catch (e) {
      debugPrint('PlatformException Google: ${e.code} ${e.message}');
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Login Google gagal (${e.code})'
          '${e.message == null || e.message!.isEmpty ? '' : ': ${e.message}'}');
    } catch (e) {
      debugPrint('Login Google gagal: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Login Google dibatalkan atau gagal');
    }
  }

  /// Login Facebook: kirim access token ke backend untuk diverifikasi.
  Future<void> _loginFacebook() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // Hanya minta public_profile: cukup untuk login di App Mode Live tanpa
      // App Review izin email (email jadi opsional / null di database).
      final hasil = await FacebookAuth.instance.login(
        permissions: ['public_profile'],
      );
      final token = hasil.accessToken?.tokenString;
      if (hasil.status == LoginStatus.cancelled) {
        throw ApiException('Login Facebook dibatalkan');
      }
      if (hasil.status != LoginStatus.success || token == null) {
        final detail = (hasil.message ?? '').trim();
        debugPrint('Login Facebook gagal: $detail');
        throw ApiException(
          'Login Facebook gagal'
          '${detail.isEmpty ? '' : ': $detail'}. '
          'Pastikan aplikasi Meta sudah berstatus Live dan App ID/Client Token benar.',
        );
      }
      await AuthService.loginWithFacebook(token);
      await _masuk();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(e.message);
    } on PlatformException catch (e) {
      debugPrint('PlatformException Facebook: ${e.code} ${e.message}');
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Login Facebook gagal (${e.code})'
          '${e.message == null || e.message!.isEmpty ? '' : ': ${e.message}'}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Login Facebook belum siap (lihat docs/setup-auth.md)');
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final user = _user.text.trim();
    final pass = _pass.text;

    if (_isRegister) {
      try {
        await AuthService.register(
          nama: _nama.text.trim(),
          username: user,
          password: pass,
        );
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _busy = false);
        _toast(e.message);
        return;
      }
      if (!mounted) return;
      // Setelah daftar, kembali ke form masuk agar user login manual.
      setState(() {
        _busy = false;
        _isRegister = false;
        _nama.clear();
        _user.clear();
        _pass.clear();
      });
      _formKey.currentState?.reset();
      _toast('Akun "$user" berhasil dibuat. Silakan masuk.');
      return;
    }

    bool ok;
    try {
      ok = await AuthService.login(user, pass);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(e.message);
      return;
    }
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      _toast('Username atau password salah');
      return;
    }
    await _masuk();
  }

  void _setMode(bool register) {
    if (_busy || _isRegister == register) return;
    setState(() {
      _isRegister = register;
      _nama.clear();
      _user.clear();
      _pass.clear();
      _obscure = true;
    });
    _formKey.currentState?.reset();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 72, 24, 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: viewport.maxHeight - 72 - 32,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Image.asset(
                          'assets/logo.png',
                          width: 56,
                          height: 56,
                          fit: BoxFit.contain,
                          cacheWidth: 112,
                          semanticLabel: 'Logo WarungKuh',
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _isRegister
                            ? 'Daftar ke WarungKuh'
                            : 'Masuk ke WarungKuh',
                        style: const TextStyle(
                          fontFamily: AppText.family,
                          fontSize: 28,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isRegister
                            ? 'Buat akun untuk mulai memesan.'
                            : 'Pesan es teh dan jajanan tanpa antre.',
                        style: AppText.body.copyWith(color: AppColors.mute),
                      ),
                      const SizedBox(height: 28),
                      _ModeSegment(
                        isRegister: _isRegister,
                        onChanged: _setMode,
                      ),
                      const SizedBox(height: 24),
                      Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isRegister) ...[
                              AppField(
                                label: 'Nama lengkap',
                                hint: 'Nama kamu',
                                controller: _nama,
                                textInputAction: TextInputAction.next,
                                textCapitalization: TextCapitalization.words,
                                autofillHints: const [AutofillHints.name],
                                validator: (v) =>
                                    (v == null || v.trim().length < 3)
                                        ? 'Nama lengkap minimal 3 karakter'
                                        : null,
                              ),
                              const SizedBox(height: 16),
                            ],
                            AppField(
                              label: 'Username',
                              hint: 'username',
                              controller: _user,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              autofillHints: const [AutofillHints.username],
                              validator: (v) {
                                final t = v?.trim() ?? '';
                                if (_isRegister) {
                                  if (t.length < 3) {
                                    return 'Username minimal 3 karakter';
                                  }
                                  if (t.contains(' ')) {
                                    return 'Username tanpa spasi';
                                  }
                                } else if (t.isEmpty) {
                                  return 'Username wajib diisi';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            AppField(
                              label: 'Password',
                              hint: 'Password',
                              controller: _pass,
                              obscureText: _obscure,
                              textInputAction: TextInputAction.done,
                              autocorrect: false,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => _submit(),
                              suffix: IconButton(
                                tooltip: _obscure
                                    ? 'Tampilkan password'
                                    : 'Sembunyikan password',
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                  color: AppColors.mute,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                              validator: (v) {
                                final t = v ?? '';
                                if (_isRegister) {
                                  if (t.length < 6) {
                                    return 'Password minimal 6 karakter';
                                  }
                                } else if (t.isEmpty) {
                                  return 'Password wajib diisi';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        label: _isRegister ? 'Daftar' : 'Masuk',
                        loading: _busy,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(child: Divider(height: 1)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'atau',
                              style: AppText.captionStrong.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.mute,
                              ),
                            ),
                          ),
                          const Expanded(child: Divider(height: 1)),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _SocialButton(
                        badge: 'G',
                        label: 'Lanjut dengan Google',
                        onTap: _loginGoogle,
                      ),
                      const SizedBox(height: 12),
                      _SocialButton(
                        badge: 'f',
                        label: 'Lanjut dengan Facebook',
                        onTap: _loginFacebook,
                      ),
                      const Spacer(),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _isRegister
                                ? 'Sudah punya akun? '
                                : 'Belum punya akun? ',
                            style: AppText.body.copyWith(
                              color: AppColors.mute,
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: _isRegister ? 'Masuk' : 'Daftar',
                            excludeSemantics: true,
                            onTap: _busy
                                ? null
                                : () => _setMode(!_isRegister),
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.sm),
                              onTap: _busy
                                  ? null
                                  : () => _setMode(!_isRegister),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 44),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 10,
                                  ),
                                  child: Text(
                                    _isRegister ? 'Masuk' : 'Daftar',
                                    style: AppText.bodyStrong.copyWith(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w700,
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
            );
          },
        ),
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({required this.isRegister, required this.onChanged});

  final bool isRegister;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.segmentBg,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: 'Masuk',
              selected: !isRegister,
              onTap: () => onChanged(false),
            ),
          ),
          Expanded(
            child: _SegmentButton(
              label: 'Daftar',
              selected: isRegister,
              onTap: () => onChanged(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border: selected
                      ? Border.all(color: AppColors.line)
                      : null,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppText.family,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? AppColors.ink : AppColors.mute,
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

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.badge,
    required this.label,
    required this.onTap,
  });

  final String badge;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
            side: const BorderSide(color: AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.segmentBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontFamily: AppText.family,
                        fontSize: badge == 'f' ? 14 : 13,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodyStrong.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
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
