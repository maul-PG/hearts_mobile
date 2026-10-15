import 'package:flutter/foundation.dart';
import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';

class WalletOrderProvider with ChangeNotifier {
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _buyerOrders = [];
  List<Map<String, dynamic>> _sellerOrders = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<Map<String, dynamic>> get transactions => _transactions;
  List<Map<String, dynamic>> get buyerOrders => _buyerOrders;
  List<Map<String, dynamic>> get sellerOrders => _sellerOrders;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadWalletTransactions() async {
    try {
      final response = await ApiService.get(ApiConstants.walletTransactions) as Map<String, dynamic>?;
      if (response != null && response['transactions'] != null) {
        _transactions = (response['transactions'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = e.toString();
    }
  }

  Future<double?> topup(double amountIdr) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.walletTopup,
        body: {'amountIdr': amountIdr},
      ) as Map<String, dynamic>?;

      if (response != null && response['walletBalance'] != null) {
        final newBalance = (response['walletBalance'] as num).toDouble();
        await loadWalletTransactions();
        return newBalance;
      }
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadOrders() async {
    _isLoading = true;
    notifyListeners();

    try {
      // Buyer orders
      final buyerRes = await ApiService.get(
        ApiConstants.myOrders,
        queryParams: {'role': 'buyer'},
      ) as Map<String, dynamic>?;

      if (buyerRes != null && buyerRes['orders'] != null) {
        _buyerOrders = (buyerRes['orders'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }

      // Seller orders
      final sellerRes = await ApiService.get(
        ApiConstants.myOrders,
        queryParams: {'role': 'seller'},
      ) as Map<String, dynamic>?;

      if (sellerRes != null && sellerRes['orders'] != null) {
        _sellerOrders = (sellerRes['orders'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Atomic Escrow Checkout (FR-15)
  Future<Map<String, dynamic>> checkoutOrder({
    required String productId,
    String? voucherCode,
    String? currencyUsed,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'productId': productId,
        if (voucherCode != null && voucherCode.isNotEmpty) 'voucherCode': voucherCode,
        'currencyUsed': currencyUsed ?? 'IDR',
      };

      final response = await ApiService.post(
        ApiConstants.checkout,
        body: body,
      ) as Map<String, dynamic>;

      await loadOrders();
      await loadWalletTransactions();
      return response;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Confirm Receipt & Release Escrow (+ Mint Block #(n+1)) (FR-17, FR-36)
  Future<Map<String, dynamic>> completeOrder(String orderId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post('${ApiConstants.orders}/$orderId/complete')
          as Map<String, dynamic>;

      await loadOrders();
      await loadWalletTransactions();
      return response;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Cancel Order & Auto-Refund Escrow (FR-18)
  Future<Map<String, dynamic>> cancelOrder(String orderId, {String? reason}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        '${ApiConstants.orders}/$orderId/cancel',
        body: {'reason': reason ?? 'Pembeli membatalkan pesanan'},
      ) as Map<String, dynamic>;

      await loadOrders();
      await loadWalletTransactions();
      return response;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// One-Click Relist by last buyer (FR-19)
  Future<Map<String, dynamic>> relistProduct({
    required String productId,
    required double priceIdr,
    required String conditionRating,
    String? description,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        '${ApiConstants.products}/$productId/relist',
        body: {
          'priceIdr': priceIdr,
          'conditionRating': conditionRating,
          if (description != null && description.isNotEmpty) 'description': description,
        },
      ) as Map<String, dynamic>;

      await loadOrders();
      return response;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
