import 'package:flutter/material.dart';

/// Token warna "kertas dan terakota".
class AppColors {
  AppColors._();

  // Dasar
  static const paper = Color(0xFFFAF6EF);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF231A14);
  static const mute = Color(0xFF6B5B4F);
  static const line = Color(0xFFE8DFD0);

  // Aksen
  static const accent = Color(0xFFA8431A);
  static const accentSoft = Color(0xFFF6E8DD);
  static const accentText = Color(0xFF8A3414);
  static const accentBorder = Color(0xFFEBCFBC);
  static const accentTextMuted = Color(0xFF5A3A28);

  // Status
  static const success = Color(0xFF2F6B3A);
  static const successSoft = Color(0xFFE3EFE1);
  static const danger = Color(0xFFB3261E);
  static const dangerSoft = Color(0xFFFBEAE7);

  // Netral pendukung
  static const inputBorder = Color(0xFFB7A998);
  static const photoBg = Color(0xFFEFE6D6);
  static const segmentBg = Color(0xFFF0E8DA);
  static const tableHeader = Color(0xFFF4EDE0);
  static const bodySoft = Color(0xFF3E3129);
  static const scrim = Color(0x73231A14);
  static const placeholder = Color(0xFFB7A998);

  // Alias sementara untuk layar lama (dihapus setelah semua layar di-redesign).
  static const primary = accent;
  static const primaryContainer = accent;
  static const amberSoft = accentSoft;
  static const bg = paper;
  static const fill = segmentBg;
  static const subtle = mute;
  static const separator = line;
  static const tertiary = inputBorder;
  static const green = success;
  static const greenLight = successSoft;
  static const greenDark = success;
  static const red = danger;
  static const redLight = dangerSoft;
  static const dark = ink;
  static const neutral900 = ink;
  static const neutral800 = ink;
  static const neutral600 = mute;
  static const neutral100 = segmentBg;
  static const neutral50 = paper;
  static const emerald = success;
}

/// Skala radius: 12 input/tombol, 14 kartu, 18 chip, 20 sheet.
class AppRadius {
  AppRadius._();
  static const double sm = 8;
  static const double badge = 6;
  static const double input = 12;
  static const double button = 12;
  static const double card = 14;
  static const double chip = 18;
  static const double sheet = 20;
  static const double pill = 999;
}

/// Skala spasi 4 / 8 / 12 / 16 / 24.
class AppSpace {
  AppSpace._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Durasi transisi maksimal 200 ms.
class AppDuration {
  AppDuration._();
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 180);
  static const Duration sheet = Duration(milliseconds: 200);
}

/// Tipografi Plus Jakarta Sans.
class AppText {
  AppText._();

  static const String family = 'PlusJakartaSans';
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const TextStyle display = TextStyle(
    fontFamily: family,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -0.9,
    color: AppColors.ink,
  );

  static const TextStyle displayLarge = TextStyle(
    fontFamily: family,
    fontSize: 40,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -1.2,
    color: AppColors.ink,
  );

  static const TextStyle h1 = TextStyle(
    fontFamily: family,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: -0.48,
    color: AppColors.ink,
  );

  static const TextStyle h2 = TextStyle(
    fontFamily: family,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.25,
    letterSpacing: -0.44,
    color: AppColors.ink,
  );

  static const TextStyle h3 = TextStyle(
    fontFamily: family,
    fontSize: 18,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: -0.18,
    color: AppColors.ink,
  );

  static const TextStyle title = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.35,
    letterSpacing: -0.14,
    color: AppColors.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.5,
    color: AppColors.ink,
  );

  static const TextStyle bodySoft = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.65,
    color: AppColors.bodySoft,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: AppColors.ink,
  );

  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: AppColors.ink,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: AppColors.mute,
  );

  static const TextStyle captionStrong = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: AppColors.mute,
  );

  static const TextStyle small = TextStyle(
    fontFamily: family,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.mute,
  );

  static const TextStyle price = TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w800,
    height: 1.3,
    color: AppColors.ink,
    fontFeatures: tabular,
  );

  static const TextStyle priceMedium = TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w800,
    height: 1.25,
    color: AppColors.ink,
    fontFeatures: tabular,
  );

  static const TextStyle priceLarge = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 1.25,
    color: AppColors.ink,
    fontFeatures: tabular,
  );

  static const TextStyle priceHero = TextStyle(
    fontFamily: family,
    fontSize: 32,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: -0.64,
    color: AppColors.ink,
    fontFeatures: tabular,
  );

  static TextStyle withColor(TextStyle style, Color color) =>
      style.copyWith(color: color);
}
