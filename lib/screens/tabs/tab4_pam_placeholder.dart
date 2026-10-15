import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class Tab4PamPlaceholder extends StatelessWidget {
  const Tab4PamPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SARAN & KESAN PAM'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(Icons.rate_review_outlined, size: 36, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Evaluasi Mata Kuliah PAM',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'serif',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Formulir Saran & Kesan PAM, penyimpanan lokal offline Hive, dan sinkronisasi Last-Write-Wins ke PostgreSQL akan diaktifkan di Milestone 5.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.secondary, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
