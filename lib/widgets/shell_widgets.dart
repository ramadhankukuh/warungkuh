import 'package:flutter/material.dart';

import '../config.dart';
import '../theme/theme.dart';

/// 04. Popover menu pojok kanan atas (5 item).
class QuickMenu extends StatelessWidget {
  const QuickMenu({super.key, required this.onSelect});

  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 272,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x38231A14),
            blurRadius: 32,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MenuItem(
                icon: Icons.call_outlined,
                title: 'Call Center',
                subtitle: kStorePhoneDisplay,
                onTap: () => onSelect('call'),
              ),
              _MenuItem(
                icon: Icons.sms_outlined,
                title: 'SMS Center',
                subtitle: 'Kirim pesanan lewat SMS',
                onTap: () => onSelect('sms'),
              ),
              _MenuItem(
                icon: Icons.location_on_outlined,
                title: 'Lokasi / Maps',
                subtitle: 'Bandungrejo, Mranggen',
                onTap: () => onSelect('maps'),
              ),
              const _MenuDivider(),
              _MenuItem(
                icon: Icons.person_outline,
                title: 'Update User & Password',
                subtitle: 'Ubah data akun',
                onTap: () => onSelect('user'),
              ),
              const _MenuDivider(),
              _MenuItem(
                icon: Icons.logout,
                title: 'Logout',
                color: AppColors.danger,
                minHeight: 48,
                onTap: () => onSelect('logout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// App bar langkah checkout: tombol kembali, judul, "Langkah x dari 2",
/// dan garis progres dua segmen.
class CheckoutAppBar extends StatelessWidget {
  const CheckoutAppBar({
    super.key,
    required this.title,
    required this.step,
  });

  final String title;
  final int step;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SafeArea(
          bottom: false,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left,
                        size: 24,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppText.family,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.18,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Langkah $step dari 2',
                        style: AppText.captionStrong.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.mute,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var i = 1; i <= 2; i++) ...[
                if (i > 1) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= step ? AppColors.accent : AppColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Container(height: 1, color: AppColors.line),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = AppColors.ink,
    this.minHeight = 52,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final double minHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: subtitle == null ? title : '$title, $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: AppText.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: AppText.caption.copyWith(color: AppColors.mute),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
