import 'package:flutter/material.dart';

import 'tokens.dart';

/// Rute halaman dengan transisi fade singkat (maksimal 200 ms).
Route<T> fadeRoute<T>({required WidgetBuilder builder}) {
  return PageRouteBuilder<T>(
    transitionDuration: AppDuration.normal,
    reverseTransitionDuration: AppDuration.fast,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      return FadeTransition(opacity: curved, child: child);
    },
  );
}

/// Gaya animasi bottom sheet (masuk 200 ms, keluar 120 ms).
const AnimationStyle kSheetAnimationStyle = AnimationStyle(
  duration: AppDuration.sheet,
  reverseDuration: AppDuration.fast,
);

/// Gaya animasi dialog (masuk 180 ms, keluar 120 ms).
const AnimationStyle kDialogAnimationStyle = AnimationStyle(
  duration: AppDuration.normal,
  reverseDuration: AppDuration.fast,
);
