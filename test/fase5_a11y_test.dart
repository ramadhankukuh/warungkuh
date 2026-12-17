import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warungkuh_pos/admin/admin_shell.dart';
import 'package:warungkuh_pos/data/products.dart';
import 'package:warungkuh_pos/models/cart.dart';
import 'package:warungkuh_pos/models/receipt.dart';
import 'package:warungkuh_pos/models/transaction_store.dart';
import 'package:warungkuh_pos/screens/account_page.dart';
import 'package:warungkuh_pos/screens/dashboard_screen.dart';
import 'package:warungkuh_pos/screens/login_screen.dart';
import 'package:warungkuh_pos/screens/nota_screen.dart';
import 'package:warungkuh_pos/screens/payment_screen.dart';
import 'package:warungkuh_pos/screens/shipping_screen.dart';
import 'package:warungkuh_pos/theme/theme.dart';
import 'package:warungkuh_pos/widgets/product_detail_sheet.dart';

/// Fase 5: tidak ada layout exception pada 360x640 dan 411x891,
/// dengan textScale 100% maupun 200%.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'nama_lengkap': 'Rama',
      'username': 'rama',
      'password': 'password123',
      'role': 'konsumen',
      'is_logged_in': true,
      'accounts_v1':
          '[{"nama":"Rama","username":"rama","password":"password123","role":"konsumen"}]',
    });
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget home, {
    required double width,
    required double height,
    required double scale,
    String name = 'screen',
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    final error = tester.takeException();
    if (error != null) {
      final message = error is FlutterError
          ? error.message.toString().split('\n').take(8).join(' | ')
          : error.toString();
      fail('$name: $message (${width.toInt()}x${height.toInt()} x$scale)');
    }
  }

  ReceiptData sampleReceipt() => ReceiptData(
        invoice: 'WK-2026-0042',
        time: DateTime(2026, 12, 17, 14, 32),
        customer: 'Rama',
        lines: const [
          ReceiptLine(name: 'Es Teh Jumbo', qty: 2, price: 3500),
          ReceiptLine(name: 'Lumpia Goreng', qty: 1, price: 5000),
        ],
        subtotal: 12000,
        shippingCost: 5000,
        total: 17000,
        shippingPackage: 'Reguler',
        shippingEta: 'Tiba 2–3 jam',
        destination: 'Mranggen, Demak',
        address: 'Jl. Melati No. 5, Bandungrejo',
        method: 'Transfer BCA',
        status: 'Menunggu verifikasi',
      );

  List<Widget Function()> screens(Cart cart, ReceiptData receipt) => [
        () => const LoginScreen(),
        () => const LoginScreen(startInRegister: true),
        () => const DashboardScreen(),
        () => Scaffold(
              body: ProductDetailSheet(
                product: kProducts.first,
                remaining: 23,
                onAdd: () {},
              ),
            ),
        () => const Scaffold(body: AccountPage()),
        () => ShippingScreen(cart: cart, customerName: 'Rama'),
        () => PaymentScreen(
              cart: cart,
              customerName: 'Rama',
              ongkir: 5000,
              paketLabel: 'Reguler',
              paketEta: 'Tiba 2–3 jam',
              tujuanLabel: 'Mranggen, Demak',
              address: 'Jl. Melati No. 5, Bandungrejo',
            ),
        () => NotaScreen(data: receipt, fresh: true),
        () => const AdminShell(),
        () => const AdminShell(initialTab: 1),
        () => const AdminShell(initialTab: 2),
        () => const AdminShell(initialTab: 3),
      ];

  const names = [
    'Login',
    'LoginDaftar',
    'Dashboard',
    'ProductDetailSheet',
    'Account',
    'Shipping',
    'Payment',
    'Nota',
    'AdminHome',
    'AdminProducts',
    'AdminCustomers',
    'AdminReports',
  ];

  const sizes = [Size(360, 640), Size(411, 891)];

  testWidgets('semua layar aman pada 100% dan 200% text scale', (tester) async {
    final cart = Cart()..add(kProducts.first);
    final receipt = sampleReceipt();
    final builders = screens(cart, receipt);

    for (final size in sizes) {
      for (final scale in const [1.0, 2.0]) {
        for (var i = 0; i < builders.length; i++) {
          TransactionStore.instance.add(receipt);
          await pumpScreen(
            tester,
            builders[i](),
            width: size.width,
            height: size.height,
            scale: scale,
            name: names[i],
          );
        }
      }
    }
  });
}
