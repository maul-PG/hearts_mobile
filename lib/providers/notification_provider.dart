import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/services/hive_service.dart';
import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/services/notification_service.dart';

class NotificationItem {
  final String id;
  final String title;
  final String body;
  final String category; // 'transaksi', 'tawaran_chat', 'promo_drop'
  final DateTime timestamp;
  bool isRead;
  final Map<String, dynamic>? metadata;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.timestamp,
    this.isRead = false,
    this.metadata,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'category': category,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      'metadata': metadata,
    };
  }

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    return NotificationItem(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      body: map['body']?.toString() ?? '',
      category: map['category']?.toString() ?? 'transaksi',
      timestamp: map['timestamp'] != null || map['createdAt'] != null
          ? DateTime.tryParse(
                  (map['timestamp'] ?? map['createdAt']).toString(),
                ) ??
                DateTime.now()
          : DateTime.now(),
      isRead: map['isRead'] == true,
      metadata: map['metadata'] != null
          ? Map<String, dynamic>.from(map['metadata'] as Map)
          : null,
    );
  }
}

class NotificationProvider extends ChangeNotifier {
  List<NotificationItem> _notifications = [];
  String? _currentUserId;
  Timer? _pollTimer;
  final Set<String> _knownIds = {};
  bool _hasSynced = false;

  List<NotificationItem> get notifications => List.unmodifiable(_notifications);

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  List<NotificationItem> get transactionNotifications =>
      _notifications.where((n) => n.category == 'transaksi').toList();

  List<NotificationItem> get offerChatNotifications =>
      _notifications.where((n) => n.category == 'tawaran_chat').toList();

  List<NotificationItem> get promoDropNotifications =>
      _notifications.where((n) => n.category == 'promo_drop').toList();

  int get unreadTransactionsCount => _notifications
      .where((n) => n.category == 'transaksi' && !n.isRead)
      .length;

  int get unreadOfferChatCount => _notifications
      .where((n) => n.category == 'tawaran_chat' && !n.isRead)
      .length;

  int get unreadPromoDropCount => _notifications
      .where((n) => n.category == 'promo_drop' && !n.isRead)
      .length;

  NotificationProvider() : _notifications = [] {
    loadDemoNotifications();
  }

