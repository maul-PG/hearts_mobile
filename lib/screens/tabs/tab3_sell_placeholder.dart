import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class Tab3SellPlaceholder extends StatelessWidget {
  const Tab3SellPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('JUAL BARANG PRELOVED'),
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
                child: const Icon(Icons.add_box_outlined, size: 36, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Listing & Garment Passport',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'serif',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Unggah foto terkompresi, deskripsi otomatis AI Gemini, penjadwalan Timed Drop 4 Zona Waktu, dan cetak Genesis Block #0 akan diaktifkan di Milestone 4.',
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
