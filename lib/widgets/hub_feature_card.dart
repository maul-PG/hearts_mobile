import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'hub_icons.dart';

/// Card fitur Thrift Hub dengan ikon kustom bergaya preloved.
///
/// Ikon digambar besar tanpa kotak berisi supaya ikon kustom menjadi elemen
/// utama, dengan label ringkas di bawahnya.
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HubIcon(icon, size: 34),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
