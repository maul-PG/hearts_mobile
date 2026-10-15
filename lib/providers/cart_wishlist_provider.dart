import 'package:flutter/foundation.dart';
import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/services/hive_service.dart';

class CartWishlistProvider with ChangeNotifier {
  List<Map<String, dynamic>> _wishlist = [];
  List<Map<String, dynamic>> _cart = [];
  bool _isSyncing = false;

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
    _loadFromHive();
  }

  void _loadFromHive() {
    _wishlist = HiveService.getWishlist();
    _cart = HiveService.getCart();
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

    await HiveService.saveWishlist(_wishlist);
    notifyListeners();
  }

  bool isInCart(String productId) {
    return _cart.any((p) => p['id'] == productId);
  }

  Future<void> addToCart(Map<String, dynamic> product) async {
    final id = product['id'] as String;
    if (!isInCart(id)) {
      _cart.add(Map<String, dynamic>.from(product));
      await HiveService.saveCart(_cart);
      notifyListeners();
    }
  }

  Future<void> removeFromCart(String productId) async {
    _cart.removeWhere((p) => p['id'] == productId);
    await HiveService.saveCart(_cart);
    notifyListeners();
  }

  Future<void> clearCart() async {
    _cart.clear();
    await HiveService.saveCart(_cart);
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

        await HiveService.saveCart(_cart);
        await HiveService.saveWishlist(_wishlist);
      }
    } catch (_) {
      // Retain offline status
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }
}
