import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/preferences_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/auction_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/app_ui.dart';
import '../../widgets/countdown_text.dart';
import '../../widgets/hub_category_chips.dart';
import '../../widgets/hub_feature_row.dart';
import '../../widgets/hub_icons.dart';
import '../../widgets/preloved_product_grid.dart';
import '../chat/conversation_list_screen.dart';
import '../chat/messages_orders_screen.dart';
import 'auction_detail_screen.dart';
import 'cross_border_sheet.dart';
import 'product_detail_screen.dart';
import 'search_screen.dart';
import 'visual_search_screen.dart';

/// Beranda aplikasi —formerly "Explore".
///
/// Isi halaman: pencarian, hero banner koleksi, Timed Drops, Fitur Unik,
/// pilihan kategori, dan katalog preloved. Semua section digabung dalam satu
/// scroll view supaya tidak ada tab kedua yang isinya dobel.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  Timer? _dropPollTimer;
  bool _showScrollTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().loadConversations();
      context.read<AuctionProvider>().loadAuctions();
      _dropPollTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _refreshTimedDrops(),
      );
    });
  }

  Future<void> _refreshTimedDrops() async {
    final auctions = context.read<AuctionProvider>();
    final catalog = context.read<CatalogProvider>();
    final before = auctions.publicTimedDrops.map((item) => item['id']).toSet();
    await auctions.loadAuctions(silent: true);
    if (!mounted) return;
    final after = auctions.publicTimedDrops.map((item) => item['id']).toSet();
    if (before.length != after.length || !before.containsAll(after)) {
      await catalog.loadCatalog();
    }
  }

  void _handleScroll() {
    final shouldShow =
        _scrollController.hasClients && _scrollController.offset > 300;
    if (shouldShow != _showScrollTop) {
      setState(() => _showScrollTop = shouldShow);
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _dropPollTimer?.cancel();
    super.dispose();
  }

  DateTime? _parseUtc(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toUtc();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final cartWishlist = context.watch<CartWishlistProvider>();
    final products = catalog.products;
    final auctionProvider = context.watch<AuctionProvider>();
    final publicAuctionsByProduct = {
      for (final auction in auctionProvider.publicTimedDrops)
        if (auction['productId'] != null)
          auction['productId'].toString(): auction,
    };
    final auctionProducts = <String, Map<String, dynamic>>{
      for (final auction in auctionProvider.publicTimedDrops)
        if (auction['product'] is Map)
          auction['product']['id'].toString(): Map<String, dynamic>.from(
            auction['product'] as Map,
          ),
    };
    final timedDrops = [
      ...auctionProducts.values,
      ...catalog.timedDropProducts.where(
        (product) => !auctionProducts.containsKey(product['id']?.toString()),
      ),
    ];
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarBrandMark(),
        actions: [
          // Currency Selector Dropdown (FR-20)
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currency,
              dropdownColor: AppColors.neutral,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
              items: ['IDR', 'USD', 'GBP', 'EUR'].map((c) {
                return DropdownMenuItem(value: c, child: Text(c));
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  final userId = context.read<AuthProvider>().currentUserId;
                  catalog.setCurrency(val, userId);
                }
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

          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(scale: animation, child: child),
            ),
            child: _showScrollTop
                ? FloatingActionButton.small(
                    key: const Key('fab_scroll_top'),
                    heroTag: 'fab_scroll_top',
                    onPressed: _scrollToTop,
                    backgroundColor: AppColors.neutral,
                    foregroundColor: AppColors.primary,
                    elevation: 0,
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.border),
                    ),
                    child: const Icon(Icons.arrow_upward_rounded, size: 20),
                  )
                : const SizedBox.shrink(key: ValueKey('fab_scroll_top_hidden')),
          ),
          const SizedBox(height: 12),
          Consumer<ChatProvider>(
            builder: (context, chat, _) {
              final unread = chat.totalUnreadCount;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  FloatingActionButton(
                    key: const Key('fab_open_chat'),
                    heroTag: 'fab_chat',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ConversationListScreen(),
                        ),
                      );
                    },
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.neutral,
                    elevation: 0,
                    shape: const CircleBorder(),
                    child: const HubIcon(
                      HubIconKind.chat,
                      size: 22,
                      color: AppColors.neutral,
                    ),
                  ),
                  if (unread > 0)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        key: const Key('badge_chat_unread'),
                        padding: const EdgeInsets.all(4),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.tertiary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.surface,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          '$unread',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: AppColors.neutral,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            catalog.loadCatalog(),
            auctionProvider.loadAuctions(),
          ]);
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Search Bar (trigger ke halaman pencarian)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: AppColors.neutral,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            child: InkWell(
                              key: const Key('btn_open_search'),
                              borderRadius: BorderRadius.circular(
                                AppRadius.full,
                              ),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SearchScreen(),
                                  ),
                                );
                              },
                              child: Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.full,
                                  ),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: AppColors.secondary,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Cari item, brand, atau kategori',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.secondary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Icon(
                                      Icons.tune_rounded,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Pencarian visual: foto barang -> produk paling mirip.
                        Container(
                          height: 48,
                          width: 48,
                          decoration: BoxDecoration(
                            color: AppColors.neutral,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: IconButton(
                            key: const Key('btn_open_visual_search'),
                            tooltip: 'Cari dengan Foto',
                            icon: const Icon(
                              Icons.center_focus_strong_rounded,
                              size: 20,
                              color: AppColors.primary,
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const VisualSearchScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Tombol keranjang (pengganti tombol filter)
                        _CartButton(
                          itemCount: cartWishlist.cart.length,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MessagesOrdersScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // 2. Fitur Unik Thrift Hub (tepat di bawah search bar)
                  const HubFeatureRow(),

                  // 3. HeartBid / barang lelang (FR-16, FR-21, FR-35)
                  if (timedDrops.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                      child: const Text(
                        'HeartBid',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          fontFamily: 'PlayfairDisplay',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: timedDrops.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final item = timedDrops[index];
                          final auction =
                              publicAuctionsByProduct[item['id']?.toString() ??
                                  ''];
                          final String? auctionStatus = auction?['status']
                              ?.toString();
                          final bool hasAuction = auction != null;
                          final bool auctionActive = auctionStatus == 'ACTIVE';
                          final bool auctionScheduled =
                              auctionStatus == 'SCHEDULED' ||
                              auctionStatus == 'PENDING';
                          final bool auctionEnded =
                              hasAuction && !auctionActive && !auctionScheduled;

                          final DateTime? dropTime = item['dropTimeUtc'] != null
                              ? DateTime.parse(item['dropTimeUtc'].toString())
                              : null;
                          final DateTime? auctionTarget = hasAuction
                              ? _parseUtc(
                                  auctionActive
                                      ? auction['endsAtUtc']
                                      : auction['startsAtUtc'],
                                )
                              : null;

                          final bool isLocked = auctionScheduled
                              ? true
                              : (!hasAuction &&
                                    dropTime != null &&
                                    catalog.currentServerTimeUtc.isBefore(
                                      dropTime,
                                    ));

                          final DateTime? targetTime =
                              auctionTarget ?? dropTime;

                          final String itemStatus =
                              (item['status'] ?? 'AVAILABLE')
                                  .toString()
                                  .toUpperCase();
                          final bool itemIsSold =
                              auctionEnded ||
                              itemStatus == 'SOLD' ||
                              itemStatus == 'IN_ESCROW';

                          final num displayPrice =
                              (auction?['currentBidIdr'] ??
                                      auction?['startingPriceIdr'] ??
                                      item['priceIdr'] ??
                                      0)
                                  as num;

                          final String wibTime = dropTime != null
                              ? (TimeConverter.formatIn4Timezones(
                                      dropTime,
                                    )['WIB'] ??
                                    '')
                              : '';

                          // Barang lelang: BID saat bidding terbuka, UPCOMING saat
                          // jadwal belum mulai, ENDED saat sudah ditutup, SOLD saat terjual.
                          final String dropBadge = auctionActive
                              ? 'BID'
                              : auctionEnded
                              ? 'ENDED'
                              : (isLocked
                                    ? 'UPCOMING'
                                    : (itemIsSold ? 'SOLD' : 'LIVE'));
                          final Color dropBadgeColor = auctionActive
                              ? AppColors.tertiary
                              : (isLocked
                                    ? AppColors.tertiary
                                    : (itemIsSold
                                          ? AppColors.secondary
                                          : AppColors.primary));

                          return GestureDetector(
                            key: Key('timed_drop_card_$index'),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => hasAuction
                                      ? AuctionDetailScreen(
                                          auctionId: auction['id'].toString(),
                                          initialAuction: auction,
                                        )
                                      : ProductDetailScreen(product: item),
                                ),
                              );
                            },
                            child: Container(
                              width: 248,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.neutral,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                border: Border.all(
                                  color: isLocked
                                      ? AppColors.tertiary.withValues(
                                          alpha: 0.5,
                                        )
                                      : AppColors.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  // Thumbnail + badge lelang + tombol pengingat
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.sm,
                                        ),
                                        child: CachedNetworkImage(
                                          imageUrl:
                                              ApiConstants.resolveImageUrl(
                                                item['imageUrl'],
                                              ),
                                          width: 80,
                                          height: 80,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, _, _) => Container(
                                            width: 80,
                                            height: 80,
                                            color: AppColors.surface,
                                            child: const Icon(
                                              Icons.broken_image,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: 4,
                                        bottom: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: dropBadgeColor,
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.sm,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (dropBadge == 'LIVE') ...[
                                                Container(
                                                  width: 4,
                                                  height: 4,
                                                  decoration:
                                                      const BoxDecoration(
                                                        color:
                                                            AppColors.neutral,
                                                        shape: BoxShape.circle,
                                                      ),
                                                ),
                                                const SizedBox(width: 3),
                                              ],
                                              Text(
                                                dropBadge,
                                                style: const TextStyle(
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.neutral,
                                                  letterSpacing: 0.6,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (isLocked && targetTime != null)
                                        Positioned(
                                          top: -5,
                                          right: -5,
                                          child: GestureDetector(
                                            onTap: () async {
                                              final itemKey =
                                                  (item['id'] ?? item['title'] ?? '')
                                                      .toString();
                                              final status =
                                                  await NotificationService.scheduleDropNotification(
                                                productTitle: item['title'],
                                                dropTimeUtc: targetTime,
                                                id: NotificationService
                                                    .dropNotificationId(itemKey),
                                              );
                                              await PreferencesService
                                                  .markDropReminderActive(
                                                    itemKey,
                                                  );
                                              if (mounted) {
                                                setState(() {});
                                              }
                                              if (context.mounted) {
                                                final message = switch (status) {
                                                  DropScheduleStatus.scheduledBeforeRelease =>
                                                    'Pengingat drop dijadwalkan 5 menit sebelum rilis',
                                                  DropScheduleStatus.scheduledAtRelease =>
                                                    'Rilis < 5 menit lagi; pengingat dijadwalkan tepat saat rilis',
                                                  DropScheduleStatus.alreadyStarted =>
                                                    'Drop sudah dimulai! Cek item sekarang',
                                                };
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(message),
                                                  ),
                                                );
                                              }
                                            },
                                            child: Container(
                                              width: 26,
                                              height: 26,
                                              decoration: BoxDecoration(
                                                color: AppColors.neutral,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: AppColors.tertiary
                                                      .withValues(alpha: 0.4),
                                                ),
                                              ),
                                              child: Icon(
                                                PreferencesService.isDropReminderActive(
                                                      (item['id'] ?? item['title'] ?? '').toString(),
                                                    )
                                                    ? Icons.notifications_active
                                                    : Icons.notifications_active_outlined,
                                                size: 13,
                                                color: AppColors.tertiary,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          item['title'] ?? '',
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
                                            displayPrice.toDouble(),
                                            currency: currency,
                                            fxRates: fxRates,
                                          ),
                                          style: AppTypography.price.copyWith(
                                            fontSize: 13,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        if (targetTime != null && !auctionEnded)
                                          CountdownText(
                                            targetUtc: targetTime,
                                            nowProvider: () => hasAuction
                                                ? auctionProvider
                                                      .currentServerTimeUtc
                                                : catalog.currentServerTimeUtc,
                                            onCompleted: _refreshTimedDrops,
                                            prefix: auctionActive
                                                ? 'Sisa '
                                                : (auctionScheduled
                                                      ? 'Mulai '
                                                      : ''),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight:
                                                  isLocked || auctionActive
                                                  ? FontWeight.w700
                                                  : FontWeight.w400,
                                              fontFamily: 'monospace',
                                              color: isLocked || auctionActive
                                                  ? AppColors.tertiary
                                                  : AppColors.secondary,
                                            ),
                                          )
                                        else
                                          Text(
                                            hasAuction
                                                ? 'Lelang selesai'
                                                : wibTime,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.secondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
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

                  // 4. Kategori pilihan (filter cepat katalog)
                  const HubCategoryChips(),

                  // 5. Main Catalog Section
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Now Trending',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              fontFamily: 'PlayfairDisplay',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (catalog.selectedCategory != 'All' ||
                            catalog.selectedSize != 'All')
                          TextButton(
                            onPressed: () {
                              catalog.setCategory('All');
                              catalog.setSize('All');
                            },
                            child: const Text(
                              'Reset Filter',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            if (catalog.isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: BrandedLoader(label: 'Memuat katalog')),
                ),
              )
            else if (products.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  message: 'Tidak ada produk yang cocok.',
                  icon: Icons.inbox_outlined,
                  action: AppSecondaryButton(
                    label: 'Muat Ulang',
                    onPressed: () => catalog.loadCatalog(),
                  ),
                ),
              )
            else
              PrelovedProductSliverGrid(products: products),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ),
      ),
    );
  }
}

/// Tombol bulat keranjang dengan badge jumlah item.
class _CartButton extends StatelessWidget {
  const _CartButton({required this.itemCount, required this.onTap});

  final int itemCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: AppColors.neutral,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          IconButton(
            key: const Key('btn_open_cart'),
            tooltip: 'Keranjang Belanja',
            icon: const Icon(
              Icons.shopping_bag_outlined,
              size: 20,
              color: AppColors.primary,
            ),
            onPressed: onTap,
          ),
          if (itemCount > 0)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                key: const Key('badge_cart_count'),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: BoxDecoration(
                  color: AppColors.tertiary,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: AppColors.neutral, width: 1.5),
                ),
                child: Text(
                  '$itemCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
