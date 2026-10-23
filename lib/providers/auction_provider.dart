import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/utils/map_utils.dart';

/// Auction state for the Timed Drops bidding experience.
///
/// Bids are polled only while a detail screen is open. Countdown rendering is
/// intentionally handled by [CountdownText] so this provider never rebuilds
/// the home page every second.
class AuctionProvider with ChangeNotifier {
  final Map<String, Map<String, dynamic>> _auctionsByProduct = {};
  List<Map<String, dynamic>> _activeAuctions = [];
  List<Map<String, dynamic>> _upcomingAuctions = [];
  List<Map<String, dynamic>> _endedAuctions = [];
  List<Map<String, dynamic>> _myAuctions = [];
  List<Map<String, dynamic>> _myBids = [];

  Map<String, dynamic>? _selectedAuction;
  List<Map<String, dynamic>> _selectedBids = [];
  bool _isLoading = false;
  bool _isBidding = false;
  String? _errorMessage;
  String? _myBidsErrorMessage;
  bool _isLoadingMyBids = false;

  Duration _serverTimeDiff = Duration.zero;
  Timer? _pollTimer;
  String? _pollingAuctionId;

  List<Map<String, dynamic>> get activeAuctions => _activeAuctions;
  List<Map<String, dynamic>> get upcomingAuctions => _upcomingAuctions;
  List<Map<String, dynamic>> get endedAuctions => _endedAuctions;
  List<Map<String, dynamic>> get myAuctions => _myAuctions;
  List<Map<String, dynamic>> get myBids => _myBids;
  int get activeBidCount => _myBids.where((bid) {
    final status = bid['myStatus']?.toString();
    return status == 'WINNING' || status == 'PAYMENT_DUE';
  }).length;
  Map<String, dynamic>? get selectedAuction => _selectedAuction;
  List<Map<String, dynamic>> get selectedBids => _selectedBids;
  bool get isLoading => _isLoading;
  bool get isBidding => _isBidding;
  String? get errorMessage => _errorMessage;
  String? get myBidsErrorMessage => _myBidsErrorMessage;
  bool get isLoadingMyBids => _isLoadingMyBids;

  DateTime get currentServerTimeUtc =>
      DateTime.now().toUtc().add(_serverTimeDiff);

  Map<String, dynamic>? auctionForProduct(String productId) =>
      _auctionsByProduct[productId];

  List<Map<String, dynamic>> get publicTimedDrops => [
    ..._activeAuctions,
    ..._upcomingAuctions,
  ];

  void _syncServerTime(dynamic payload) {
    if (payload is Map && payload['serverTimeUtc'] != null) {
      final serverTime = DateTime.parse(payload['serverTimeUtc'].toString());
      _serverTimeDiff = serverTime.difference(DateTime.now().toUtc());
    }
  }

