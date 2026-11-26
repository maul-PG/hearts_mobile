import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/notification_item.dart';
import '../utils/map_utils.dart';
import 'preferences_service.dart';

class HiveService {
  static const String _keyName = 'hive_aes_key';

  // Box Names
  static const String authPrefBox = 'auth_pref_box';
  static const String wishlistCartBox = 'wishlist_cart_box';
  static const String catalogCacheBox = 'catalog_cache_box';
  static const String pamAndGameBox = 'pam_and_game_box';
  static const String notificationItemsBox = 'notification_items_box';

  static final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static late Box _authBox;
  static late Box _wishlistCartBox;
  static late Box _catalogBox;
  static late Box _pamGameBox;
  static late Box<NotificationItem> _notificationBox;

  /// Initializes Encrypted Hive with 32-byte AES key from Secure Storage (Zero-Codegen)
  static Future<void> initHive() async {
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(NotificationItemAdapter.typeIdValue)) {
      Hive.registerAdapter(NotificationItemAdapter());
    }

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

    // Open 4 encrypted untyped boxes + 1 typed NotificationItem box
    _authBox = await Hive.openBox(authPrefBox, encryptionCipher: cipher);
    _wishlistCartBox = await Hive.openBox(wishlistCartBox, encryptionCipher: cipher);
    _catalogBox = await Hive.openBox(catalogCacheBox, encryptionCipher: cipher);
    _pamGameBox = await Hive.openBox(pamAndGameBox, encryptionCipher: cipher);
    _notificationBox = await Hive.openBox<NotificationItem>(
      notificationItemsBox,
      encryptionCipher: cipher,
    );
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

  /// Hapus SEMUA data per-user dari Hive (dipanggil saat logout)
  static Future<void> clearAllUserData(String userId) async {
    final userNotifKeys = _notificationBox.keys
        .where((k) => k.toString().startsWith('$userId::'))
        .toList();
    await Future.wait([
      _wishlistCartBox.delete('wishlist_items_$userId'),
      _wishlistCartBox.delete('cart_items_$userId'),
      _pamGameBox.delete('pam_feedbacks_$userId'),
      _pamGameBox.delete('user_notifications_$userId'),
      _notificationBox.deleteAll(userNotifKeys),
      _pamGameBox.delete('claimed_vouchers_$userId'),
      _pamGameBox.delete('game_high_score_$userId'),
      _pamGameBox.delete('badge_grail_hunter_$userId'),
      _pamGameBox.delete('dressup_avatar_$userId'),
      _pamGameBox.delete('dressup_saved_looks_$userId'),
      _pamGameBox.delete('dressup_use_profile_avatar_$userId'),
      _catalogBox.delete('search_history_$userId'),
      _authBox.delete('selected_currency_$userId'),
      PreferencesService.clearUserPreferences(userId),
    ]);
  }

  static bool isBiometricEnabled() {
    return _authBox.get('biometric_enabled', defaultValue: false) as bool;
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    await _authBox.put('biometric_enabled', enabled);
  }

  static String getSelectedCurrency(String? userId) {
    if (userId == null) return 'IDR';
    try {
      return _authBox.get('selected_currency_$userId', defaultValue: 'IDR') as String;
    } catch (_) {
      return 'IDR';
    }
  }

  static Future<void> setSelectedCurrency(String userId, String currency) async {
    try {
      await _authBox.put('selected_currency_$userId', currency);
    } catch (_) {}
  }

