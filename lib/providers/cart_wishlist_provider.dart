import 'package:flutter/foundation.dart';

import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/services/hive_service.dart';
import '../core/services/notification_service.dart';
import '../core/utils/currency_converter.dart';

class CartWishlistProvider with ChangeNotifier {
  List<Map<String, dynamic>> _wishlist = [];
  List<Map<String, dynamic>> _cart = [];
  bool _isSyncing = false;
  String? _currentUserId;

  List<Map<String, dynamic>> get wishlist => _wishlist;
  List<Map<String, dynamic>> get cart => _cart;
  bool get isSyncing => _isSyncing;

  int get cartCount => _cart.length;
  int get wishlistCount => _wishlist.length;

  double get cartTotalIdr {
    double sum = 0.0;
    for (final item in _cart) {
      if (item['status'] == 'AVAILABLE') {
        sum += (item['priceIdr'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return sum;
  }

  CartWishlistProvider() {
    _loadFromHive(null);
  }

  /// Load data for a specific user
  void loadForUser(String? userId) {
    _loadFromHive(userId);
  }

  void clearActiveUser() {
    _currentUserId = null;
    _wishlist = [];
    _cart = [];
    notifyListeners();
  }

  void _loadFromHive(String? userId) {
    _currentUserId = userId;
    if (userId != null) {
      _wishlist = HiveService.getWishlist(userId);
      _cart = HiveService.getCart(userId);
    } else {
      _wishlist = [];
      _cart = [];
    }
    notifyListeners();
  }

  bool isWishlisted(String productId) {
    return _wishlist.any((p) => p['id'] == productId);
  }

  Future<void> toggleWishlist(Map<String, dynamic> product) async {
    final id = product['id'] as String;
    final exists = isWishlisted(id);

    if (exists) {
      _wishlist.removeWhere((p) => p['id'] == id);
    } else {
      _wishlist.add(Map<String, dynamic>.from(product));
    }

    if (_currentUserId != null) {
      await HiveService.saveWishlist(_currentUserId!, _wishlist);
    }
    notifyListeners();
  }

  bool isInCart(String productId) {
    return _cart.any((p) => p['id'] == productId);
  }

  Future<void> addToCart(Map<String, dynamic> product) async {
    final id = product['id'] as String;
    if (!isInCart(id)) {
      _cart.add(Map<String, dynamic>.from(product));
      if (_currentUserId != null) {
        await HiveService.saveCart(_currentUserId!, _cart);
      }
      notifyListeners();
    }
  }

  Future<void> removeFromCart(String productId) async {
    _cart.removeWhere((p) => p['id'] == productId);
    if (_currentUserId != null) {
      await HiveService.saveCart(_currentUserId!, _cart);
    }
    notifyListeners();
  }

  Future<void> clearCart() async {
    _cart.clear();
    if (_currentUserId != null) {
      await HiveService.saveCart(_currentUserId!, _cart);
    }
    notifyListeners();
  }

  /// Syncs offline cart with server (FR-08, FR-09)
  /// Checks if any item became IN_ESCROW or SOLD, updates Hive and flags items.
  Future<void> syncCartWithServer() async {
    if (_cart.isEmpty && _wishlist.isEmpty) return;

    _isSyncing = true;
    notifyListeners();

    try {
      final allIds = <String>{
        ..._cart.map((e) => e['id'] as String),
        ..._wishlist.map((e) => e['id'] as String),
      }.toList();

      final response = await ApiService.post(
        ApiConstants.syncCart,
        body: {'productIds': allIds},
      ) as Map<String, dynamic>?;

      if (response != null && response['statuses'] != null) {
        final statuses = Map<String, dynamic>.from(response['statuses'] as Map);

        for (final item in _cart) {
          final id = item['id'] as String;
          if (statuses.containsKey(id)) {
            item['status'] = statuses[id];
          }
        }

        for (final item in _wishlist) {
          final id = item['id'] as String;
          if (statuses.containsKey(id)) {
            item['status'] = statuses[id];
          }
        }

        if (_currentUserId != null) {
          await HiveService.saveCart(_currentUserId!, _cart);
          await HiveService.saveWishlist(_currentUserId!, _wishlist);
        }
      }
    } catch (_) {
      // Retain offline status
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// FR-56: Price Drop Alert to Wishlist Holders
  /// Detects price drops on products currently saved in Wishlist Hive box
  /// and triggers instant local notification.
  Future<void> checkWishlistPriceDrops(
    List<Map<String, dynamic>> freshProducts,
  ) async {
    if (_wishlist.isEmpty || freshProducts.isEmpty) return;

    bool hasUpdates = false;

    for (final fresh in freshProducts) {
      final pid = fresh['id'];
      final freshPrice = (fresh['priceIdr'] as num?)?.toDouble();
      if (pid == null || freshPrice == null) continue;

      final idx = _wishlist.indexindexWhereOrNull(pid);
      if (idx != null) {
        final savedItem = _wishlist[idx];
        final savedPrice = (savedItem['priceIdr'] as num?)?.toDouble() ?? 0.0;

        if (freshPrice < savedPrice) {
          final diff = savedPrice - freshPrice;
          final title =
              fresh['title'] ?? savedItem['title'] ?? 'Barang Wishlist';

          // Fire local notification (FR-56)
          await NotificationService.showInstantNotification(
            title: '🔥 Penurunan Harga Wishlist!',
            body:
                '$title turun harga menjadi ${CurrencyConverter.format(freshPrice)} (Hemat ${CurrencyConverter.format(diff)})!',
          );

          // Update cached item with fresh price
          _wishlist[idx] = Map<String, dynamic>.from(savedItem)
            ..['priceIdr'] = freshPrice;
          hasUpdates = true;
        }
      }
    }

    if (hasUpdates && _currentUserId != null) {
      await HiveService.saveWishlist(_currentUserId!, _wishlist);
      notifyListeners();
    }
  }

  /// FR-58: Bundle & Save Helper
  /// Groups cart items by sellerId to check for multi-item bundle opportunities
  Map<String, List<Map<String, dynamic>>> getCartGroupedBySeller() {
    final Map<String, List<Map<String, dynamic>>> groups = {};

    for (final item in _cart) {
      if (item['status'] != 'AVAILABLE') continue;

      final sellerId =
          item['sellerId'] ?? item['seller']?['id'] ?? 'unknown_seller';
      groups.putIfAbsent(sellerId.toString(), () => []).add(item);
    }

    return groups;
  }
}

extension _ListSearchExt on List<Map<String, dynamic>> {
  int? indexindexWhereOrNull(dynamic id) {
    for (int i = 0; i < length; i++) {
      if (this[i]['id'] == id) return i;
    }
    return null;
  }
}
