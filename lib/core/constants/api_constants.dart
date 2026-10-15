import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConstants {
  /// Option A (Default): ADB Reverse via USB / Desktop / iOS
  /// When USB cable is connected and `adb reverse tcp:3000 tcp:3000` is run,
  /// the phone accesses the laptop directly via http://127.0.0.1:3000.
  ///
  /// Option B: Wi-Fi LAN IP (e.g., 'http://192.168.1.6:3000') if wireless.
  static const String _adbReverseOrLocalhost = 'http://127.0.0.1:3000';
  static const String _emulatorUrl = 'http://10.0.2.2:3000';
  static const String lanWifiUrl = 'http://192.168.1.6:3000';

  /// Toggle this boolean:
  /// - `true`: Uses ADB reverse (`127.0.0.1:3000`) for Physical USB phone, Desktop, Web.
  /// - `false`: Uses Android Emulator alias (`10.0.2.2:3000`).
  static const bool isUsingPhysicalPhoneUsb = true;

  // Base server URL based on platform & environment
  static String get baseUrl {
    if (kIsWeb) {
      return _adbReverseOrLocalhost;
    }
    if (Platform.isAndroid) {
      if (isUsingPhysicalPhoneUsb) {
        return _adbReverseOrLocalhost; // Works with: adb reverse tcp:3000 tcp:3000
      }
      return _emulatorUrl;
    }
    return _adbReverseOrLocalhost;
  }

  // Endpoints
  static const String authRegister = '/api/auth/register';
  static const String authLogin = '/api/auth/login';
  static const String authLogout = '/api/auth/logout';
  static const String usersMe = '/api/users/me';
  static const String usersProfile = '/api/users/profile';
  static const String walletTopup = '/api/users/wallet/topup';
  static const String walletTransactions = '/api/users/wallet/transactions';
  static const String products = '/api/products';
  static const String randomRoulette = '/api/products/random-roulette';
  static const String syncCart = '/api/products/sync-cart';
  static const String orders = '/api/orders';
  static const String myOrders = '/api/orders/my-orders';
  static const String checkout = '/api/orders/checkout';
  static const String blockchainVerify = '/api/blockchain';
  static const String aiGenerateListing = '/api/ai/generate-listing';
  static const String aiStylistChat = '/api/ai/stylist-chat';
  static const String gameStart = '/api/game/start';
  static const String gameClaim = '/api/game/claim-reward';
  static const String utilsMeta = '/api/utils/meta';
  static const String pamFeedback = '/api/pam-feedback';
  static const String pamFeedbackSync = '/api/pam-feedback/sync';

  // Fallback Foreign Exchange rates (1 IDR = X foreign currency)
  static const Map<String, double> defaultFxRates = {
    'IDR': 1.0,
    'USD': 0.000064,
    'GBP': 0.000050,
    'EUR': 0.000059,
  };

  /// Resolves image path into fully qualified URL for CachedNetworkImage
  static String resolveImageUrl(String? path) {
    if (path == null || path.isEmpty) {
      return 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800';
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    if (path.startsWith('/')) {
      return '$baseUrl$path';
    }
    return '$baseUrl/$path';
  }
}
