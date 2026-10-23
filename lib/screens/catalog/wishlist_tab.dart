import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auction_provider.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/app_ui.dart';
import '../chat/messages_orders_screen.dart';
import 'notification_list_view.dart';
import 'wishlist_sheet.dart';
import 'my_bids_tab.dart';

/// Tab "Wishlist" pada bottom navigation.
///
/// Dua sub-tab: daftar keinginan dan pusat notifikasi. Keduanya cocok untuk
/// digabung karena sama-sama berisi hal yang "disimpan user" dan tidak perlu
/// navigasi ke halaman lain.
class WishlistTab extends StatefulWidget {
  const WishlistTab({super.key});

  @override
  State<WishlistTab> createState() => _WishlistTabState();
}

class _WishlistTabState extends State<WishlistTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CartWishlistProvider>().syncCartWithServer();
      context.read<AuctionProvider>().loadMyBids();
    });
    _tabController.addListener(_loadSelectedTab);
  }

  void _loadSelectedTab() {
    if (!_tabController.indexIsChanging && _tabController.index == 2) {
      context.read<AuctionProvider>().loadMyBids();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_loadSelectedTab);
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildTabLabel(String label, int count, Color badgeColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (count > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: AppColors.neutral,
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartWishlist = context.watch<CartWishlistProvider>();
    final notif = context.watch<NotificationProvider>();
    final auctions = context.watch<AuctionProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarTitle('Wishlist'),
        actions: [
          // Pintasan ke troli keranjang
          IconButton(
            key: const Key('btn_cart_from_wishlist_tab'),
            tooltip: 'Troli Keranjang',
            icon: Badge(
              isLabelVisible: cartWishlist.cart.isNotEmpty,
              label: Text('${cartWishlist.cart.length}'),
              backgroundColor: AppColors.tertiary,
              child: const Icon(Icons.shopping_bag_outlined, size: 22),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MessagesOrdersScreen()),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.secondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.5,
          labelPadding: const EdgeInsets.symmetric(horizontal: 8),
          labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          tabs: [
            Tab(
              child: _buildTabLabel(
                'Daftar Keinginan',
                cartWishlist.wishlist.length,
                AppColors.secondary,
              ),
            ),
            Tab(
              child: _buildTabLabel(
                'Notifikasi',
                notif.unreadCount,
                AppColors.tertiary,
              ),
            ),
            Tab(
              child: _buildTabLabel(
                'Lelang',
                auctions.activeBidCount,
                AppColors.tertiary,
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const WishlistSheet(embedded: true),
          const NotificationListView(showCategoryFilter: true),
          const MyBidsTab(),
        ],
      ),
    );
  }
}
