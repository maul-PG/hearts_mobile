import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/app_ui.dart';
import '../catalog/cart_sheet.dart';
import '../catalog/notification_center_screen.dart';
import '../catalog/wishlist_sheet.dart';
import 'conversation_list_screen.dart';

/// Troli Keranjang — tempat utama belanjaan yang mau dibeli.
///
/// Di sini hanya ada keranjang. Aksi pendukung (pesan, lov/wishlist,
/// notifikasi) tersedia sebagai ikon di kanan AppBar.
class MessagesOrdersScreen extends StatefulWidget {
  const MessagesOrdersScreen({super.key});

  @override
  State<MessagesOrdersScreen> createState() => _MessagesOrdersScreenState();
}

class _MessagesOrdersScreenState extends State<MessagesOrdersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartWishlistProvider>().syncCartWithServer();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarTitle('Troli Keranjang'),
        actions: [
          // Pesan / obrolan
          Consumer<CartWishlistProvider>(
            builder: (context, cart, _) {
              return IconButton(
                key: const Key('btn_messages_header'),
                tooltip: 'Pesan',
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 22),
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
          const SizedBox(width: 8),

          // Wishlist / Lov (tanpa warna)
          Consumer<CartWishlistProvider>(
            builder: (context, cart, _) {
              final wishCount = cart.wishlist.length;
              return Badge(
                isLabelVisible: wishCount > 0,
                label: Text('$wishCount'),
                backgroundColor: AppColors.secondary,
                child: IconButton(
                  key: const Key('btn_wishlist_header'),
                  tooltip: 'Wishlist',
                  icon: const Icon(Icons.favorite_border_rounded, size: 22),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const WishlistSheet(embedded: false),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(width: 8),

          // Notifikasi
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
          const SizedBox(width: 8),
        ],
      ),
      body: const CartSheet(embedded: true),
    );
  }
}
