import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/app_ui.dart';
import '../../widgets/hub_feature_card.dart';
import '../../widgets/hub_icons.dart';
import '../catalog/product_detail_screen.dart';
import 'hub_feature_pages.dart';

/// Beranda Thrift Hub — landing page yang更像 "etalase" aplikasi.
///
/// Dulu berisi tab Peta/Shake/AI Stylist/Thrift Catch, kini 4 fitur
/// tersebut dipindah ke Explore sebagai card dan halaman terpisah.
class HubScreen extends StatelessWidget {
  const HubScreen({super.key});

  static const List<String> _categories = [
    'All',
    'Tops',
    'Outerwear',
    'Pants',
    'Footwear',
    'Archive',
  ];

  static final List<_HubFeature> _features = [
    _HubFeature(
      icon: HubIconKind.compass,
      title: 'Peta',
      subtitle: 'Penjual terdekat',
      builder: (_) => const LbsMapPage(),
    ),
    _HubFeature(
      icon: HubIconKind.shake,
      title: 'Shake',
      subtitle: 'Putar roda rahasia',
      builder: (_) => const ShakeRoulettePage(),
    ),
    _HubFeature(
      icon: HubIconKind.hanger,
      title: 'AI Stylist',
      subtitle: 'Padu-padan pilihan',
      builder: (_) => const AiStylistPage(),
    ),
    _HubFeature(
      icon: HubIconKind.gem,
      title: 'Thrift Catch',
      subtitle: 'Buka mystery vault',
      builder: (_) => const ThriftCatchPage(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final products = catalog.products;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarTitle('Thrift Hub'),
      ),
      body: RefreshIndicator(
        onRefresh: () => catalog.loadCatalog(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: const _HubHeroBanner(),
              ),

              // Pintasan fitur
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 22, 16, 0),
                child: Text(
                  'Fitur Unik',
                  style: TextStyle(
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

              // Koleksi terbaru
              if (products.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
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
                      Text(
                        '${products.length} item',
                        style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 196,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: products.length > 6 ? 6 : products.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      return _HubProductCard(product: products[index]);
                    },
                  ),
                ),
              ],

              // Kategori
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Text(
                  'Kategori Pilihan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    fontFamily: 'PlayfairDisplay',
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final isSelected = catalog.selectedCategory == category;
                    return ChoiceChip(
                      label: Text(category),
                      selected: isSelected,
                      onSelected: (_) => catalog.setCategory(category),
                    );
                  },
                ),
              ),

              // Produk terlaris
              if (products.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Text(
                    'Produk Terlaris',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      fontFamily: 'PlayfairDisplay',
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  physics: const NeverScrollableScrollPhysics(),
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.62,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: products.length > 4 ? 4 : products.length,
                  itemBuilder: (context, index) {
                    return _HubProductCard(product: products[index]);
                  },
                ),
              ],

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hero banner gelap — identitas visual Thrift Hub.
class _HubHeroBanner extends StatelessWidget {
  const _HubHeroBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Stack(
        children: [
          // Ornamen garis melingkar
          Positioned(
            right: -34,
            top: -34,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.neutral.withValues(alpha: 0.10), width: 18),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const HubIcon(HubIconKind.compass, size: 22, color: AppColors.neutral),
                  const SizedBox(width: 8),
                  const Text(
                    'THRIFT HUB',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.4,
                      color: AppColors.neutral,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Busana Preloved,\nCerita Lama.',
                style: TextStyle(
                  fontSize: 24,
                  height: 1.2,
                  fontWeight: FontWeight.w400,
                  fontFamily: 'PlayfairDisplay',
                  color: AppColors.neutral,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Temukan RLTH, vintage, dan archive dari seller terverifikasi di sekitarmu.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppColors.neutral.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: const Text(
                      'Mulai Belanja',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: AppColors.neutral.withValues(alpha: 0.35)),
                    ),
                    child: const Text(
                      'Cari Archive',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.neutral,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kartu produk ringkas untuk Thrift Hub.
class _HubProductCard extends StatelessWidget {
  const _HubProductCard({required this.product});

  final Map<String, dynamic> product;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final String title = product['title'] ?? 'Preloved Item';
    final String condition = product['conditionRating'] ?? '';
    final double priceIdr = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final String imageUrl = ApiConstants.resolveImageUrl(product['imageUrl']);
    final String status = (product['status'] ?? 'AVAILABLE').toString().toUpperCase();
    final bool isSold = status == 'SOLD' || status == 'IN_ESCROW';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
        );
      },
      child: Container(
        width: 140,
        decoration: BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: isSold ? AppColors.tertiary.withValues(alpha: 0.4) : AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                width: double.infinity,
                height: 104,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  width: double.infinity,
                  height: 104,
                  color: AppColors.surface,
                  child: const Icon(Icons.broken_image, size: 28),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    condition,
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: AppColors.secondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    CurrencyConverter.format(
                      priceIdr,
                      currency: catalog.selectedCurrency,
                      fxRates: catalog.fxRates,
                    ),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
