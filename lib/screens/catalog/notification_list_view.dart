import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/notification_provider.dart';

/// Daftar notifikasi yang dipakai bersama oleh tab "Notifikasi" di dalam tab
/// Wishlist dan oleh [NotificationCenterScreen].
///
/// Menghapus duplikasi kartu notifikasi: both tempat cukup merender list ini
/// dengan filter kategori berbeda.
class NotificationListView extends StatefulWidget {
  const NotificationListView({
    super.key,
    this.category,
    this.showCategoryFilter = false,
    this.emptyMessage,
    this.emptyIcon,
  });

  /// Kategori aktif. `null` berarti semua kategori.
  final String? category;

  /// Tampilkan baris filter kategori di atas daftar.
  final bool showCategoryFilter;

  final String? emptyMessage;
  final IconData? emptyIcon;

  @override
  State<NotificationListView> createState() => _NotificationListViewState();
}

class _NotificationListViewState extends State<NotificationListView> {
  late String? _category = widget.category;

  @override
  void didUpdateWidget(covariant NotificationListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category) {
      _category = widget.category;
    }
  }

  List<NotificationItem> _filtered(NotificationProvider notif) {
    final items = notif.notifications;
    final category = _category;
    if (category == null) return items;
    return items.where((n) => n.category == category).toList();
  }

  String _emptyText(NotificationProvider notif) {
    if (widget.emptyMessage != null) return widget.emptyMessage!;
    if (_category == null) {
      return 'Belum ada notifikasi.\nTransaksi, tawaran, dan promo akan tampil di sini.';
    }
    return 'Belum ada notifikasi pada kategori ini.';
  }

  IconData _emptyIcon() {
    if (widget.emptyIcon != null) return widget.emptyIcon!;
    if (_category == 'transaksi') return Icons.receipt_long_rounded;
    if (_category == 'tawaran_chat') return Icons.handshake_rounded;
    if (_category == 'promo_drop') return Icons.local_fire_department_rounded;
    return Icons.notifications_none_rounded;
  }

  Widget _buildFilterRow(NotificationProvider notif) {
    final entries = <({String? key, String label, int unread})>[
      (key: null, label: 'Semua', unread: notif.unreadCount),
      (key: 'transaksi', label: 'Transaksi', unread: notif.unreadTransactionsCount),
      (key: 'tawaran_chat', label: 'Tawaran & Chat', unread: notif.unreadOfferChatCount),
      (key: 'promo_drop', label: 'Promo & Drop', unread: notif.unreadPromoDropCount),
    ];

    return Container(
      height: 44,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final selected = _category == entry.key;
                return GestureDetector(
                  onTap: () => setState(() => _category = entry.key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary : AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          entry.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: selected ? AppColors.neutral : AppColors.primary,
                          ),
                        ),
                        if (entry.unread > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.tertiary,
                              borderRadius: BorderRadius.circular(AppRadius.full),
                            ),
                            child: Text(
                              '${entry.unread}',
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
                );
              },
            ),
          ),
          if (notif.unreadCount > 0)
            TextButton(
              key: const Key('btn_mark_all_read_list'),
              onPressed: () {
                notif.markAllAsRead();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Semua notifikasi ditandai dibaca'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              child: const Text(
                'Tandai dibaca',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notif = context.watch<NotificationProvider>();
    final items = _filtered(notif);

    final list = items.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _emptyIcon(),
                    size: 52,
                    color: AppColors.secondary.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _emptyText(notif),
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
          )
        : ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              final color = notificationColorFor(item);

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
                  notif.markAsRead(item.id);
                },
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      notif.markAsRead(item.id);
                    },
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.neutral,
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
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Icon(notificationIconFor(item), color: color, size: 20),
                          ),
                          const SizedBox(width: 12),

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
                                        formatRelativeTime(item.timestamp),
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
                                        onTap: () => notif.markAsRead(item.id),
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

    if (!widget.showCategoryFilter) return list;

    return Column(
      children: [
        _buildFilterRow(notif),
        Expanded(child: list),
      ],
    );
  }
}

/// Ikon yang mewakili isi notifikasi.
IconData notificationIconFor(NotificationItem item) {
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

/// Warna aksen(notifikasi) mengikuti kategorinya.
Color notificationColorFor(NotificationItem item) {
  if (item.category == 'transaksi') {
    return const Color(0xFF1D9BF0);
  } else if (item.category == 'tawaran_chat') {
    return const Color(0xFFD4AF37);
  }
  return AppColors.tertiary;
}

/// Waktu relatif notifikasi, contoh: "12 mnt lalu".
String formatRelativeTime(DateTime time) {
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
