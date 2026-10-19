import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/notification_provider.dart';
import '../chat/conversation_list_screen.dart';
import 'cart_sheet.dart';
import 'wishlist_sheet.dart';
import 'cross_border_sheet.dart';
import 'notification_center_screen.dart';
import 'product_detail_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _searchController = TextEditingController();
  Timer? _countdownTicker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().loadConversations();
    });
    // 1-second countdown ticker for Timed Drops
    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _countdownTicker?.cancel();
    super.dispose();
  }

  void _showFilterSheet() {
    final catalog = context.read<CatalogProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: AppColors.neutral,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('FILTER & URUTKAN', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif')),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Kategori:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: ['All', 'Tops', 'Outerwear', 'Pants', 'Footwear', 'Archive'].map((cat) {
                  final isSelected = catalog.selectedCategory == cat;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: isSelected,
                    onSelected: (_) {
                      catalog.setCategory(cat);
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text('Ukuran:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: ['All', 'S', 'M', 'L', 'XL'].map((s) {
                  final isSelected = catalog.selectedSize == s;
                  return ChoiceChip(
                    label: Text(s),
                    selected: isSelected,
                    onSelected: (_) {
                      catalog.setSize(s);
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text('Urutkan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  {'label': 'Terbaru', 'value': 'latest'},
                  {'label': 'Termurah', 'value': 'cheapest'},
                  {'label': 'Terdekat (LBS)', 'value': 'nearest'},
                ].map((item) {
                  final isSelected = catalog.selectedSort == item['value'];
                  return ChoiceChip(
                    label: Text(item['label']!),
                    selected: isSelected,
                    onSelected: (_) {
                      catalog.setSort(item['value']!);
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final cartWishlist = context.watch<CartWishlistProvider>();
    final products = catalog.products;
    final timedDrops = catalog.timedDropProducts;
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;
    final searchHistory = HiveService.getSearchHistory();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('HEARTS COLLECTIVE', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 2)),
            Text('Curated Preloved & Digital Garment Passport', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
          ],
        ),
        actions: [
          // Currency Selector Dropdown (FR-20)
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currency,
              dropdownColor: AppColors.neutral,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
              items: ['IDR', 'USD', 'GBP', 'EUR'].map((c) {
                return DropdownMenuItem(value: c, child: Text(c));
              }).toList(),
              onChanged: (val) {
                if (val != null) catalog.setCurrency(val);
              },
            ),
          ),

          // Cross-Border Calculator Icon (FR-22)
          IconButton(
            tooltip: 'Kalkulator Lintas Negara',
            icon: const Icon(Icons.currency_exchange_rounded, size: 20),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const CrossBorderSheet(),
              );
            },
          ),

          // Notification Center Icon with Badge (FR-69)
          Consumer<NotificationProvider>(
            builder: (context, notif, _) {
              final unread = notif.unreadCount;
              return IconButton(
                key: const Key('btn_notification_center_header'),
                tooltip: 'Pusat Notifikasi',
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  backgroundColor: AppColors.tertiary,
                  child: const Icon(Icons.notifications_outlined, size: 22),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationCenterScreen(),
                    ),
                  );
                },
              );
            },
          ),

          // C2C Chat Inbox Icon with Badge (FR-46)
          Consumer<ChatProvider>(
            builder: (context, chat, _) {
              final unread = chat.totalUnreadCount;
              return IconButton(
                key: const Key('btn_chat_inbox_header'),
                tooltip: 'Pesan & Negosiasi',
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  backgroundColor: AppColors.primary,
                  child: const Icon(Icons.chat_bubble_outline_rounded, size: 21),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ConversationListScreen(),
                    ),
                  );
                },
              );
            },
          ),

          // Wishlist Icon with Badge (FR-07)
          IconButton(
            key: const Key('btn_wishlist_header'),
            tooltip: 'Daftar Keinginan',
            icon: Badge(
              isLabelVisible: cartWishlist.wishlistCount > 0,
              label: Text('${cartWishlist.wishlistCount}'),
              backgroundColor: AppColors.tertiary,
              child: const Icon(Icons.favorite_outline_rounded, size: 22),
            ),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const WishlistSheet(),
              );
            },
          ),

          // Cart Icon with Badge (FR-06)
          IconButton(
            key: const Key('btn_cart_header'),
            tooltip: 'Keranjang Offline Hive',
            icon: Badge(
              isLabelVisible: cartWishlist.cartCount > 0,
              label: Text('${cartWishlist.cartCount}'),
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.shopping_bag_outlined, size: 22),
            ),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const CartSheet(),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => catalog.loadCatalog(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Search Bar & Filter (FR-12, FR-13)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('input_search_catalog'),
                        controller: _searchController,
                        onChanged: (val) => catalog.onSearchChanged(val),
                        decoration: InputDecoration(
                          hintText: 'Cari baju, outerwear, archive, atau brand...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.secondary),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    catalog.onSearchChanged('');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: AppColors.neutral,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.tune_rounded, size: 20, color: AppColors.primary),
                        onPressed: _showFilterSheet,
                      ),
                    ),
                  ],
                ),
              ),

              // Search History Chips (from Hive)
              if (searchHistory.isNotEmpty && _searchController.text.isEmpty)
                Container(
                  height: 32,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: searchHistory.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (ctx, i) {
                      final term = searchHistory[i];
                      return ActionChip(
                        backgroundColor: AppColors.neutral,
                        label: Text(term, style: const TextStyle(fontSize: 11)),
                        onPressed: () {
                          _searchController.text = term;
                          catalog.selectSearchHistory(term);
                        },
                      );
                    },
                  ),
                ),

              // 2. Carousel "Exclusive Timed Vintage Drop" (FR-16, FR-21, FR-35)
              if (timedDrops.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.tertiary,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Text('LIVE DROPS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.neutral, letterSpacing: 1)),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Exclusive Timed Drops (4 Zona Waktu)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'serif'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 195,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: timedDrops.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final item = timedDrops[index];
                      final DateTime? dropTime = item['dropTimeUtc'] != null
                          ? DateTime.parse(item['dropTimeUtc'].toString())
                          : null;

                      final bool isLocked = dropTime != null &&
                          catalog.currentServerTimeUtc.isBefore(dropTime);

                      final timeDiff = dropTime != null
                          ? dropTime.difference(catalog.currentServerTimeUtc)
                          : Duration.zero;

                      final String itemStatus = (item['status'] ?? 'AVAILABLE').toString().toUpperCase();
                      final bool itemIsSold = itemStatus == 'SOLD' || itemStatus == 'IN_ESCROW';

                      final countdownStr = isLocked
                          ? '${timeDiff.inHours.toString().padLeft(2, '0')}h : ${(timeDiff.inMinutes % 60).toString().padLeft(2, '0')}m : ${(timeDiff.inSeconds % 60).toString().padLeft(2, '0')}s'
                          : (itemIsSold ? (itemStatus == 'IN_ESCROW' ? 'SEDANG DIBELI' : 'TERJUAL') : 'Rilis Sekarang!');

                      final tzMap = dropTime != null ? TimeConverter.formatIn4Timezones(dropTime) : {};

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ProductDetailScreen(product: item)),
                          );
                        },
                        child: Container(
                          width: 280,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.neutral,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: isLocked ? AppColors.tertiary.withValues(alpha: 0.6) : AppColors.border),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                child: CachedNetworkImage(
                                  imageUrl: ApiConstants.resolveImageUrl(item['imageUrl']),
                                  width: 80,
                                  height: 155,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isLocked ? AppColors.tertiary : AppColors.statusSuccess,
                                        borderRadius: BorderRadius.circular(AppRadius.sm),
                                      ),
                                      child: Text(
                                        isLocked ? countdownStr : 'TERSEDIA',
                                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral, fontFamily: 'monospace'),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item['title'] ?? '',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      CurrencyConverter.format((item['priceIdr'] as num).toDouble(), currency: currency, fxRates: fxRates),
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${tzMap['WIB'] ?? ''} • ${tzMap['London'] ?? ''}',
                                      style: const TextStyle(fontSize: 9, color: AppColors.secondary, fontFamily: 'monospace'),
                                    ),
                                    const SizedBox(height: 6),
                                    if (isLocked)
                                      GestureDetector(
                                        onTap: () async {
                                          await NotificationService.scheduleDropNotification(
                                            productTitle: item['title'],
                                            dropTimeUtc: dropTime,
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Pengingat drop aktif via notifikasi lokal')),
                                            );
                                          }
                                        },
                                        child: const Row(
                                          children: [
                                            Icon(Icons.notifications_active_outlined, size: 12, color: AppColors.tertiary),
                                            SizedBox(width: 4),
                                            Text('Remind Me', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.tertiary)),
                                          ],
                                        ),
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
                const SizedBox(height: 20),
              ],

              // 3. Main Catalog Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'KATALOG PRELOVED (${products.length})',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
                    ),
                    if (catalog.selectedCategory != 'All' || catalog.selectedSize != 'All')
                      TextButton(
                        onPressed: () {
                          catalog.setCategory('All');
                          catalog.setSize('All');
                        },
                        child: const Text('Reset Filter', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              if (catalog.isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                )
              else if (products.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.inbox_outlined, size: 40, color: AppColors.secondary),
                        const SizedBox(height: 12),
                        const Text('Tidak ada produk yang cocok dengan pencarian.', style: TextStyle(fontSize: 13, color: AppColors.secondary)),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => catalog.loadCatalog(),
                          child: const Text('Muat Ulang'),
                        ),
                      ],
                    ),
                  ),
                )
              else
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
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final p = products[index];
                    final String pid = p['id'] ?? '';
                    final String title = p['title'] ?? '';
                    final double priceIdr = (p['priceIdr'] as num?)?.toDouble() ?? 0.0;
                    final String imageUrl = ApiConstants.resolveImageUrl(p['imageUrl']);
                    final String condition = p['conditionRating'] ?? '';
                    final double? distanceKm = (p['distanceKm'] as num?)?.toDouble();
                    final bool isWish = cartWishlist.isWishlisted(pid);
                    final seller = p['seller'] as Map<String, dynamic>?;
                    final bool isSellerVerified = seller?['isKycVerified'] == true;
                    final String status = (p['status'] ?? 'AVAILABLE').toString().toUpperCase();
                    final bool isSold = status == 'SOLD' || status == 'IN_ESCROW';

                    return GestureDetector(
                      key: Key('product_card_$index'),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.neutral,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: isSold ? AppColors.tertiary.withValues(alpha: 0.4) : AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Product Image
                            Expanded(
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                                    child: CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      width: double.infinity,
                                      height: double.infinity,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) => const Center(child: Icon(Icons.broken_image)),
                                    ),
                                  ),
                                  // Sold Out Masking (FR-62)
                                  if (isSold)
                                    Positioned.fill(
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                                        ),
                                        child: Center(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.tertiary,
                                              borderRadius: BorderRadius.circular(AppRadius.sm),
                                              border: Border.all(color: Colors.white, width: 1.5),
                                            ),
                                            child: Text(
                                              status == 'IN_ESCROW' ? 'SEDANG DIBELI' : 'TERJUAL',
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
                                    top: 8,
                                    right: 8,
                                    child: GestureDetector(
                                      onTap: () => cartWishlist.toggleWishlist(p),
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: AppColors.neutral.withValues(alpha: 0.85),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isWish ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                          size: 16,
                                          color: isWish ? AppColors.tertiary : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (distanceKm != null)
                                    Positioned(
                                      bottom: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(alpha: 0.8),
                                          borderRadius: BorderRadius.circular(AppRadius.sm),
                                        ),
                                        child: Text(
                                          '${distanceKm.toStringAsFixed(1)} km',
                                          style: const TextStyle(fontSize: 9, color: AppColors.neutral, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ),
                                  if (isSellerVerified)
                                    Positioned(
                                      top: 8,
                                      left: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.neutral.withValues(alpha: 0.9),
                                          borderRadius: BorderRadius.circular(AppRadius.sm),
                                          border: Border.all(color: const Color(0xFF1D9BF0).withValues(alpha: 0.4), width: 0.8),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.verified_rounded, size: 10, color: Color(0xFF1D9BF0)),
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

                            // Product Info
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          condition,
                                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondary),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (isSellerVerified)
                                        const Tooltip(
                                          message: 'Verified Seller',
                                          child: Icon(Icons.verified_rounded, size: 12, color: Color(0xFF1D9BF0)),
                                        ),
                                    ],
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
                                    CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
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
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
