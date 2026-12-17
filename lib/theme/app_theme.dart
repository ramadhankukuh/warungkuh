import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.accent,
    onPrimary: Colors.white,
    secondary: AppColors.ink,
    onSecondary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    error: AppColors.danger,
    onError: Colors.white,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
  );

  final baseText = const TextTheme(
    displayLarge: AppText.displayLarge,
    displayMedium: AppText.display,
    headlineLarge: AppText.h1,
    headlineMedium: AppText.h2,
    headlineSmall: AppText.h3,
    titleLarge: AppText.h3,
    titleMedium: AppText.title,
    titleSmall: AppText.label,
    bodyLarge: AppText.body,
    bodyMedium: AppText.body,
    bodySmall: AppText.caption,
    labelLarge: AppText.label,
    labelMedium: AppText.captionStrong,
    labelSmall: AppText.small,
  ).apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
    fontFamily: AppText.family,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: AppColors.paper,
    canvasColor: AppColors.paper,
    splashColor: AppColors.accent.withValues(alpha: 0.10),
    highlightColor: AppColors.accent.withValues(alpha: 0.05),
    dividerColor: AppColors.line,
    visualDensity: VisualDensity.standard,
  );

  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    textTheme: baseText,
    primaryTextTheme: baseText,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: AppText.h3,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: AppText.family,
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      titleTextStyle: AppText.h3,
      contentTextStyle: AppText.body,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.paper,
      showDragHandle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(
        fontFamily: AppText.family,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.mute,
      ),
      labelStyle: AppText.label,
      errorStyle: const TextStyle(
        fontFamily: AppText.family,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.danger,
      ),
      border: border(AppColors.line, 1),
      enabledBorder: border(AppColors.line, 1),
      focusedBorder: border(AppColors.accent, 1.5),
      errorBorder: border(AppColors.danger, 1.5),
      focusedErrorBorder: border(AppColors.danger, 1.5),
      disabledBorder: border(AppColors.line, 1),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.line,
        disabledForegroundColor: AppColors.mute,
        minimumSize: const Size(0, 52),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: AppText.family,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: AppColors.line),
        textStyle: const TextStyle(
          fontFamily: AppText.family,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        textStyle: const TextStyle(
          fontFamily: AppText.family,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
  );
}
