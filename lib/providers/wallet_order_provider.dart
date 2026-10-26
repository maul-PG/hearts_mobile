import 'dart:io';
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

  /// Tarik Saldo Dompet Hearts Pay (FR-67)
  Future<double?> withdraw({
    required double amountIdr,
    required String destinationType,
    required String destinationName,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.walletWithdraw,
        body: {
          'amountIdr': amountIdr,
          'destinationType': destinationType,
          'destinationName': destinationName,
          'accountNumber': accountNumber,
          'accountHolderName': accountHolderName,
        },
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

  /// Atomic Escrow Checkout (FR-15, FR-49, FR-47)
  Future<Map<String, dynamic>> checkoutOrder({
    required String productId,
    String? voucherCode,
    String? currencyUsed,
    String? shippingAddressId,
    String? courierName,
    double shippingCostIdr = 0.0,
    String? offerId,
    String fulfillmentMethod = 'DELIVERY',
    String? codSpotId,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'productId': productId,
        'currencyUsed': currencyUsed ?? 'IDR',
        'shippingCostIdr': shippingCostIdr,
        'fulfillmentMethod': fulfillmentMethod,
      };

      if (voucherCode != null && voucherCode.isNotEmpty) {
        body['voucherCode'] = voucherCode;
      }
      if (shippingAddressId != null) {
        body['shippingAddressId'] = shippingAddressId;
      }
      if (courierName != null) {
        body['courierName'] = courierName;
      }
      if (offerId != null) {
        body['offerId'] = offerId;
      }
      if (codSpotId != null) body['codSpotId'] = codSpotId;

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

  Future<void> scanCodPayment(String orderId, String token) async {
    await ApiService.post('${ApiConstants.orders}/$orderId/cod/qr-scan', body: {'token': token});
    await loadOrders();
    await loadWalletTransactions();
  }

  Future<Map<String, dynamic>> getCodPaymentQr(String orderId) async {
    return await ApiService.post('${ApiConstants.orders}/$orderId/cod/confirm-payment') as Map<String, dynamic>;
  }

  Future<void> confirmCod(String orderId) async {
    await ApiService.post('${ApiConstants.orders}/$orderId/cod/confirm');
    await loadOrders();
    await loadWalletTransactions();
  }

  Future<void> proposeCodMeetup(
    String orderId,
    String codSpotId,
    DateTime scheduledAt,
  ) async {
    await ApiService.post(
      '${ApiConstants.orders}/$orderId/cod/meetup',
      body: {
        'codSpotId': codSpotId,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      },
    );
    await loadOrders();
  }

  Future<void> acceptCodMeetup(String orderId) async {
    await ApiService.post('${ApiConstants.orders}/$orderId/cod/meetup/accept');
    await loadOrders();
  }

  Future<void> acceptDeliveryOrder(String orderId) async {
    await ApiService.post('${ApiConstants.orders}/$orderId/accept');
    await loadOrders();
  }

  Future<void> uploadDeliveredProof(String orderId, File file) async {
    await ApiService.postMultipart('${ApiConstants.orders}/$orderId/delivered-proof', fileFieldName: 'proof', file: file);
    await loadOrders();
  }

  Future<void> uploadCodProof(String orderId, File file) async {
    await ApiService.postMultipart('${ApiConstants.orders}/$orderId/cod/proof', fileFieldName: 'proof', file: file);
    await loadOrders();
  }

  Future<void> reportCodNoShow(String orderId) async {
    await ApiService.post('${ApiConstants.orders}/$orderId/cod/report-no-show');
    await loadOrders();
  }

  /// Pay a won auction through Hearts Pay escrow.
  Future<Map<String, dynamic>> checkoutAuction({
    required String auctionId,
    String? currencyUsed,
    String? shippingAddressId,
    String? courierName,
    double shippingCostIdr = 0.0,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'currencyUsed': currencyUsed ?? 'IDR',
        'shippingCostIdr': shippingCostIdr,
      };
      if (shippingAddressId != null) body['shippingAddressId'] = shippingAddressId;
      if (courierName != null) body['courierName'] = courierName;

      final response = await ApiService.post(
        ApiConstants.auctionCheckout(auctionId),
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

  /// Seller Ships Order with Tracking Number & Packing Proof Safeguard (FR-50 & FR-59)
  Future<Map<String, dynamic>> shipOrder(
    String orderId,
    String trackingNumber, {
    File? packingProofFile,
    String? packingProofUrl,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      Map<String, dynamic> response;
      if (packingProofFile != null) {
        response = await ApiService.postMultipart(
          '${ApiConstants.orders}/$orderId/ship',
          fileFieldName: 'packingProof',
          file: packingProofFile,
          fields: {'trackingNumber': trackingNumber.trim()},
        ) as Map<String, dynamic>;
      } else {
        response = await ApiService.post(
          '${ApiConstants.orders}/$orderId/ship',
          body: {
            'trackingNumber': trackingNumber.trim(),
            'packingProofUrl': ?packingProofUrl,
          },
        ) as Map<String, dynamic>;
      }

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

  /// FR-52: Buyer files a complaint / dispute, freezing escrow
  Future<Map<String, dynamic>> disputeOrder(String orderId, String reason) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiService.post(
        '${ApiConstants.orders}/$orderId/dispute',
        body: {'reason': reason.trim()},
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

  /// FR-53: Two-Way C2C Review System (Rating 1-5 + Comment)
  Future<Map<String, dynamic>> submitReview({
    required String orderId,
    required int rating,
    required String comment,
    File? photoFile,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      Map<String, dynamic> response;
      if (photoFile != null) {
        response = await ApiService.postMultipart(
          '${ApiConstants.orders}/$orderId/review',
          fileFieldName: 'photo',
          file: photoFile,
          fields: {
            'rating': rating.toString(),
            'comment': comment.trim(),
          },
        ) as Map<String, dynamic>;
      } else {
        response = await ApiService.post(
          '${ApiConstants.orders}/$orderId/review',
          body: {
            'rating': rating,
            'comment': comment.trim(),
          },
        ) as Map<String, dynamic>;
      }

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

  /// FR-58: Bundle & Save Multi-item Checkout (10% Discount + 1x Shipping)
  Future<Map<String, dynamic>> bundleCheckout({
    required List<String> productIds,
    String? voucherCode,
    String? currencyUsed,
    String? shippingAddressId,
    String? courierName,
    double shippingCostIdr = 0.0,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'productIds': productIds,
        'currencyUsed': currencyUsed ?? 'IDR',
        'shippingCostIdr': shippingCostIdr,
      };

      if (voucherCode != null && voucherCode.isNotEmpty) {
        body['voucherCode'] = voucherCode;
      }
      if (shippingAddressId != null) {
        body['shippingAddressId'] = shippingAddressId;
      }
      if (courierName != null) {
        body['courierName'] = courierName;
      }

      final response = await ApiService.post(
        ApiConstants.bundleCheckout,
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
  Future<Map<String, dynamic>> cancelOrder(String orderId, {String? reason, bool isCod = false}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        isCod ? '${ApiConstants.orders}/$orderId/cod/cancel' : '${ApiConstants.orders}/$orderId/cancel',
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
