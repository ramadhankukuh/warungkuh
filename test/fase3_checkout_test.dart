import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rasaloka_pos/screens/dashboard_screen.dart';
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

  testWidgets('checkout flow: shipping, payment, nota, history',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const DashboardScreen(),
    ));
    await tester.pumpAndSettle();

    // Tambah satu produk lalu buka checkout.
    await tester.tap(find.byType(ProductCard).first);
    await tester.pump();
    expect(find.text('Total · 1 item'), findsOneWidget);
    await tester.tap(find.text('Total · 1 item'));
    await tester.pumpAndSettle();

    expect(find.text('Pengiriman'), findsOneWidget);
    expect(find.text('Langkah 1 dari 2'), findsOneWidget);
    expect(find.textContaining('Total · ongkir Rp 5.000'), findsOneWidget);

    // Alamat kosong -> toast, tetap di layar pengiriman.
    await tester.tap(find.text('Ke pembayaran'));
    await tester.pump();
    expect(find.text('Isi alamat pengiriman dulu.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Ganti paket ke Ekspres -> ongkir 9.000.
    await tester.tap(find.text('Ekspres'));
    await tester.pump();
    expect(find.textContaining('Total · ongkir Rp 9.000'), findsOneWidget);

    // Ganti tujuan ke Pedurungan (+3.500) -> ongkir 12.500.
    await tester.tap(find.text('Semarang Timur'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih tujuan pengiriman'), findsOneWidget);
    await tester.tap(find.text('Pedurungan, Semarang'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Total · ongkir Rp 12.500'), findsOneWidget);

    // Isi alamat lalu pilih Ambil di warung -> gratis.
    await tester.enterText(
      find.byType(TextFormField).first,
      'Jl. Melati No. 5',
    );
    await tester.pump();
    await tester.tap(find.text('Ambil di warung'));
    await tester.pump();
    expect(find.textContaining('Total · ongkir Gratis'), findsOneWidget);

    await tester.tap(find.text('Ke pembayaran'));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran'), findsOneWidget);
    expect(find.text('Langkah 2 dari 2'), findsOneWidget);
    expect(find.text('Transfer bank'), findsOneWidget);
    expect(find.text('1234 5678 90'), findsOneWidget);

    // Transfer tanpa bukti -> toast.
    await tester.tap(find.text('Konfirmasi pembayaran'));
    await tester.pump();
    expect(find.text('Unggah foto bukti pembayaran dulu.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Pilih Bayar di tempat lalu konfirmasi.
    await tester.ensureVisible(find.text('Bayar di tempat'));
    await tester.tap(find.text('Bayar di tempat'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Tidak perlu unggah bukti'),
      findsOneWidget,
    );

    await tester.tap(find.text('Konfirmasi pembayaran'));
    await tester.pumpAndSettle();
    expect(find.text('Pesanan diterima'), findsOneWidget);
    expect(find.text('Bayar di tempat'), findsOneWidget);
    expect(find.text('Diproses'), findsOneWidget);
    expect(find.text('Ongkir · Ambil di warung'), findsOneWidget);
    expect(find.text('Gratis'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Kembali ke katalog: keranjang sudah kosong.
    await tester.ensureVisible(find.text('Kembali ke katalog'));
    await tester.tap(find.text('Kembali ke katalog'));
    await tester.pumpAndSettle();
    expect(find.text('Mau oleh-oleh apa?'), findsOneWidget);
    expect(find.text('Total · 0 item'), findsOneWidget);

    // Riwayat memuat pesanan dan nota bisa dibuka lagi.
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat belanja'), findsOneWidget);
    expect(find.textContaining('RL-'), findsOneWidget);
    await tester.tap(find.textContaining('RL-'));
    await tester.pumpAndSettle();
    expect(find.text('Nota'), findsOneWidget);
    expect(find.text('Pesanan diterima'), findsNothing);
    expect(find.text('Bayar di tempat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
