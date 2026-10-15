import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'subtab1_lbs_map.dart';
import 'subtab2_shake_roulette.dart';
import 'subtab3_ai_stylist.dart';
import 'subtab4_mini_game.dart';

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
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('THRIFT HUB', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 2)),
            Text('Sensor Hardware, LBS Map, AI Stylist, & Mini-Game', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.secondary,
          indicatorColor: AppColors.primary,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          tabs: const [
            Tab(text: 'LBS Radar'),
            Tab(text: 'Shake Roulette'),
            Tab(text: 'AI Stylist'),
            Tab(text: 'Thrift Catch'),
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
