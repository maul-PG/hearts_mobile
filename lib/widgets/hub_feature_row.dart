import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../screens/hub/hub_feature_pages.dart';
import 'hub_feature_card.dart';
import 'hub_icons.dart';

/// Baris fitur unik Thrift Hub (Peta, Shake, AI Stylist, Thrift Catch).
///
/// Empat fitur ditata dalam kolom sama besar supaya tidak ada kartu yang
/// terpotong di tepi layar, dan tanpa teks penjelasan.
class HubFeatureRow extends StatelessWidget {
  const HubFeatureRow({super.key, this.title = 'Fitur Unik'});

  final String title;

  static const List<_HubFeature> _features = [
    _HubFeature(
      icon: HubIconKind.compass,
      title: 'Peta',
      builder: _buildLbsMap,
    ),
    _HubFeature(
      icon: HubIconKind.shake,
      title: 'Shake',
      builder: _buildShakeRoulette,
    ),
    _HubFeature(
      icon: HubIconKind.hanger,
      title: 'AI Stylist',
      builder: _buildAiStylist,
    ),
    _HubFeature(
      icon: HubIconKind.gem,
      title: 'Thrift Catch',
      builder: _buildThriftCatch,
    ),
  ];

  static Widget _buildLbsMap(BuildContext context) => const LbsMapPage();
  static Widget _buildShakeRoulette(BuildContext context) => const ShakeRoulettePage();
  static Widget _buildAiStylist(BuildContext context) => const AiStylistPage();
  static Widget _buildThriftCatch(BuildContext context) => const ThriftCatchPage();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              fontFamily: 'PlayfairDisplay',
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < _features.length; index++) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: HubFeatureCard(
                    icon: _features[index].icon,
                    title: _features[index].title,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: _features[index].builder),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Deskripsi satu fitur Thrift Hub.
class _HubFeature {
  const _HubFeature({
    required this.icon,
    required this.title,
    required this.builder,
  });

  final HubIconKind icon;
  final String title;
  final WidgetBuilder builder;
}
