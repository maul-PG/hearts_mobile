import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/app_ui.dart';
import 'lbs_map_view.dart';
import 'shake_roulette_view.dart';
import 'ai_stylist_view.dart';
import 'mini_game_view.dart';

class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarTitle('Thrift Hub'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.secondary,
          indicatorColor: AppColors.primary,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
          tabs: [
            Tab(
              icon: const Icon(Icons.map_outlined, size: 20),
              text: 'Peta',
            ),
            Tab(
              icon: const Icon(Icons.vibration_rounded, size: 20),
              text: 'Shake',
            ),
            Tab(
              icon: const Icon(Icons.auto_awesome_rounded, size: 20),
              text: 'AI Stylist',
            ),
            Tab(
              icon: const Icon(Icons.games_outlined, size: 20),
              text: 'Thrift Catch',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          Subtab1LbsMap(),
          Subtab2ShakeRoulette(),
          Subtab3AiStylist(),
          Subtab4MiniGame(),
        ],
      ),
    );
  }
}
