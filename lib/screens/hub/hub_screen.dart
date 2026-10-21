import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/app_ui.dart';
import '../../widgets/hub_icons.dart';
import '../catalog/product_detail_screen.dart';

/// Beranda Thrift Hub — landing page yang更像 "etalase" aplikasi.
///
/// Dulu berisi tab Peta/Shake/AI Stylist/Thrift Catch, kini 4 fitur
/// tersebut dipindah ke Explore sebagai card dan halaman terpisah.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  final ScrollController _scrollController = ScrollController();

  /// Anchor section "Koleksi Terbaru" untuk tombol CTA hero banner.
  final GlobalKey _collectionKey = GlobalKey();

  /// Anchor section "Kategori Pilihan" sebagai fallback scroll.
  final GlobalKey _categoryKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Scroll halus ke section koleksi terbaru.
  void _scrollToCollection() {
    final target = _collectionKey.currentContext ?? _categoryKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0.02,
    );
  }

  /// CTA "Cari Archive": set filter kategori Archive lalu scroll ke koleksi.
  Future<void> _browseArchive() async {
    final catalog = context.read<CatalogProvider>();
    catalog.setCategory('Archive');

    // Tunggu katalog selesai dimuat ulang agar section terbaru ter-render.
    while (mounted && catalog.isLoading) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _scrollToCollection();
  }

  static const List<String> _categories = [
    'All',
    'Tops',
    'Outerwear',
    'Pants',
    'Footwear',
    'Archive',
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
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _HubHeroBanner(
                  onBrowse: _scrollToCollection,
                  onArchive: _browseArchive,
                ),
              ),

              // Koleksi terbaru
              if (products.isNotEmpty) ...[
                Padding(
                  key: _collectionKey,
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
              Padding(
                key: _categoryKey,
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: const Text(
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
///
/// Dua CTA di bawahnya fungsional: [onBrowse] menggulir ke Koleksi Terbaru,
/// [onArchive] memfilter katalog ke kategori Archive lalu menggulir ke sana.
class _HubHeroBanner extends StatelessWidget {
  const _HubHeroBanner({required this.onBrowse, required this.onArchive});

  final VoidCallback onBrowse;
  final Future<void> Function() onArchive;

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
                  _HeroCta(
                    key: const Key('btn_hub_browse'),
                    label: 'Mulai Belanja',
                    filled: true,
                    onTap: onBrowse,
                  ),
                  const SizedBox(width: 10),
                  _HeroCta(
                    key: const Key('btn_hub_archive'),
                    label: 'Cari Archive',
                    filled: false,
                    onTap: () => onArchive(),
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

/// Tombol pill CTA di hero banner Thrift Hub.
class _HeroCta extends StatelessWidget {
  const _HeroCta({
    super.key,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? AppColors.neutral : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.full),
        side: filled
            ? BorderSide.none
            : BorderSide(color: AppColors.neutral.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: filled ? FontWeight.w700 : FontWeight.w600,
              color: filled ? AppColors.primary : AppColors.neutral,
            ),
          ),
        ),
      ),
    );
  }
}
