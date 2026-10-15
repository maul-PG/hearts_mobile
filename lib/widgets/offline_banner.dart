import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../providers/connectivity_provider.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isOffline = context.watch<ConnectivityProvider>().isOffline;

    return AnimatedCrossFade(
      firstChild: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: const BoxDecoration(
          color: AppColors.muted,
          border: Border(
            bottom: BorderSide(color: AppColors.tertiary, width: 2),
          ),
        ),
        child: const Row(
          children: [
            Icon(Icons.wifi_off_rounded, size: 16, color: AppColors.tertiary),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Mode Offline — Menampilkan data lokal dari Hive',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
      secondChild: const SizedBox.shrink(),
      crossFadeState:
          isOffline ? CrossFadeState.showFirst : CrossFadeState.showSecond,
      duration: const Duration(milliseconds: 300),
    );
  }
}
