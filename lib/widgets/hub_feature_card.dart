import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'hub_icons.dart';

/// Card fitur Thrift Hub dengan ikon kustom bergaya preloved.
///
/// Ikon dibungkus dalam kontainer neomorphic soft-3D (dual shadow) agar
/// terlihat timbul dari permukaan, dengan ripple InkWell terpotong rapi.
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
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.neutral,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              // Top-left highlight (light source)
              BoxShadow(
                color: AppColors.neutral.withValues(alpha: 0.9),
                offset: const Offset(-3, -3),
                blurRadius: 6,
                spreadRadius: 0,
              ),
              // Bottom-right drop shadow
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.08),
                offset: const Offset(3, 3),
                blurRadius: 8,
                spreadRadius: 0,
              ),
              // Subtle border definition
              BoxShadow(
                color: AppColors.border.withValues(alpha: 0.5),
                offset: const Offset(0, 0),
                blurRadius: 0,
                spreadRadius: 1,
              ),
            ],
          ),
          child: HubIcon(icon, size: 36),
        ),
      ),
    );
  }
}
