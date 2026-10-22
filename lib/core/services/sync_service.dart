import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import 'api_service.dart';
import 'hive_service.dart';

class SyncService {
  static StreamSubscription<List<ConnectivityResult>>? _subscription;
  static bool _isSyncing = false;

  static bool get isSyncing => _isSyncing;

  /// Initializes background connectivity listener for automatic offline-to-online sync
  static void init() {
    _subscription?.cancel();
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      final bool isOnline = results.isNotEmpty && !results.contains(ConnectivityResult.none);
      if (isOnline) {
        // We can't access context here, so we'll use a global key or handle differently
        // For now, just sync without userId (will need to be called from UI)
      }
    });
  }

  /// Synchronizes both Cart/Wishlist conflicts and PAM Feedbacks (FR-08, FR-09, FR-39)
  static Future<void> syncAll(String userId) async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      // 1. Sync Cart & Wishlist conflicts
      await _syncCartConflicts(userId);

      // 2. Sync Offline PAM Feedback to PostgreSQL (Last-Write-Wins)
      await syncPamFeedbacks(userId);
    } catch (e) {
      debugPrint('SyncService background sync error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  static Future<void> _syncCartConflicts(String userId) async {
    final cart = HiveService.getCart(userId);
    final wishlist = HiveService.getWishlist(userId);

    if (cart.isEmpty && wishlist.isEmpty) return;

    final allIds = <String>{
      ...cart.map((e) => e['id'] as String),
      ...wishlist.map((e) => e['id'] as String),
    }.toList();

    try {
      final res = await ApiService.post(
        ApiConstants.syncCart,
        body: {'productIds': allIds},
      ) as Map<String, dynamic>?;

      if (res != null && res['statuses'] != null) {
        final statuses = Map<String, dynamic>.from(res['statuses'] as Map);

        for (final item in cart) {
          final id = item['id'] as String;
          if (statuses.containsKey(id)) {
            item['status'] = statuses[id];
          }
        }
        await HiveService.saveCart(userId, cart);

        for (final item in wishlist) {
          final id = item['id'] as String;
          if (statuses.containsKey(id)) {
            item['status'] = statuses[id];
          }
        }
        await HiveService.saveWishlist(userId, wishlist);
      }
    } catch (_) {}
  }

  /// Syncs offline PAM feedbacks to server
  static Future<int> syncPamFeedbacks(String userId) async {
    final offlineItems = HiveService.getOfflinePamFeedbacks(userId);
    if (offlineItems.isEmpty) return 0;

    try {
      final res = await ApiService.post(
        ApiConstants.pamFeedbackSync,
        body: {'items': offlineItems},
      ) as Map<String, dynamic>?;

      if (res != null && res['feedbacks'] != null) {
        final serverList = (res['feedbacks'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        // Update local Hive store with latest synced items
        await HiveService.saveOfflinePamFeedbacks(userId, serverList);
        return res['syncedCount'] as int? ?? serverList.length;
      }
    } catch (_) {}
    return 0;
  }

  static void dispose() {
    _subscription?.cancel();
  }
}