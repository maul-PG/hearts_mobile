import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class Tab2HubPlaceholder extends StatelessWidget {
  const Tab2HubPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('THRIFT HUB'),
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
                child: const Icon(Icons.radar_outlined, size: 36, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Thrift Innovation Hub',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'serif',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '4 Sub-Tab Inovasi: LBS Radar & Safe COD Map, Shake-to-Thrift Roulette (Sensor), AI Stylist Chatbot, dan Mini-Game Thrift Catch akan diaktifkan di Milestone 5.',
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
