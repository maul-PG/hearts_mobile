import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/api_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/currency_converter.dart';
import '../core/utils/map_utils.dart';
import '../providers/cart_wishlist_provider.dart';
import '../providers/catalog_provider.dart';
import '../screens/catalog/product_detail_screen.dart';

const double _kCardAspectRatio = 0.58;
const int _kImageCacheWidth = 420;

const SliverGridDelegate _sliverGridDelegate =
    SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      childAspectRatio: _kCardAspectRatio,
      crossAxisSpacing: 0,
      mainAxisSpacing: 0,
    );

/// Grid katalog preloved yang dipakai bersama di Home dan halaman hasil
/// pencarian.
///
/// Produk disusun rapat dengan garis tipis sebagai pemisah sehingga katalog
/// terlihat sebagai satu blok grid yang nyambung, sementara tiap produk tetap
/// terpisah jelas. Gambar produk diberi padding dan sudut membulat agar tetap
/// utuh di dalam card.
class PrelovedProductGrid extends StatelessWidget {
  const PrelovedProductGrid({
    super.key,
    required this.products,
    this.padding = EdgeInsets.zero,
  });

  final List<Map<String, dynamic>> products;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cartWishlist = context.watch<CartWishlistProvider>();
    final catalog = context.watch<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    return ColoredBox(
      color: AppColors.neutral,
      child: GridView.builder(
        padding: padding,
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: _sliverGridDelegate,
        itemCount: products.length,
        itemBuilder: (context, index) {
          final product = products[index];
          return _PrelovedProductCard(
            product: product,
            index: index,
            currency: currency,
            fxRates: fxRates,
            isWishlisted: cartWishlist.isWishlisted(product['id'] ?? ''),
            onToggleWishlist: () => cartWishlist.toggleWishlist(product),
          );
        },
      ),
    );
  }
}

/// Versi sliver dari [PrelovedProductGrid] agar Home dapat membangun card
/// secara lazy sesuai area yang terlihat.
class PrelovedProductSliverGrid extends StatelessWidget {
  const PrelovedProductSliverGrid({
    super.key,
    required this.products,
    this.padding = EdgeInsets.zero,
  });

  final List<Map<String, dynamic>> products;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cartWishlist = context.watch<CartWishlistProvider>();
    final catalog = context.watch<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    return DecoratedSliver(
      decoration: const BoxDecoration(color: AppColors.neutral),
      sliver: SliverPadding(
        padding: padding,
        sliver: SliverGrid(
          gridDelegate: _sliverGridDelegate,
          delegate: SliverChildBuilderDelegate((context, index) {
            final product = products[index];
            return _PrelovedProductCard(
              product: product,
              index: index,
              currency: currency,
              fxRates: fxRates,
              isWishlisted: cartWishlist.isWishlisted(product['id'] ?? ''),
              onToggleWishlist: () => cartWishlist.toggleWishlist(product),
            );
          }, childCount: products.length),
        ),
      ),
    );
  }
}

class _PrelovedProductCard extends StatelessWidget {
  const _PrelovedProductCard({
    required this.product,
    required this.index,
    required this.currency,
    required this.fxRates,
    required this.isWishlisted,
    required this.onToggleWishlist,
  });

  final Map<String, dynamic> product;
  final int index;
  final String currency;
  final Map<String, dynamic>? fxRates;
  final bool isWishlisted;
  final VoidCallback onToggleWishlist;

  @override
  Widget build(BuildContext context) {
    final String title = product['title'] ?? '';
    final double priceIdr = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final String imageUrl = ApiConstants.resolveImageUrl(product['imageUrl']);
    final String condition = product['conditionRating'] ?? '';
    final double? distanceKm = (product['distanceKm'] as num?)?.toDouble();
    final Map<String, dynamic>? seller = asStringMapOrNull(product['seller']);
    final bool isSellerVerified = seller?['isKycVerified'] == true;
    final String status = (product['status'] ?? 'AVAILABLE')
        .toString()
        .toUpperCase();
    final bool isSold = status == 'SOLD' || status == 'IN_ESCROW';

    return RepaintBoundary(
      child: GestureDetector(
        key: Key('product_card_$index'),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetailScreen(product: product),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.neutral,
            border: Border.all(color: AppColors.border, width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: AppColors.neutral,
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.contain,
                          memCacheWidth: _kImageCacheWidth,
                          fadeInDuration: const Duration(milliseconds: 150),
                          errorWidget: (_, _, _) =>
                              const Center(child: Icon(Icons.broken_image)),
                        ),
                      ),
                    ),
                    if (isSold)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black54,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.tertiary,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                status == 'IN_ESCROW'
                                    ? 'SEDANG DIBELI'
                                    : 'TERJUAL',
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: onToggleWishlist,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppColors.neutral.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isWishlisted
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 15,
                            color: isWishlisted
                                ? AppColors.tertiary
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                    if (distanceKm != null)
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            '${distanceKm.toStringAsFixed(1)} km',
                            style: const TextStyle(
                              fontSize: 9,
                              color: AppColors.neutral,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    if (isSellerVerified)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neutral.withValues(alpha: 0.9),
                            border: Border.all(
                              color: const Color(0xFF1D9BF0)
                                  .withValues(alpha: 0.4),
                              width: 0.8,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 10,
                                color: Color(0xFF1D9BF0),
                              ),
                              SizedBox(width: 3),
                              Text(
                                'VERIFIED',
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1D9BF0),
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            condition,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isSellerVerified)
                          const Tooltip(
                            message: 'Verified Seller',
                            child: Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: Color(0xFF1D9BF0),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      CurrencyConverter.format(
                        priceIdr,
                        currency: currency,
                        fxRates: fxRates,
                      ),
                      style: AppTypography.price,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
