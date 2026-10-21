import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/notification_provider.dart';

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatRelativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) {
      return 'Baru saja';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes} mnt lalu';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} jam lalu';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} hari lalu';
    } else {
      return DateFormat('dd MMM yyyy, HH:mm').format(time);
    }
  }

  IconData _getNotificationIcon(NotificationItem item) {
    final title = item.title.toLowerCase();
    if (item.category == 'transaksi') {
      if (title.contains('escrow') || title.contains('dana')) {
        return Icons.account_balance_wallet_rounded;
      } else if (title.contains('resi') || title.contains('kirim')) {
        return Icons.local_shipping_rounded;
      } else if (title.contains('sampai') || title.contains('tiba')) {
        return Icons.check_circle_rounded;
      }
      return Icons.receipt_long_rounded;
    } else if (item.category == 'tawaran_chat') {
      if (title.contains('tawar')) {
        return Icons.handshake_rounded;
      }
      return Icons.chat_bubble_rounded;
    } else {
      if (title.contains('drop')) {
        return Icons.local_fire_department_rounded;
      } else if (title.contains('voucher')) {
        return Icons.confirmation_number_rounded;
      }
      return Icons.sell_rounded;
    }
  }

  Color _getNotificationColor(NotificationItem item) {
    if (item.category == 'transaksi') {
      return const Color(0xFF1D9BF0);
    } else if (item.category == 'tawaran_chat') {
      return const Color(0xFFD4AF37);
    } else {
      return AppColors.tertiary;
    }
  }

  Widget _buildNotificationList({
    required BuildContext context,
    required List<NotificationItem> items,
    required String emptyMessage,
    required IconData emptyIcon,
  }) {
    final notifProvider = context.read<NotificationProvider>();

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(emptyIcon, size: 52, color: AppColors.secondary.withValues(alpha: 0.5)),
              const SizedBox(height: 14),
              Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, index) {
        final item = items[index];
        final icon = _getNotificationIcon(item);
        final color = _getNotificationColor(item);

        return Dismissible(
          key: Key('notif_${item.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: AppColors.tertiary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.check, color: AppColors.tertiary),
          ),
          onDismissed: (_) {
            notifProvider.markAsRead(item.id);
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                notifProvider.markAsRead(item.id);
              },
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: item.isRead ? AppColors.neutral : AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: item.isRead ? AppColors.border : color.withValues(alpha: 0.5),
                    width: item.isRead ? 1 : 1.5,
                  ),
                  boxShadow: [
                    if (!item.isRead)
                      BoxShadow(
                        color: color.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Notification Icon Container
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 12),

                    // Notification Body
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (!item.isRead) ...[
                                const SizedBox(width: 6),
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.tertiary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            item.body,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.secondary,
                              height: 1.35,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  _formatRelativeTime(item.timestamp),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.secondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (!item.isRead)
                                GestureDetector(
                                  onTap: () => notifProvider.markAsRead(item.id),
                                  child: const Text(
                                    'Tandai dibaca',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1D9BF0),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final notif = context.watch<NotificationProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pusat Notifikasi',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
            ),
            Text(
              'Pembaruan Transaksi, Tawaran & Promo',
              style: TextStyle(fontSize: 10, color: AppColors.secondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (notif.unreadCount > 0)
            TextButton.icon(
              key: const Key('btn_mark_all_read'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () {
                notif.markAllAsRead();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Semua notifikasi ditandai dibaca'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text(
                'Tandai Dibaca',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.secondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.5,
          labelPadding: const EdgeInsets.symmetric(horizontal: 6),
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Flexible(
                    child: Text(
                      'Transaksi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (notif.unreadTransactionsCount > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D9BF0),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        '${notif.unreadTransactionsCount}',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Flexible(
                    child: Text(
                      'Tawaran & Chat',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (notif.unreadOfferChatCount > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AF37),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        '${notif.unreadOfferChatCount}',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Flexible(
                    child: Text(
                      'Promo & Drop',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (notif.unreadPromoDropCount > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.tertiary,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        '${notif.unreadPromoDropCount}',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Transaksi
          _buildNotificationList(
            context: context,
            items: notif.transactionNotifications,
            emptyMessage: 'Belum ada notifikasi transaksi.\nPesanan dan status pengiriman Anda akan tampil di sini.',
            emptyIcon: Icons.receipt_long_rounded,
          ),

          // Tab 2: Tawaran & Chat
          _buildNotificationList(
            context: context,
            items: notif.offerChatNotifications,
            emptyMessage: 'Belum ada notifikasi tawaran atau pesan.\nNegosiasi harga pakaian akan muncul di sini.',
            emptyIcon: Icons.handshake_rounded,
          ),

          // Tab 3: Promo & Drop
          _buildNotificationList(
            context: context,
            items: notif.promoDropNotifications,
            emptyMessage: 'Belum ada promo baru saat ini.\nNantikan rilis Timed Drops dan diskon wishlist!',
            emptyIcon: Icons.local_fire_department_rounded,
          ),
        ],
      ),
    );
  }
}