  Future<void> loadAuctions({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final results = await Future.wait([
        ApiService.get(
          ApiConstants.auctions,
          queryParams: {'status': 'active'},
        ),
        ApiService.get(
          ApiConstants.auctions,
          queryParams: {'status': 'upcoming'},
        ),
        ApiService.get(
          ApiConstants.auctions,
          queryParams: {'status': 'ended', 'limit': '20'},
        ),
      ]);

      final active = results[0] as Map<String, dynamic>?;
      final upcoming = results[1] as Map<String, dynamic>?;
      final ended = results[2] as Map<String, dynamic>?;

      _syncServerTime(active ?? upcoming ?? ended);
      _activeAuctions = _extractAuctions(active);
      _upcomingAuctions = _extractAuctions(upcoming);
      _endedAuctions = _extractAuctions(ended);

      for (final auction in [
        ..._activeAuctions,
        ..._upcomingAuctions,
        ..._endedAuctions,
      ]) {
        final productId = auction['productId']?.toString();
        if (productId != null) _auctionsByProduct[productId] = auction;
      }
    } catch (e) {
      if (!silent) _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  List<Map<String, dynamic>> _extractAuctions(Map<String, dynamic>? payload) {
    final list = payload?['auctions'];
    if (list is! List) return [];
    return list.map((e) => asStringMap(e)).toList();
  }

  Future<void> loadMyAuctions() async {
    try {
      final payload = await ApiService.get(
        ApiConstants.myAuctions,
      ) as Map<String, dynamic>?;
      _myAuctions = _extractAuctions(payload);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
    }
  }

  Future<void> loadMyBids() async {
    if (_isLoadingMyBids) return;
    _isLoadingMyBids = true;
    try {
      final payload =
          await ApiService.get(ApiConstants.myBids) as Map<String, dynamic>?;
      final list = payload?['bids'];
      _syncServerTime(payload);
      _myBids = list is List ? list.map((e) => asStringMap(e)).toList() : [];
      _myBidsErrorMessage = null;
    } catch (e) {
      _myBidsErrorMessage = e.toString();
    } finally {
      _isLoadingMyBids = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> loadProductAuction(String productId) async {
    try {
      final payload = await ApiService.get(
        ApiConstants.auctionByProduct(productId),
      ) as Map<String, dynamic>?;
      _syncServerTime(payload);
      final auction = payload?['auction'] != null
          ? asStringMap(payload!['auction'])
          : null;
      if (auction != null) {
        _auctionsByProduct[productId] = auction;
      } else {
        _auctionsByProduct.remove(productId);
      }
      notifyListeners();
      return auction;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> loadDetail(
    String auctionId, {
    bool silent = false,
  }) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final payload = await ApiService.get(
        ApiConstants.auctionDetail(auctionId),
      ) as Map<String, dynamic>?;
      _syncServerTime(payload);
      final auction = payload?['auction'] != null
          ? asStringMap(payload!['auction'])
          : null;
      if (auction == null) return null;

      _selectedAuction = auction;
      final rawBids = auction['bids'];
      _selectedBids = rawBids is List
          ? rawBids.map((e) => asStringMap(e)).toList()
          : [];

      final productId = auction['productId']?.toString();
      if (productId != null) _auctionsByProduct[productId] = auction;

      _isLoading = false;
      notifyListeners();
      return auction;
    } catch (e) {
      _errorMessage = e.toString();
      if (!silent) {
        _isLoading = false;
        notifyListeners();
      }
      return null;
    }
  }

  void startPolling(
    String auctionId, {
    Duration interval = const Duration(seconds: 4),
  }) {
    if (_pollingAuctionId == auctionId && _pollTimer != null) return;
    stopPolling();
    _pollingAuctionId = auctionId;
    _pollTimer = Timer.periodic(interval, (_) async {
      await loadDetail(auctionId, silent: true);
    });
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _pollingAuctionId = null;
  }

  Future<Map<String, dynamic>> placeBid(
    String auctionId,
    double amountIdr,
  ) async {
    _isBidding = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.auctionBids(auctionId),
        body: {'amountIdr': amountIdr},
      ) as Map<String, dynamic>;
      await loadDetail(auctionId, silent: true);
      await loadMyBids();
      return response;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isBidding = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> requestAuction({
    required String productId,
    required double proposedStartPrice,
    String? note,
  }) async {
    final response = await ApiService.post(
      ApiConstants.auctions,
      body: {
        'productId': productId,
        'proposedStartPrice': proposedStartPrice,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ) as Map<String, dynamic>;
    await loadMyAuctions();
    return response;
  }

  Future<Map<String, dynamic>> requestAuctionForProduct({
    required String productId,
    required double proposedStartPrice,
    String? note,
  }) async {
    final response = await ApiService.post(
      ApiConstants.auctions,
      body: {
        'productId': productId,
        'proposedStartPrice': proposedStartPrice,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ) as Map<String, dynamic>;
    await loadMyAuctions();
    return response;
  }

  Future<Map<String, dynamic>> resubmitAuction(
    String auctionId, {
    required double proposedStartPrice,
    String? note,
  }) async {
    final response = await ApiService.post(
      ApiConstants.auctionResubmit(auctionId),
      body: {
        'proposedStartPrice': proposedStartPrice,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ) as Map<String, dynamic>;
    await loadMyAuctions();
    return response;
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
