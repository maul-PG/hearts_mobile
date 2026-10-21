import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/app_ui.dart';
import 'ai_stylist_view.dart';
import 'lbs_map_view.dart';
import 'mini_game_view.dart';
import 'shake_roulette_view.dart';

/// Halaman Peta — cari penjual preloved terdekat lewat LBS.
class LbsMapPage extends StatelessWidget {
  const LbsMapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const AppBarTitle('Peta Penjual')),
      body: const Subtab1LbsMap(),
    );
  }
}

/// Halaman Shake Roulette — putar roda-archae keberuntungan.
class ShakeRoulettePage extends StatelessWidget {
  const ShakeRoulettePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const AppBarTitle('Shake Roulette')),
      body: const Subtab2ShakeRoulette(),
    );
  }
}

/// Halaman AI Stylist — rekomendasi padu-padan dari katalog.
class AiStylistPage extends StatelessWidget {
  const AiStylistPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const AppBarTitle('AI Stylist')),
      body: const Subtab3AiStylist(),
    );
  }
}

/// Halaman Thrift Catch — Mystery Vault untuk voucher & badge.
class ThriftCatchPage extends StatelessWidget {
  const ThriftCatchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const AppBarTitle('Thrift Catch')),
      body: const Subtab4MiniGame(),
    );
  }
}
