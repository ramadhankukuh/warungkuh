import 'package:flutter/material.dart';

import '../screens/login_screen.dart';
import '../services/auth_service.dart';
import '../theme/theme.dart';
import 'admin_customers.dart';
import 'admin_home.dart';
import 'admin_orders.dart';
import 'admin_products.dart';
import 'admin_reports.dart';

/// Kerangka area admin: 5 tab (Beranda, Pesanan, Produk, Konsumen, Laporan).
class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    this.initialTab = 0,
    this.initialReportMode = 'periodik',
  });

  final int initialTab;
  final String initialReportMode;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  late int _tab = widget.initialTab;
  late String _reportMode = widget.initialReportMode;

  static const _navItems = <AppNavItem>[
    AppNavItem(icon: Icons.home_outlined, label: 'Beranda'),
    AppNavItem(icon: Icons.local_shipping_outlined, label: 'Pesanan'),
    AppNavItem(icon: Icons.inventory_2_outlined, label: 'Produk'),
    AppNavItem(icon: Icons.people_outline, label: 'Konsumen'),
    AppNavItem(icon: Icons.bar_chart_outlined, label: 'Laporan'),
  ];

  void _openReports(String mode) {
    setState(() {
      _reportMode = mode;
      _tab = 4;
    });
  }

  Future<void> _logout() async {
    final yes = await showDialog<bool>(
      context: context,
      animationStyle: kDialogAnimationStyle,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan keluar dari akun admin.'),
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

  Widget _currentPage() {
    switch (_tab) {
      case 1:
        return const AdminOrdersPage();
      case 2:
        return const AdminProductsPage();
      case 3:
        return const AdminCustomersPage();
      case 4:
        return AdminReportsPage(
          key: ValueKey('admin-report-$_reportMode'),
          initialMode: _reportMode,
        );
      default:
        return AdminHomePage(
          onOpenOrders: () => setState(() => _tab = 1),
          onOpenProducts: () => setState(() => _tab = 2),
          onOpenCustomers: () => setState(() => _tab = 3),
          onOpenReports: _openReports,
          onLogout: _logout,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Column(
        children: [
          Expanded(child: _currentPage()),
          AppBottomNav(
            items: _navItems,
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ],
      ),
    );
  }
}
