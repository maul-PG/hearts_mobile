import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/app_ui.dart';
import '../catalog/product_detail_screen.dart';
import 'ai_stylist_view.dart';
import 'lbs_map_view.dart';
import 'mini_game_view.dart';
import 'shake_roulette_view.dart';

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
      ),
      body: Column(
        children: [
          // Hero Section: Koleksi Preloved Terbaru
          const _HubHeroSection(),
          const SizedBox(height: 16),

          // TabBar
          TabBar(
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
          const SizedBox(height: 8),

          // TabBarView
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                Subtab1LbsMap(),
                Subtab2ShakeRoulette(),
                Subtab3AiStylist(),
                Subtab4MiniGame(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Hero section di Thrift Hub — menampilkan koleksi preloved terbaru
/// agar layar tidak kosong saat pertama kali dibuka.
class _HubHeroSection extends StatelessWidget {
  const _HubHeroSection();

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final products = catalog.products;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Koleksi Terbaru',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  fontFamily: 'PlayfairDisplay',
                  color: AppColors.primary,
                ),
              ),
              if (products.isNotEmpty)
                TextButton(
                  onPressed: () {},
                  child: const Text('Lihat Semua', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                ),
            ],
          ),
        ),
        if (products.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                'Koleksi akan muncul di sini setelah katalog dimuat.',
                style: TextStyle(fontSize: 12, color: AppColors.secondary),
              ),
            ),
          )
        else
          SizedBox(
            height: 200,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: products.length > 4 ? 4 : products.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final p = products[index];
                final String title = p['title'] ?? 'Preloved Item';
                final double priceIdr = (p['priceIdr'] as num?)?.toDouble() ?? 0.0;
                final String imageUrl = ApiConstants.resolveImageUrl(p['imageUrl']);
                final String condition = p['conditionRating'] ?? '';

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                    );
                  },
                  child: Container(
                    width: 150,
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            width: double.infinity,
                            height: 120,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Container(
                              width: double.infinity,
                              height: 120,
                              color: AppColors.surface,
                              child: const Icon(Icons.broken_image, size: 30),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                condition,
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                title,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                CurrencyConverter.format(priceIdr, currency: catalog.selectedCurrency, fxRates: catalog.fxRates),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
