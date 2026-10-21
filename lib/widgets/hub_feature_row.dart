import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../screens/hub/hub_feature_pages.dart';
import 'hub_feature_card.dart';
import 'hub_icons.dart';

/// Baris horizontal "Fitur Unik" — pintasan ke 4 fitur specially Thrift Hub.
///
/// Dipakai di Explore (di bawah Timed Drops) sebagai cara cepat mencapai
/// Peta, Shake, AI Stylist, dan Thrift Catch.
class HubFeatureRow extends StatelessWidget {
  const HubFeatureRow({super.key, this.title = 'Fitur Unik'});

  final String title;

  static const List<_HubFeature> _features = [
    _HubFeature(
      icon: HubIconKind.compass,
      title: 'Peta',
      subtitle: 'Penjual terdekat',
      builder: _buildLbsMap,
    ),
    _HubFeature(
      icon: HubIconKind.shake,
      title: 'Shake',
      subtitle: 'Putar roda rahasia',
      builder: _buildShakeRoulette,
    ),
    _HubFeature(
      icon: HubIconKind.hanger,
      title: 'AI Stylist',
      subtitle: 'Padu-padan pilihan',
      builder: _buildAiStylist,
    ),
    _HubFeature(
      icon: HubIconKind.gem,
      title: 'Thrift Catch',
      subtitle: 'Buka mystery vault',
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
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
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
        SizedBox(
          height: 138,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            scrollDirection: Axis.horizontal,
            itemCount: _features.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final feature = _features[index];
              return HubFeatureCard(
                icon: feature.icon,
                title: feature.title,
                subtitle: feature.subtitle,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: feature.builder),
                  );
                },
              );
            },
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
    required this.subtitle,
    required this.builder,
  });

  final HubIconKind icon;
  final String title;
  final String subtitle;
  final WidgetBuilder builder;
}
