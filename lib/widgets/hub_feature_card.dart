import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'hub_icons.dart';

/// Card fitur Thrift Hub dengan ikon kustom bergaya preloved.
///
/// Ikon dibungkus dalam kontainer neomorphic soft-3D (dual shadow) agar
/// terlihat timbul dari permukaan, dengan label di bawahnya.
class HubFeatureCard extends StatelessWidget {
  const HubFeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final HubIconKind icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.neutral.withValues(alpha: 0.9),
                    offset: const Offset(-2, -2),
                    blurRadius: 5,
                  ),
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    offset: const Offset(2, 3),
                    blurRadius: 6,
                  ),
                  BoxShadow(
                    color: AppColors.border.withValues(alpha: 0.6),
                    offset: const Offset(0, 0),
                    spreadRadius: 1,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: HubIcon(icon, size: 28),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                fontSize: 10.2,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                color: AppColors.primary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
