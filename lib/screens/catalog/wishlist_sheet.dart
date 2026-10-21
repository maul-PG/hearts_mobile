import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import 'product_detail_screen.dart';

class WishlistSheet extends StatelessWidget {
  const WishlistSheet({super.key, this.embedded = false});

  /// When true the sheet renders without the bottom-sheet chrome so it can
  /// be embedded inside the "Pesanan" section.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final cartWishlist = context.watch<CartWishlistProvider>();
    final catalog = context.watch<CatalogProvider>();
    final wishlistItems = cartWishlist.wishlist;
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(Icons.favorite_rounded, size: 20, color: AppColors.tertiary),
                  const SizedBox(width: 8),
                  const Flexible(
                    child: Text(
                      'Daftar Keinginan',
                      style: TextStyle(fontSize: 15, color: AppColors.primary, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '${wishlistItems.length}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            if (!embedded)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
          ],
        ),
          const SizedBox(height: 4),
          const Text(
            'Barang preloved impian Anda.',
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
          const SizedBox(height: 16),

          // Content
          if (wishlistItems.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(Icons.favorite_border_rounded, size: 30, color: AppColors.secondary),
                    ),
                    const SizedBox(height: 12),
                    const Text('Daftar Keinginan Kosong', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    const Text(
                      'Tekan ikon hati pada produk untuk menyimpannya.',
                      style: TextStyle(fontSize: 12, color: AppColors.secondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: wishlistItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = wishlistItems[index];
                  final String id = item['id'] ?? '';
                  final String title = item['title'] ?? 'Preloved Item';
                  final String imageUrl = ApiConstants.resolveImageUrl(item['imageUrl']);
                  final double priceIdr = (item['priceIdr'] as num?)?.toDouble() ?? 0.0;
                  final String status = item['status'] ?? 'AVAILABLE';
                  final bool isAvailable = status == 'AVAILABLE';
                  final bool inCart = cartWishlist.isInCart(id);

                  return InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProductDetailScreen(product: item),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isAvailable ? AppColors.surface : AppColors.muted,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: isAvailable ? AppColors.border : AppColors.tertiary.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: CachedNetworkImage(
                              imageUrl: imageUrl,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                width: 64,
                                height: 64,
                                color: AppColors.border,
                                child: const Icon(Icons.broken_image, size: 24),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                    color: AppColors.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                if (!isAvailable)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.tertiary,
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                    ),
                                    child: Text(
                                      status == 'IN_ESCROW' ? 'SEDANG DIPROSES' : 'TERJUAL',
                                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral),
                                    ),
                                  )
                                else if (inCart)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    child: const Text(
                                      'DI KERANJANG',
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.secondary),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key('btn_wishlist_remove_$index'),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.secondary),
                            tooltip: 'Hapus dari Wishlist',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                            padding: EdgeInsets.zero,
                            onPressed: () => cartWishlist.toggleWishlist(item),
                          ),
                          if (isAvailable)
                            IconButton(
                              key: Key('btn_wishlist_add_$index'),
                              icon: Icon(
                                inCart ? Icons.check_rounded : Icons.add_shopping_cart_outlined,
                                size: 18,
                                color: inCart ? AppColors.secondary : AppColors.neutral,
                              ),
                              tooltip: inCart ? 'Sudah ada di keranjang' : 'Tambah ke Keranjang',
                              style: IconButton.styleFrom(
                                backgroundColor: inCart ? AppColors.surface : AppColors.primary,
                                foregroundColor: inCart ? AppColors.secondary : AppColors.neutral,
                                disabledBackgroundColor: AppColors.surface,
                                minimumSize: const Size(36, 36),
                                padding: EdgeInsets.zero,
                                side: inCart ? const BorderSide(color: AppColors.border) : null,
                              ),
                              onPressed: inCart
                                  ? null
                                  : () async {
                                      await cartWishlist.addToCart(item);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('"$title" telah dimasukkan ke keranjang belanja.'),
                                            duration: const Duration(seconds: 2),
                                          ),
                                        );
                                      }
                                    },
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

    if (embedded) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: body,
      );
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: body,
    );
  }
}
