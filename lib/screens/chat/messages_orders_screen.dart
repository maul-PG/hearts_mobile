import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/chat_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/app_ui.dart';
import '../catalog/cart_sheet.dart';
import '../catalog/notification_center_screen.dart';
import '../catalog/wishlist_sheet.dart';
import 'conversation_list_screen.dart';

/// Home for everything transactional: chat, cart and wishlist.
///
/// The wishlist lives inside the cart section, so a shopper only has to
/// think about one place for "things I am keeping an eye on".
class MessagesOrdersScreen extends StatefulWidget {
  const MessagesOrdersScreen({super.key});

  @override
  State<MessagesOrdersScreen> createState() => _MessagesOrdersScreenState();
}

class _MessagesOrdersScreenState extends State<MessagesOrdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().loadConversations();
    });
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
        title: const AppBarTitle('Pesan & Pesanan'),
        actions: [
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
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.secondary,
          indicatorColor: AppColors.primary,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
          tabs: const [
            Tab(text: 'Pesan'),
            Tab(text: 'Pesanan'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          ConversationListView(),
          _OrdersTab(),
        ],
      ),
    );
  }
}

/// The "Pesanan" tab: the cart on top, the wishlist underneath.
class _OrdersTab extends StatelessWidget {
  const _OrdersTab();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          flex: 3,
          child: const CartSheet(embedded: true),
        ),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          flex: 2,
          child: const WishlistSheet(embedded: true),
        ),
      ],
    );
  }
}
