import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rasaloka_pos/screens/dashboard_screen.dart';
import 'package:rasaloka_pos/screens/login_screen.dart';
import 'package:rasaloka_pos/theme/theme.dart';
import 'package:rasaloka_pos/widgets/product_card.dart';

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

  Future<void> setView(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('login screen fits 360x640', (tester) async {
    await setView(tester, const Size(360, 640));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const LoginScreen(),
    ));
    expect(find.text('Masuk ke RasaLoka'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Daftar').first);
    await tester.pump();
    expect(find.text('Daftar ke RasaLoka'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('consumer flow: catalog, detail, menu, account, history',
      (tester) async {
    await setView(tester, const Size(390, 844));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const DashboardScreen(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Mau oleh-oleh apa?'), findsOneWidget);
    expect(find.text('Halo, Rama'), findsOneWidget);

    // Tap nama produk -> sheet deskripsi.
    await tester.tap(find.text('Lumpia Semarang'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah ke total'), findsOneWidget);
    await tester.tap(find.text('Tutup').first);
    await tester.pumpAndSettle();

    // Tap gambar produk -> tambah ke total.
    await tester.tap(find.byType(ProductCard).first);
    await tester.pump();
    expect(find.text('Total · 1 item'), findsOneWidget);

    // Buka menu pojok kanan atas.
    await tester.tap(find.bySemanticsLabel('Buka menu'));
    await tester.pumpAndSettle();
    expect(find.text('Call Center'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
    await tester.tap(find.text('Update User & Password'));
    await tester.pumpAndSettle();
    expect(find.text('Akun'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Pindah ke Riwayat.
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat belanja'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
  });
}
