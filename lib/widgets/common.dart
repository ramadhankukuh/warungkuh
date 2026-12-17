import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/theme.dart';

// ---------------------------------------------------------------------------
// Toast ringkas di atas layar.
// ---------------------------------------------------------------------------

OverlayEntry? _toastEntry;
Timer? _toastTimer;

void showPillToast(BuildContext context, String message) {
  _toastTimer?.cancel();
  try {
    _toastEntry?.remove();
  } catch (_) {}
  final overlay = Overlay.of(context, rootOverlay: true);
  final entry = OverlayEntry(builder: (_) => _PillToast(message: message));
  _toastEntry = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 2300), () {
    try {
      entry.remove();
    } catch (_) {}
    if (identical(_toastEntry, entry)) _toastEntry = null;
  });
}

class _PillToast extends StatelessWidget {
  const _PillToast({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + 12;
    return Positioned(
      top: top,
      left: 20,
      right: 20,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: AppDuration.normal,
          curve: Curves.easeOut,
          builder: (context, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset(0, -8 * (1 - v)),
              child: child,
            ),
          ),
          child: Center(
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: AppColors.accentSoft,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppText.family,
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
