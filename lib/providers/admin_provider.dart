import 'package:flutter/foundation.dart';

import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/utils/map_utils.dart';

class AdminProvider with ChangeNotifier {
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _auctions = [];
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _disputes = [];
  bool _isLoading = false;
  String? _errorMessage;

  Map<String, dynamic> get stats => _stats;
  List<Map<String, dynamic>> get auctions => _auctions;
  List<Map<String, dynamic>> get pendingAuctions =>
      _auctions.where((a) => a['status'] == 'PENDING').toList();
  List<Map<String, dynamic>> get users => _users;
  List<Map<String, dynamic>> get disputes => _disputes;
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

  Future<Map<String, dynamic>> approveAuction(
    String auctionId, {
    required double startingPriceIdr,
    required double bidIncrementIdr,
    required DateTime startsAtUtc,
    required DateTime endsAtUtc,
  }) async {
    final response = await ApiService.patch(
      ApiConstants.adminAuctionAction(auctionId),
      body: {
        'action': 'approve',
        'startingPriceIdr': startingPriceIdr,
        'bidIncrementIdr': bidIncrementIdr,
        'startsAtUtc': startsAtUtc.toIso8601String(),
        'endsAtUtc': endsAtUtc.toIso8601String(),
      },
    ) as Map<String, dynamic>;
    await loadDashboard();
    return response;
  }

  Future<Map<String, dynamic>> rejectAuction(String auctionId, {String? note}) async {
    final response = await ApiService.patch(
      ApiConstants.adminAuctionAction(auctionId),
      body: {
        'action': 'reject',
        if (note != null && note.trim().isNotEmpty) 'reviewNote': note.trim(),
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

  Future<void> updateUser(String userId, {String? role, bool? isKycVerified}) async {
    await ApiService.patch(
      '${ApiConstants.adminUsers}/$userId',
      body: {
        'role': ?role,
        'isKycVerified': ?isKycVerified,
      },
    );
    await loadUsers();
  }
}
