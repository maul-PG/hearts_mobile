import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class Tab1ExplorePlaceholder extends StatelessWidget {
  const Tab1ExplorePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('EXPLORE ARCHIVE'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.favorite_border_rounded),
            onPressed: () {},
          ),
        ],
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
                child: const Icon(Icons.storefront_outlined, size: 36, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Explore Preloved Archive',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'serif',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Katalog C2C, Filter Kategori & Ukuran, Carousel Timed Drops 4 Zona Waktu, dan Konversi 4 Mata Uang akan diaktifkan di Milestone 4.',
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
