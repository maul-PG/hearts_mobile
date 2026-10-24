import 'package:flutter/foundation.dart';

import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/utils/map_utils.dart';

class AdminProvider with ChangeNotifier {
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _auctions = [];
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _disputes = [];
  List<Map<String, dynamic>> _escrowOrders = [];
  List<Map<String, dynamic>> _escrowTransactions = [];
  bool _isLoading = false;
  String? _errorMessage;

  Map<String, dynamic> get stats => _stats;
  List<Map<String, dynamic>> get auctions => _auctions;
  List<Map<String, dynamic>> get pendingAuctions =>
      _auctions.where((a) => a['status'] == 'PENDING').toList();
  List<Map<String, dynamic>> get users => _users;
  List<Map<String, dynamic>> get disputes => _disputes;
  List<Map<String, dynamic>> get escrowOrders => _escrowOrders;
  List<Map<String, dynamic>> get escrowTransactions => _escrowTransactions;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadDashboard({String status = 'ALL'}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        ApiService.get(ApiConstants.adminStats),
        ApiService.get(ApiConstants.adminAuctions, queryParams: {'status': status}),
      ]);

      final stats = results[0] as Map<String, dynamic>?;
      final auctions = results[1] as Map<String, dynamic>?;

      _stats = stats ?? {};
      final list = auctions?['auctions'];
      _auctions = list is List ? list.map((e) => asStringMap(e)).toList() : [];
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAuctionRequests() async {
    await loadDashboard(status: 'PENDING');
  }

  Future<void> loadUsers({String? search, String role = 'ALL'}) async {
    try {
      final payload = await ApiService.get(
        ApiConstants.adminUsers,
        queryParams: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (role != 'ALL') 'role': role,
        },
      ) as Map<String, dynamic>?;
      final list = payload?['users'];
      _users = list is List ? list.map((e) => asStringMap(e)).toList() : [];
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> loadDisputes() async {
    try {
      final payload = await ApiService.get(ApiConstants.adminDisputes) as Map<String, dynamic>?;
      final list = payload?['orders'];
      _disputes = list is List ? list.map((e) => asStringMap(e)).toList() : [];
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> loadEscrow({String type = 'ALL', String? from, String? to}) async {
    try {
      final payload = await ApiService.get(ApiConstants.adminEscrow, queryParams: {
        if (type != 'ALL') 'type': type,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }) as Map<String, dynamic>?;
      final list = payload?['orders'];
      _escrowOrders = list is List ? list.map((e) => asStringMap(e)).toList() : [];
      final transactions = payload?['transactions'];
      _escrowTransactions = transactions is List ? transactions.map((e) => asStringMap(e)).toList() : [];
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<String> exportEscrowCsv({String type = 'ALL', String? from, String? to}) async {
    return ApiService.getRaw('${ApiConstants.adminEscrow}.csv', queryParams: {
      if (type != 'ALL') 'type': type,
      if (from != null) 'from': from,
      if (to != null) 'to': to,
    });
  }

  Future<void> resolveDispute(String orderId, {required String resolution, double compensationIdr = 0}) async {
    await ApiService.post('${ApiConstants.adminDisputes.replaceAll('/orders/disputes', '/orders/$orderId/resolve')}', body: {'resolution': resolution, 'compensationIdr': compensationIdr});
    await loadDisputes();
    await loadEscrow();
  }

  Future<List<Map<String, dynamic>>> loadSafeCodSpots() async {
    final data = await ApiService.get('${ApiConstants.adminSafeCodSpots}') as Map<String, dynamic>?;
    final spots = data?['spots'];
    return spots is List ? spots.map((e) => asStringMap(e)).toList() : [];
  }

  Future<void> addSafeCodSpot(Map<String, dynamic> spot) async {
    await ApiService.post(ApiConstants.adminSafeCodSpots, body: spot);
  }

  Future<void> updateSafeCodSpot(String id, Map<String, dynamic> changes) async {
    await ApiService.patch('${ApiConstants.adminSafeCodSpots}/$id', body: changes);
  }

  Future<List<Map<String, dynamic>>> loadSafeCodAudits(String id) async {
    final data = await ApiService.get('${ApiConstants.adminSafeCodSpots}/$id/audits') as Map<String, dynamic>?;
    final audits = data?['audits'];
    return audits is List ? audits.map((e) => asStringMap(e)).toList() : [];
  }

  Future<Map<String, dynamic>> approveAuction(
    String auctionId, {
    required double bidIncrementIdr,
    required DateTime startsAtUtc,
    required DateTime endsAtUtc,
    bool isRare = true,
  }) async {
    final response = await ApiService.patch(
      ApiConstants.adminAuctionAction(auctionId),
      body: {
        'action': 'approve',
        'bidIncrementIdr': bidIncrementIdr,
        'startsAtUtc': startsAtUtc.toIso8601String(),
        'endsAtUtc': endsAtUtc.toIso8601String(),
        'isRare': isRare,
      },
    ) as Map<String, dynamic>;
    await loadDashboard();
    return response;
  }

  Future<Map<String, dynamic>> rejectAuction(
    String auctionId, {
    required String rejectionCode,
    String? note,
    bool? isRare,
  }) async {
    final response = await ApiService.patch(
      ApiConstants.adminAuctionAction(auctionId),
      body: {
        'action': 'reject',
        'rejectionCode': rejectionCode,
        if (note != null && note.trim().isNotEmpty) 'reviewNote': note.trim(),
        'isRare': ?isRare,
      },
    ) as Map<String, dynamic>;
    await loadDashboard();
    return response;
  }

  Future<Map<String, dynamic>> closeAuction(String auctionId) async {
    final response = await ApiService.post('${ApiConstants.adminAuctions}/$auctionId/close') as Map<String, dynamic>;
    await loadDashboard();
    return response;
  }

  Future<Map<String, dynamic>> cancelAuction(String auctionId) async {
    final response = await ApiService.post('${ApiConstants.adminAuctions}/$auctionId/cancel') as Map<String, dynamic>;
    await loadDashboard();
    return response;
  }

  Future<void> updateUser(
    String userId, {
    String? role,
    bool? isKycVerified,
    bool? isAuctionBlacklisted,
    String? auctionBlacklistReason,
    bool? buyerRiskFlag,
  }) async {
    await ApiService.patch(
      '${ApiConstants.adminUsers}/$userId',
      body: {
        'role': ?role,
        'isKycVerified': ?isKycVerified,
        'isAuctionBlacklisted': ?isAuctionBlacklisted,
        'auctionBlacklistReason': ?auctionBlacklistReason,
        'buyerRiskFlag': ?buyerRiskFlag,
      },
    );
    await loadUsers();
  }

  Future<void> setAuctionBlacklist(
    String userId, {
    required bool blacklisted,
    String? reason,
  }) async {
    await ApiService.patch(
      '${ApiConstants.adminUsers}/$userId',
      body: {
        'isAuctionBlacklisted': blacklisted,
        if (blacklisted && reason != null && reason.trim().isNotEmpty)
          'auctionBlacklistReason': reason.trim(),
      },
    );
    await loadUsers();
  }
}
