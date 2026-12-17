import 'package:flutter/material.dart';

import '../admin/admin_shell.dart';
import '../services/auth_service.dart';
import '../theme/theme.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

/// 01. Splash screen statis: logo, sambutan, progress tipis, status.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future<void>.delayed(const Duration(milliseconds: 2400));
    final logged = await AuthService.isLoggedIn();
    final admin = logged && await AuthService.isAdmin();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: AppDuration.sheet,
        pageBuilder: (_, __, ___) => logged
            ? (admin ? const AdminShell() : const DashboardScreen())
            : const LoginScreen(),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/logo.png',
                      width: 132,
                      height: 132,
                      fit: BoxFit.contain,
                      semanticLabel: 'Logo WarungKuh',
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Selamat datang di',
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.mute,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'WarungKuh',
                      textAlign: TextAlign.center,
                      style: AppText.displayLarge,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Es teh, lumpia, dan jajanan hangat\ndari Bandungrejo, Mranggen.',
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(
                        fontWeight: FontWeight.w500,
                        color: AppColors.mute,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 64,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'Memuat menu',
                    child: Container(
                      width: 72,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: 0.44,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Menyiapkan menu',
                    style: AppText.captionStrong.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.mute,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
