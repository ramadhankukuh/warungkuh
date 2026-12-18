import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:rasaloka_pos/admin/admin_shell.dart';
import 'package:rasaloka_pos/api/api_client.dart';
import 'package:rasaloka_pos/api/auth_repository.dart';
import 'package:rasaloka_pos/screens/login_screen.dart';
import 'package:rasaloka_pos/screens/splash_screen.dart';
import 'package:rasaloka_pos/theme/theme.dart';

import 'helpers/secure_storage_mock.dart';

/// Stub plugin agar export bisa diuji tanpa perangkat.
class _TempDirMock extends PathProviderPlatform {
  @override
  Future<String?> getTemporaryPath() async => Directory.systemTemp.path;
}

class _ShareMock extends SharePlatform {
  @override
  Future<ShareResult> share(ShareParams params) async => ShareResult.unavailable;
}

void main() {
  const accountsJson =
      '[{"nama":"Rama","username":"rama","password":"password123","role":"konsumen"}]';

  setUp(() {
    mockSecureStorage();
    PathProviderPlatform.instance = _TempDirMock();
    SharePlatform.instance = _ShareMock();
    TestWidgetsFlutterBinding.ensureInitialized();
    // Printing.sharePdf: balas sukses tanpa perangkat.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('net.nfet.printing'),
      (call) async => 1,
    );
    SharedPreferences.setMockInitialValues({
      'accounts_v1': accountsJson,
    });
  });

  Future<void> setView(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('login admin diarahkan ke AdminShell', (tester) async {
    // Admin hanya lewat backend; mock API menggantikan server sungguhan.
    AuthRepository.instance = AuthRepository(
      client: ApiClient(
        baseUrl: 'http://tes.local',
        client: MockClient((req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['username'] == 'admin' && body['password'] == 'admin123') {
            return http.Response(
              jsonEncode({
                'token': 'tok-admin',
                'user': {
                  'id': 1,
                  'nama': 'Admin RasaLoka',
                  'username': 'admin',
                  'role': 'admin',
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({'error': 'Username atau password salah'}),
            401,
          );
        }),
      ),
    );
    addTearDown(() => AuthRepository.instance = AuthRepository());
    await setView(tester, const Size(390, 844));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const LoginScreen(),
    ));
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).at(0), 'admin');
    await tester.enterText(find.byType(TextFormField).at(1), 'admin123');
    await tester.tap(find.widgetWithText(AppButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('ADMIN'), findsOneWidget);
    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Penjualan hari ini'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('Pesanan hari ini'), findsOneWidget);
    expect(find.text('Produk aktif'), findsOneWidget);
    expect(find.text('Kelola produk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('splash mengarahkan admin yang sudah login', (tester) async {
    SharedPreferences.setMockInitialValues({
      'nama_lengkap': 'Admin RasaLoka',
      'username': 'admin',
      'password': 'rahasia123',
      'role': 'admin',
      'is_logged_in': true,
      'accounts_v1': accountsJson,
    });
    await setView(tester, const Size(360, 640));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const SplashScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();
    expect(find.text('ADMIN'), findsOneWidget);
    expect(find.text('Beranda'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kelola produk, konsumen, laporan, export, dan logout admin',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'nama_lengkap': 'Admin RasaLoka',
      'username': 'admin',
      'password': 'rahasia123',
      'role': 'admin',
      'is_logged_in': true,
      'accounts_v1': accountsJson,
    });
    await setView(tester, const Size(390, 844));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const AdminShell(),
    ));
    await tester.pumpAndSettle();

    // --- Produk ---
    await tester.tap(find.text('Produk'));
    await tester.pumpAndSettle();
    expect(find.text('Kelola produk'), findsOneWidget);
    expect(find.text('Lumpia Semarang'), findsOneWidget);

    // Cari produk.
    await tester.enterText(find.byType(TextField), 'Wingko');
    await tester.pump();
    expect(find.text('Wingko Babat'), findsOneWidget);
    expect(find.text('Lumpia Semarang'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('Lumpia Semarang'), findsOneWidget);

    // Tambah produk.
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah produk'), findsOneWidget);
    final formFields = find.byType(TextFormField);
    await tester.enterText(formFields.at(0), 'Pisang Goreng');
    await tester.enterText(formFields.at(1), 'Manis Renyah');
    await tester.enterText(formFields.at(2), '7000');
    await tester.enterText(formFields.at(3), '12');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Produk ditambahkan.'), findsOneWidget);
    expect(find.text('Pisang Goreng'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Ubah produk pertama.
    await tester.tap(find.bySemanticsLabel('Ubah Lumpia Semarang'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah produk'), findsOneWidget);
    final editFields = find.byType(TextFormField);
    await tester.enterText(editFields.at(0), 'Lumpia Semarang Spesial');
    await tester.enterText(editFields.at(2), '26000');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Produk diperbarui.'), findsOneWidget);
    expect(find.text('Lumpia Semarang Spesial'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Hapus produk hasil edit.
    await tester.tap(find.bySemanticsLabel('Hapus Lumpia Semarang Spesial'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus produk?'), findsOneWidget);
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Produk dihapus.'), findsOneWidget);
    expect(find.text('Lumpia Semarang Spesial'), findsNothing);
    await tester.pump(const Duration(seconds: 3));

    // --- Konsumen ---
    await tester.tap(find.text('Konsumen'));
    await tester.pumpAndSettle();
    expect(find.text('Kelola konsumen'), findsOneWidget);
    expect(find.text('1 konsumen terdaftar'), findsOneWidget);
    expect(find.text('Rama'), findsOneWidget);

    // --- Laporan ---
    await tester.tap(find.text('Laporan'));
    await tester.pumpAndSettle();
    expect(find.text('Laporan penjualan'), findsOneWidget);
    expect(find.text('Global'), findsOneWidget);
    expect(find.text('Periodik'), findsOneWidget);
    expect(find.text('Dari'), findsOneWidget);
    expect(find.text('Sampai'), findsOneWidget);
    expect(find.text('Total penjualan'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.textContaining(RegExp(r'RL\d{7,}')), findsNothing);

    // Ganti ke Global: kotak tanggal disembunyikan.
    await tester.tap(find.text('Global'));
    await tester.pumpAndSettle();
    expect(find.text('Dari'), findsNothing);
    expect(find.text('Rp 0'), findsOneWidget);
    await tester.tap(find.text('Periodik'));
    await tester.pumpAndSettle();
    expect(find.text('Dari'), findsOneWidget);

    // Export: toast muncul (isi file nyata di perangkat; di test plugin
    // share tidak ada jadi toast gagal yang tampil).
    await tester.tap(find.text('Excel'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(RegExp('laporan Excel', caseSensitive: false)),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(RegExp('laporan PDF', caseSensitive: false)),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));

    // --- Logout ---
    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Logout'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar?'), findsOneWidget);
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke RasaLoka'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