  // --- Wishlist & Cart Helpers (per-user) ---
  static List<Map<String, dynamic>> getWishlist(String userId) {
    try {
      final raw = _wishlistCartBox.get('wishlist_items_$userId', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveWishlist(String userId, List<Map<String, dynamic>> items) async {
    try {
      await _wishlistCartBox.put('wishlist_items_$userId', items);
    } catch (_) {}
  }

  static List<Map<String, dynamic>> getCart(String userId) {
    try {
      final raw = _wishlistCartBox.get('cart_items_$userId', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCart(String userId, List<Map<String, dynamic>> items) async {
    try {
      await _wishlistCartBox.put('cart_items_$userId', items);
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

  static List<String> getSearchHistory(String userId) {
    final raw = _catalogBox.get('search_history_$userId', defaultValue: <dynamic>[]) as List;
    return raw.map((e) => e.toString()).toList();
  }

  static Future<void> addSearchHistory(String userId, String query) async {
    if (query.trim().isEmpty) return;
    final current = getSearchHistory(userId);
    current.remove(query.trim());
    current.insert(0, query.trim());
    if (current.length > 10) {
      current.removeRange(10, current.length);
    }
    await _catalogBox.put('search_history_$userId', current);
  }

  static Future<void> clearSearchHistory(String userId) async {
    await _catalogBox.delete('search_history_$userId');
  }

  /// Hapus satu entri riwayat pencarian.
  static Future<void> removeSearchHistory(String userId, String query) async {
    final current = getSearchHistory(userId);
    current.remove(query.trim());
    await _catalogBox.put('search_history_$userId', current);
  }

  // --- PAM Feedback & Game Offline Box (per-user) ---
  static List<Map<String, dynamic>> getOfflinePamFeedbacks(String userId) {
    final raw = _pamGameBox.get('pam_feedbacks_$userId', defaultValue: []) as List;
    return raw.map((e) => asStringMap(e)).toList();
  }

  static Future<void> saveOfflinePamFeedbacks(String userId, List<Map<String, dynamic>> list) async {
    await _pamGameBox.put('pam_feedbacks_$userId', list);
  }

  // --- Mini-Game High Score & Vouchers (per-user) ---
  static int getGameHighScore(String userId) {
    return _pamGameBox.get('game_high_score_$userId', defaultValue: 0) as int;
  }

  static Future<void> saveGameHighScore(String userId, int score) async {
    final current = getGameHighScore(userId);
    if (score > current) {
      await _pamGameBox.put('game_high_score_$userId', score);
    }
  }

  static List<Map<String, dynamic>> getClaimedVouchers(String userId) {
    final raw = _pamGameBox.get('claimed_vouchers_$userId', defaultValue: []) as List;
    return raw.map((e) => asStringMap(e)).toList();
  }

  static Future<void> saveClaimedVoucher(String userId, Map<String, dynamic> voucher) async {
    final current = getClaimedVouchers(userId);
    current.insert(0, voucher);
    await _pamGameBox.put('claimed_vouchers_$userId', current);
  }

  static Future<void> markVoucherUsed(String userId, String code) async {
    final current = getClaimedVouchers(userId);
    for (final v in current) {
      if (v['voucherCode'] == code) {
        v['isClaimed'] = true;
      }
    }
    await _pamGameBox.put('claimed_vouchers_$userId', current);
  }

  static bool hasGrailHunterBadge(String userId) {
    if (_pamGameBox.get('badge_grail_hunter_$userId', defaultValue: false) == true) {
      return true;
    }
    final vouchers = getClaimedVouchers(userId);
    return vouchers.any((v) => v['badge'] == 'Grail Hunter' || v['rarityTier'] == 'GRAIL');
  }

  static Future<void> setGrailHunterBadge(String userId, bool value) async {
    await _pamGameBox.put('badge_grail_hunter_$userId', value);
  }

  // --- Dress-Up Avatar (Keri Model) ---
  static Map<String, dynamic>? getDressUpAvatar(String userId) {
    final raw = _pamGameBox.get('dressup_avatar_$userId');
    if (raw is! Map) return null;
    return asStringMap(raw);
  }

  static Future<void> saveDressUpAvatar(
    String userId,
    Map<String, dynamic> state,
  ) async {
    await _pamGameBox.put('dressup_avatar_$userId', state);
  }

  static List<Map<String, dynamic>> getSavedLooks(String userId) {
    try {
      final raw = _pamGameBox.get('dressup_saved_looks_$userId', defaultValue: []) as List;
      return raw.map((e) => asStringMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveLook(String userId, Map<String, dynamic> look) async {
    final list = getSavedLooks(userId);
    list.insert(0, look);
    if (list.length > 10) list.removeLast();
    await _pamGameBox.put('dressup_saved_looks_$userId', list);
  }

  static Future<void> deleteSavedLook(String userId, String lookId) async {
    final list = getSavedLooks(userId);
    list.removeWhere((item) => item['id'] == lookId);
    await _pamGameBox.put('dressup_saved_looks_$userId', list);
  }

  static bool isDressUpAvatarUsedForProfile(String userId) {
    return _pamGameBox.get('dressup_use_profile_avatar_$userId', defaultValue: false) == true;
  }

  static Future<void> setDressUpAvatarUsedForProfile(String userId, bool value) async {
    await _pamGameBox.put('dressup_use_profile_avatar_$userId', value);
  }

  // --- Notification Center Stored Cache (Typed Hive Box + TypeAdapter) ---
  static List<NotificationItem> getStoredNotificationItems(String userId) {
    try {
      final prefix = '$userId::';
      final keys = _notificationBox.keys
          .map((k) => k.toString())
          .where((k) => k.startsWith(prefix))
          .toList()
        ..sort();
      if (keys.isNotEmpty) {
        return keys
            .map((k) => _notificationBox.get(k))
            .whereType<NotificationItem>()
            .toList();
      }
      // One-time migration from legacy untyped map list in _pamGameBox
      final legacyRaw =
          _pamGameBox.get('user_notifications_$userId', defaultValue: [])
              as List;
      if (legacyRaw.isEmpty) return [];
      return legacyRaw
          .map((e) => NotificationItem.fromMap(asStringMap(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveStoredNotificationItems(
    String userId,
    List<NotificationItem> items,
  ) async {
    try {
      final prefix = '$userId::';
      final existingKeys = _notificationBox.keys
          .where((k) => k.toString().startsWith(prefix))
          .toList();
      if (existingKeys.isNotEmpty) {
        await _notificationBox.deleteAll(existingKeys);
      }
      final entries = <String, NotificationItem>{
        for (int i = 0; i < items.length; i++)
          '$prefix${i.toString().padLeft(4, '0')}::${items[i].id}': items[i],
      };
      await _notificationBox.putAll(entries);
      await _pamGameBox.delete('user_notifications_$userId');
    } catch (_) {}
  }

  static List<Map<String, dynamic>> getStoredNotifications(String userId) {
    return getStoredNotificationItems(userId)
        .map((item) => item.toMap())
        .toList();
  }

  static Future<void> saveStoredNotifications(
    String userId,
    List<Map<String, dynamic>> list,
  ) async {
    final items = list.map(NotificationItem.fromMap).toList();
    await saveStoredNotificationItems(userId, items);
  }
}
