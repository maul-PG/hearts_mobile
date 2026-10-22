import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import 'bundle_checkout_sheet.dart';
import 'checkout_sheet.dart';
import 'product_detail_screen.dart';

class CartSheet extends StatefulWidget {
  const CartSheet({super.key, this.embedded = false});

  /// When true the sheet renders without the bottom-sheet chrome (fixed
  /// height, rounded top, close button) so it can be embedded in a page.
  final bool embedded;

  @override
  State<CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<CartSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartWishlistProvider>().syncCartWithServer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartWishlistProvider>();
    final catalog = context.watch<CatalogProvider>();
    final cartItems = cartProvider.cart;
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Indikator sinkronisasi (header sudah ada di AppBar halaman)
            if (cartProvider.isSyncing)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: AppColors.secondary,
                ),
              )
            else
              const SizedBox.shrink(),
            if (!widget.embedded)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // FR-58: Bundle & Save Promotion Banner if cart has 2+ items from same seller
        () {
          final sellerGroups = cartProvider.getCartGroupedBySeller();
          final bundleCandidates = sellerGroups.entries
              .where((e) => e.value.length >= 2)
              .toList();
          if (bundleCandidates.isEmpty) return const SizedBox.shrink();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tertiary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.tertiary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 16,
                          color: AppColors.tertiary,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'BUNDLE & SAVE TERSEDIA!',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: AppColors.tertiary,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.tertiary,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: const Text(
                            'HEMAT 10%',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppColors.neutral,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Gabung pesanan dari penjual yang sama: nikmati 1x ongkir tunggal dan diskon otomatis 10%.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.primary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: bundleCandidates.map((entry) {
                        final items = entry.value;
                        final sellerUsername =
                            items.first['seller']?['username'] ?? 'seller';
                        return OutlinedButton.icon(
                          key: Key('btn_bundle_${entry.key}'),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.tertiary),
                            foregroundColor: AppColors.tertiary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => BundleCheckoutSheet(
                                items: items,
                                sellerUsername: sellerUsername,
                              ),
                            );
                          },
                          icon: const Icon(Icons.bolt, size: 14),
                          label: Text(
                            'Beli Borongan @$sellerUsername (${items.length} item)',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          );
        }(),

        if (cartItems.isEmpty)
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
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      size: 30,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Keranjang Belanja Kosong',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pilih busana preloved dari katalog untuk ditambahkan.',
                    style: TextStyle(fontSize: 12, color: AppColors.secondary),
                  ),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: cartItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = cartItems[index];
                final String id = item['id'] ?? '';
                final String title = item['title'] ?? 'Preloved Item';
                final String imageUrl = ApiConstants.resolveImageUrl(
                  item['imageUrl'],
                );
                final double priceIdr =
                    (item['priceIdr'] as num?)?.toDouble() ?? 0.0;
                final String status = item['status'] ?? 'AVAILABLE';
                final bool isAvailable = status == 'AVAILABLE';

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isAvailable ? AppColors.surface : AppColors.muted,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isAvailable
                          ? AppColors.border
                          : AppColors.tertiary.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailScreen(product: item),
                            ),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    width: 64,
                                    height: 64,
                                    color: AppColors.border,
                                    child: const Icon(
                                      Icons.broken_image,
                                      size: 24,
                                    ),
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
                                      style: const TextStyle(
                                        fontSize: 13,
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
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'monospace',
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    if (!isAvailable)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.tertiary,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.sm,
                                          ),
                                        ),
                                        child: Text(
                                          status == 'IN_ESCROW'
                                              ? 'IN ESCROW (PROSES CHECKOUT LAIN)'
                                              : 'SOLD OUT',
                                          style: const TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.neutral,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: AppColors.secondary,
                        ),
                        onPressed: () => cartProvider.removeFromCart(id),
                      ),
                      if (isAvailable)
                        ElevatedButton(
                          key: Key('btn_cart_buy_$index'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(60, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => CheckoutSheet(product: item),
                            );
                          },
                          child: const Text(
                            'Beli',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),

        if (cartItems.isNotEmpty) ...[
          const Divider(color: AppColors.border),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total:',
                style: TextStyle(fontSize: 13, color: AppColors.secondary),
              ),
              Text(
                CurrencyConverter.format(
                  cartProvider.cartTotalIdr,
                  currency: currency,
                  fxRates: fxRates,
                ),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ],
    );

    if (widget.embedded) {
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
