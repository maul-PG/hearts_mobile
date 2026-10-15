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
        syncAll();
      }
    });
  }

  /// Synchronizes both Cart/Wishlist conflicts and PAM Feedbacks (FR-08, FR-09, FR-39)
  static Future<void> syncAll() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      // 1. Sync Cart & Wishlist conflicts
      await _syncCartConflicts();

      // 2. Sync Offline PAM Feedback to PostgreSQL (Last-Write-Wins)
      await syncPamFeedbacks();
    } catch (e) {
      debugPrint('SyncService background sync error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  static Future<void> _syncCartConflicts() async {
    final cart = HiveService.getCart();
    final wishlist = HiveService.getWishlist();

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
        await HiveService.saveCart(cart);

        for (final item in wishlist) {
          final id = item['id'] as String;
          if (statuses.containsKey(id)) {
            item['status'] = statuses[id];
          }
        }
        await HiveService.saveWishlist(wishlist);
      }
    } catch (_) {}
  }

  /// Syncs offline PAM feedbacks to server
  static Future<int> syncPamFeedbacks() async {
    final offlineItems = HiveService.getOfflinePamFeedbacks();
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
        await HiveService.saveOfflinePamFeedbacks(serverList);
        return res['syncedCount'] as int? ?? serverList.length;
      }
    } catch (_) {}
    return 0;
  }

  static void dispose() {
    _subscription?.cancel();
  }
}
