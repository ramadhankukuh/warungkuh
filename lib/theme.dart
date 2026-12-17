// Bridge sementara agar layar lama tetap compile selama redesign bertahap.
// Akan dihapus setelah semua layar memakai lib/theme/theme.dart.
import 'package:flutter/material.dart';

import 'theme/tokens.dart';

export 'theme/tokens.dart';
export 'theme/app_theme.dart';
export 'theme/components.dart';

/// Pengganti cardBox lama tanpa bayangan.
BoxDecoration cardBox({Color color = AppColors.surface, double radius = 14}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: AppColors.line),
  );
}

// Alias token lama agar file yang belum di-redesign tetap compile.
class LegacyColors {
  LegacyColors._();
}
