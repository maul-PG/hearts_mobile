import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../utils/map_utils.dart';

class HiveService {
  static const String _keyName = 'hive_aes_key';

  // Box Names
  static const String authPrefBox = 'auth_pref_box';
  static const String wishlistCartBox = 'wishlist_cart_box';
  static const String catalogCacheBox = 'catalog_cache_box';
  static const String pamAndGameBox = 'pam_and_game_box';

  static final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static late Box _authBox;
  static late Box _wishlistCartBox;
  static late Box _catalogBox;
  static late Box _pamGameBox;

  /// Initializes Encrypted Hive with 32-byte AES key from Secure Storage (Zero-Codegen)
  static Future<void> initHive() async {
    await Hive.initFlutter();

    // Check or generate 32-byte AES encryption key
    String? base64Key = await _secureStorage.read(key: _keyName);
    List<int> keyBytes;

    if (base64Key == null) {
      keyBytes = Hive.generateSecureKey();
      await _secureStorage.write(
        key: _keyName,
        value: base64UrlEncode(keyBytes),
      );
    } else {
      keyBytes = base64Url.decode(base64Key);
    }

    final cipher = HiveAesCipher(keyBytes);

    // Open 4 encrypted boxes
    _authBox = await Hive.openBox(authPrefBox, encryptionCipher: cipher);
    _wishlistCartBox = await Hive.openBox(wishlistCartBox, encryptionCipher: cipher);
    _catalogBox = await Hive.openBox(catalogCacheBox, encryptionCipher: cipher);
    _pamGameBox = await Hive.openBox(pamAndGameBox, encryptionCipher: cipher);
  }

  // --- Auth & Preferences Helpers ---
  static Future<void> saveUserCache(Map<String, dynamic> userMap) async {
    await _authBox.put('cached_user', userMap);
  }

  static Map<String, dynamic>? getUserCache() {
    final raw = _authBox.get('cached_user');
    if (raw == null) return null;
    return asStringMap(raw);
  }

  static Future<void> clearUserCache() async {
    await _authBox.delete('cached_user');
  }

  static bool isBiometricEnabled() {
    return _authBox.get('biometric_enabled', defaultValue: false) as bool;
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    await _authBox.put('biometric_enabled', enabled);
  }

  static String getSelectedCurrency() {
    try {
      return _authBox.get('selected_currency', defaultValue: 'IDR') as String;
    } catch (_) {
      return 'IDR';
    }
  }

  static Future<void> setSelectedCurrency(String currency) async {
    try {
      await _authBox.put('selected_currency', currency);
    } catch (_) {}
  }

  // --- Wishlist & Cart Helpers ---
  static List<Map<String, dynamic>> getWishlist() {
    try {
      final raw = _wishlistCartBox.get('wishlist_items', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveWishlist(List<Map<String, dynamic>> items) async {
    try {
      await _wishlistCartBox.put('wishlist_items', items);
    } catch (_) {}
  }

  static List<Map<String, dynamic>> getCart() {
    try {
      final raw = _wishlistCartBox.get('cart_items', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCart(List<Map<String, dynamic>> items) async {
    try {
      await _wishlistCartBox.put('cart_items', items);
    } catch (_) {}
  }

  // --- Catalog Cache Helpers ---
  static Future<void> saveCatalogCache(List<Map<String, dynamic>> products) async {
    try {
      await _catalogBox.put('products_cache', products);
    } catch (_) {}
  }

  static List<Map<String, dynamic>> getCatalogCache() {
    try {
      final raw = _catalogBox.get('products_cache', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveFxRatesCache(Map<String, dynamic> rates) async {
    try {
      await _catalogBox.put('fx_rates', rates);
    } catch (_) {}
  }

  static Map<String, dynamic>? getFxRatesCache() {
    try {
      final raw = _catalogBox.get('fx_rates');
      if (raw == null) return null;
      return asStringMap(raw);
    } catch (_) {
      return null;
    }
  }

  static List<String> getSearchHistory() {
    final raw = _catalogBox.get('search_history', defaultValue: <dynamic>[]) as List;
    return raw.map((e) => e.toString()).toList();
  }

  static Future<void> addSearchHistory(String query) async {
    if (query.trim().isEmpty) return;
    final current = getSearchHistory();
    current.remove(query.trim());
    current.insert(0, query.trim());
    if (current.length > 10) {
      current.removeRange(10, current.length);
    }
    await _catalogBox.put('search_history', current);
  }

  static Future<void> clearSearchHistory() async {
    await _catalogBox.delete('search_history');
  }

  /// Hapus satu entri riwayat pencarian.
  static Future<void> removeSearchHistory(String query) async {
    final current = getSearchHistory();
    current.remove(query.trim());
    await _catalogBox.put('search_history', current);
  }

  // --- PAM Feedback & Game Offline Box ---
  static List<Map<String, dynamic>> getOfflinePamFeedbacks() {
    final raw = _pamGameBox.get('pam_feedbacks', defaultValue: []) as List;
    return raw.map((e) => asStringMap(e)).toList();
  }

  static Future<void> saveOfflinePamFeedbacks(List<Map<String, dynamic>> list) async {
    await _pamGameBox.put('pam_feedbacks', list);
  }

  // --- Mini-Game High Score & Vouchers ---
  static int getGameHighScore() {
    return _pamGameBox.get('game_high_score', defaultValue: 0) as int;
  }

  static Future<void> saveGameHighScore(int score) async {
    final current = getGameHighScore();
    if (score > current) {
      await _pamGameBox.put('game_high_score', score);
    }
  }

  static List<Map<String, dynamic>> getClaimedVouchers() {
    final raw = _pamGameBox.get('claimed_vouchers', defaultValue: []) as List;
    return raw.map((e) => asStringMap(e)).toList();
  }

  static Future<void> saveClaimedVoucher(Map<String, dynamic> voucher) async {
    final current = getClaimedVouchers();
    current.insert(0, voucher);
    await _pamGameBox.put('claimed_vouchers', current);
  }

  static Future<void> markVoucherUsed(String code) async {
    final current = getClaimedVouchers();
    for (final v in current) {
      if (v['voucherCode'] == code) {
        v['isClaimed'] = true;
      }
    }
    await _pamGameBox.put('claimed_vouchers', current);
  }

  static bool hasGrailHunterBadge() {
    if (_pamGameBox.get('badge_grail_hunter', defaultValue: false) == true) {
      return true;
    }
    final vouchers = getClaimedVouchers();
    return vouchers.any((v) => v['badge'] == 'Grail Hunter' || v['rarityTier'] == 'GRAIL');
  }

  static Future<void> setGrailHunterBadge(bool value) async {
    await _pamGameBox.put('badge_grail_hunter', value);
  }

  // --- Notification Center Stored Cache (FR-69) ---
  static List<Map<String, dynamic>> getStoredNotifications() {
    try {
      final raw = _pamGameBox.get('user_notifications', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveStoredNotifications(List<Map<String, dynamic>> list) async {
    try {
      await _pamGameBox.put('user_notifications', list);
    } catch (_) {}
  }
}