  /// Load notifications for a specific user
  void loadForUser(String? userId) {
    _knownIds.clear();
    _hasSynced = false;
    _loadNotifications(userId);
    _pollTimer?.cancel();
    if (userId != null) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => syncFromServer(),
      );
    }
  }

  void _loadNotifications(String? userId) {
    _currentUserId = userId;
    try {
      if (userId != null) {
        final stored = HiveService.getStoredNotifications(userId);
        if (stored.isNotEmpty) {
          _notifications = stored
              .map((e) => NotificationItem.fromMap(e))
              .toList();
        } else {
          _seedInitialNotifications();
        }
      } else {
        _seedInitialNotifications();
      }
    } catch (_) {
      _seedInitialNotifications();
    }
    notifyListeners();
  }

  void clearForUser(String userId) {
    if (_currentUserId != userId) return;
    _pollTimer?.cancel();
    _pollTimer = null;
    _knownIds.clear();
    _hasSynced = false;
    _currentUserId = null;
    _notifications = [];
    notifyListeners();
  }

  void loadDemoNotifications() {
    _seedInitialNotifications();
    notifyListeners();
  }

  void _seedInitialNotifications() {
    final now = DateTime.now();
    _notifications = [
      // 1. Kategori Transaksi
      NotificationItem(
        id: 'notif_tx_1',
        title: 'Dana Escrow Ditahan (Rp1.850.000)',
        body: 'Pembayaran untuk "Vintage Leather Biker Jacket" telah aman di escrow Hearts Collective. Penjual sedang memproses pengiriman.',
        category: 'transaksi',
        timestamp: now.subtract(const Duration(minutes: 15)),
        isRead: false,
      ),
      NotificationItem(
        id: 'notif_tx_2',
        title: 'Nomor Resi Pengiriman Diinput',
        body: 'Kurir JNE Express telah memproses paket pesanan #ORD-9821 dengan nomor resi JNE8829103940. Lacak perjalanan di status pesanan.',
        category: 'transaksi',
        timestamp: now.subtract(const Duration(hours: 2)),
        isRead: false,
      ),
      NotificationItem(
        id: 'notif_tx_3',
        title: 'Paket Sampai di Tujuan',
        body: 'Paket "Japanese Selvedge Denim" telah tiba di alamat pembeli. Saldo escrow akan otomatis cair dalam 48 jam.',
        category: 'transaksi',
        timestamp: now.subtract(const Duration(hours: 8)),
        isRead: true,
      ),
      NotificationItem(
        id: 'notif_tx_4',
        title: 'Dana Penjualan Telah Cair',
        body: 'Dana penjualan sebesar Rp850.000 telah masuk ke dompet Hearts Pay Anda. Anda dapat mencairkan saldo ke rekening bank kapan saja.',
        category: 'transaksi',
        timestamp: now.subtract(const Duration(days: 1)),
        isRead: true,
      ),

      // 2. Kategori Tawaran & Chat
      NotificationItem(
        id: 'notif_offer_1',
        title: 'Tawaran Harga Baru Masuk',
        body: 'Pengguna @vintage_junkie mengajukan penawaran Rp650.000 untuk "Carhartt Detroit Jacket 90s". Ketuk untuk meninjau.',
        category: 'tawaran_chat',
        timestamp: now.subtract(const Duration(minutes: 35)),
        isRead: false,
      ),
      NotificationItem(
        id: 'notif_offer_2',
        title: 'Tawaran Balik Diterima!',
        body: 'Penjual menyetujui tawaran balik Anda sebesar Rp420.000. Segera lakukan checkout sebelum batas waktu 24 jam berakhir.',
        category: 'tawaran_chat',
        timestamp: now.subtract(const Duration(hours: 3)),
        isRead: false,
      ),
      NotificationItem(
        id: 'notif_offer_3',
        title: 'Pesan Belum Dibaca dari @camden_archive',
        body: '"Halo bro, jaket archival London-nya sudah siap kirim via DHL Express ya!"',
        category: 'tawaran_chat',
        timestamp: now.subtract(const Duration(hours: 6)),
        isRead: true,
      ),

      // 3. Kategori Promo & Drop
      NotificationItem(
        id: 'notif_promo_1',
        title: 'Penurunan Harga di Wishlist!',
        body: 'Item impian Anda "Archival Denim Chore Coat" turun harga sebesar Rp350.000 (15% OFF). Jangan lewatkan kesempatan ini!',
        category: 'promo_drop',
        timestamp: now.subtract(const Duration(minutes: 50)),
        isRead: false,
      ),
      NotificationItem(
        id: 'notif_promo_2',
        title: 'Rilis Timed Drop Baru: Rare 90s Grail',
        body: 'Koleksi langka 1996 Graphic Tour Band Tee akan dibuka untuk umum dalam 15 menit. Siapkan Hearts Pay Anda!',
        category: 'promo_drop',
        timestamp: now.subtract(const Duration(hours: 4)),
        isRead: false,
      ),
      NotificationItem(
        id: 'notif_promo_3',
        title: 'Voucher Diskon Eksklusif 10%',
        body: 'Selamat! Voucher "GRAIL10" telah ditambahkan ke akun Anda. Gunakan saat checkout produk archival favorit.',
        category: 'promo_drop',
        timestamp: now.subtract(const Duration(days: 2)),
        isRead: true,
      ),
    ];
    _persist();
  }

  void clearActiveUser() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _knownIds.clear();
    _hasSynced = false;
    _currentUserId = null;
    _notifications = [];
    notifyListeners();
  }

  void markAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index].isRead = true;
      _persist();
      notifyListeners();
    }
  }

  void markAllAsRead() {
    bool changed = false;
    for (final notif in _notifications) {
      if (!notif.isRead) {
        notif.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      _persist();
      notifyListeners();
    }
  }

  void markCategoryAsRead(String category) {
    bool changed = false;
    for (final notif in _notifications) {
      if (notif.category == category && !notif.isRead) {
        notif.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      _persist();
      notifyListeners();
    }
  }

  void addNotification({
    required String title,
    required String body,
    required String category,
    Map<String, dynamic>? metadata,
  }) {
    if (_currentUserId == null) return;
    final item = NotificationItem(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      category: category,
      timestamp: DateTime.now(),
      isRead: false,
      metadata: metadata,
    );
    _notifications.insert(0, item);
    _persist();
    notifyListeners();
  }

  Future<void> syncFromServer() async {
    if (_currentUserId == null) return;
    try {
      final payload = await ApiService.get(ApiConstants.userNotifications) as Map<String, dynamic>?;
      final list = payload?['notifications'];
      if (list is! List) return;
      final items = list
          .map((item) => NotificationItem.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();
      final freshUnread = items
          .where((item) => !item.isRead && !_knownIds.contains(item.id))
          .toList();

      _notifications = items;
      for (final item in items) {
        _knownIds.add(item.id);
      }
      await _persist();
      notifyListeners();

      if (_hasSynced) {
        for (final item in freshUnread.take(3).toList().reversed) {
          await NotificationService.showInstantNotification(
            id: item.id.hashCode & 0x7fffffff,
            title: item.title,
            body: item.body,
            category: item.category,
            addToInbox: false,
          );
        }
      }
      _hasSynced = true;
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _persist() async {
    if (_currentUserId != null) {
      try {
        await HiveService.saveStoredNotifications(
          _currentUserId!,
          _notifications.map((n) => n.toMap()).toList(),
        );
      } catch (_) {}
    }
  }
}
