import 'package:flutter/material.dart';

import '../config.dart';
import '../models/cart.dart';
import '../models/product.dart';
import '../services/auth_service.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/launcher.dart';
import '../widgets/common.dart';
import '../widgets/product_detail_sheet.dart';
import '../widgets/shell_widgets.dart';
import 'account_page.dart';
import 'catalog_page.dart';
import 'login_screen.dart';
import 'shipping_screen.dart';
import 'tab_pages.dart';

/// Dashboard konsumen: tab datar Katalog / Riwayat / Akun.
/// - Menu pojok kanan atas (⋯): Call Center, SMS, Maps, Update Akun, Logout
/// - Ketuk nama produk  -> deskripsi produk
/// - Ketuk gambar       -> tambah ke total
/// - Ketuk total bar    -> checkout
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final Cart _cart = Cart();
  UserProfile? _profile;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _cart.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final p = await AuthService.profile();
    if (!mounted) return;
    setState(() => _profile = p);
  }

  String get _firstName {
    final nama = (_profile?.nama ?? '').trim();
    if (nama.isEmpty) return 'Konsumen';
    return nama.split(RegExp(r'\s+')).first;
  }

  // ---------------------------------------------------------------- actions

  void _add(Product p) {
    final ok = _cart.add(p);
    showPillToast(
      context,
      ok ? '+1 ${p.name} (${rupiah(p.price)})' : 'Stok ${p.name} habis',
    );
  }

  void _remove(Product p) {
    if (_cart.qtyOf(p) == 0) return;
    _cart.decrement(p);
    showPillToast(context, '-1 ${p.name}');
  }

  void _showDetail(Product p) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.scrim,
      sheetAnimationStyle: kSheetAnimationStyle,
      constraints: const BoxConstraints(maxWidth: 448),
      builder: (_) => ProductDetailSheet(
        product: p,
        remaining: p.stock - _cart.qtyOf(p),
        onAdd: () => _add(p),
      ),
    );
  }

  Future<void> _openPayment() async {
    if (_cart.isEmpty) {
      showPillToast(
        context,
        'Belum ada pesanan. Ketuk foto produk untuk menambah.',
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ShippingScreen(
          cart: _cart,
          customerName: _profile?.nama ?? 'Konsumen',
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _openMenu() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup menu',
      barrierColor: AppColors.scrim,
      transitionDuration: AppDuration.fast,
      pageBuilder: (ctx, _, __) {
        return SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 70, right: 16),
              child: QuickMenu(
                onSelect: (v) {
                  Navigator.of(ctx).pop();
                  _onMenu(v);
                },
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: ScaleTransition(
          alignment: Alignment.topRight,
          scale: Tween<double>(begin: 0.96, end: 1).animate(
            CurvedAnimation(parent: anim, curve: Curves.easeOut),
          ),
          child: child,
        ),
      ),
    );
  }

  Future<void> _onMenu(String value) async {
    switch (value) {
      case 'call':
        await openExternal(context, Uri(scheme: 'tel', path: kStorePhone));
        break;
      case 'sms':
        const body = 'Halo RasaLoka, saya ingin memesan: ';
        await openExternal(
          context,
          Uri.parse('sms:$kStorePhone?body=${Uri.encodeComponent(body)}'),
        );
        break;
      case 'maps':
        await openExternal(
          context,
          Uri.https('www.google.com', '/maps/search/', {
            'api': '1',
            'query': kStoreMapQuery,
          }),
        );
        break;
      case 'user':
        if (!mounted) return;
        setState(() => _tab = 2);
        break;
      case 'logout':
        await _logout();
        break;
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

  // ------------------------------------------------------------------ build

  Widget _currentPage() {
    switch (_tab) {
      case 1:
        return const HistoryPage();
      case 2:
        return AccountPage(onProfileChanged: _loadProfile);
      default:
        return CatalogPage(
          cart: _cart,
          nama: _firstName,
          onMenu: _openMenu,
          onAdd: _add,
          onRemove: _remove,
          onDetail: _showDetail,
        );
    }
  }

  static const _navItems = <AppNavItem>[
    AppNavItem(icon: Icons.grid_view_outlined, label: 'Katalog'),
    AppNavItem(icon: Icons.receipt_long_outlined, label: 'Riwayat'),
    AppNavItem(icon: Icons.person_outline, label: 'Akun'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Column(
        children: [
          Expanded(child: _currentPage()),
          if (_tab == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListenableBuilder(
                    listenable: _cart,
                    builder: (context, _) => TotalBar(
                      itemCount: _cart.itemCount,
                      total: _cart.subtotal,
                      onTap: _openPayment,
                    ),
                  ),
                ),
              ),
            ),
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
