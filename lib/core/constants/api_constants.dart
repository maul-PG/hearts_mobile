class ApiConstants {
  /// Option A (Default): ADB Reverse via USB / Desktop / iOS
  /// When USB cable is connected and `adb reverse tcp:3000 tcp:3000` is run,
  /// the phone accesses the laptop directly via http://127.0.0.1:3000.
  ///
  /// Option B: Wi-Fi LAN IP (e.g., 'http://192.168.1.6:3000') if wireless.
  /// Dev only — override via dart-define: --dart-define=API_BASE_URL=http://127.0.0.1:3000
  static const String lanWifiUrl = 'http://192.168.1.6:3000';
  static const String _renderUrl = 'https://hearts-api.onrender.com';

  /// Override at build time:
  /// `flutter build apk --dart-define=API_BASE_URL=http://127.0.0.1:3000`
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Toggle this boolean:
  /// - `true`: Uses ADB reverse (`127.0.0.1:3000`) for Physical USB phone, Desktop, Web.
  /// - `false`: Uses Android Emulator alias (`10.0.2.2:3000`).
  static const bool isUsingPhysicalPhoneUsb = true;

  // Base server URL based on platform & environment
  static String get baseUrl {
    final envBaseUrl = _envBaseUrl.trim();
    if (envBaseUrl.isNotEmpty) {
      return envBaseUrl.endsWith('/')
          ? envBaseUrl.substring(0, envBaseUrl.length - 1)
          : envBaseUrl;
    }
    return _renderUrl;
  }

  // Endpoints
  static const String authRegister = '/api/auth/register';
  static const String authLogin = '/api/auth/login';
  static const String authLogout = '/api/auth/logout';
  static const String authOtpSend = '/api/auth/otp/send';
  static const String authPasswordReset = '/api/auth/password/reset';
  static const String authChangePassword = '/api/auth/change-password';
  static const String usersMe = '/api/users/me';
  static const String usersProfile = '/api/users/profile';
  static const String userNotifications = '/api/users/notifications';
  static String publicProfile(String userId) => '/api/users/$userId/public-profile';
  static const String usersKycVerify = '/api/users/kyc/verify';
  static const String walletTopup = '/api/users/wallet/topup';
  static const String walletWithdraw = '/api/users/wallet/withdraw';
  static const String walletTransactions = '/api/users/wallet/transactions';
  static const String userAddresses = '/api/users/addresses';
  static const String products = '/api/products';
  static const String myListings = '/api/products/my-listings';
  static const String randomRoulette = '/api/products/random-roulette';
  static const String syncCart = '/api/products/sync-cart';
  static const String orders = '/api/orders';
  static const String myOrders = '/api/orders/my-orders';
  static const String checkout = '/api/orders/checkout';
  static const String safeCodSpots = '/api/utils/safe-cod-spots';
  static const String bundleCheckout = '/api/orders/bundle-checkout';
  static const String blockchainVerify = '/api/blockchain';
  static const String aiGenerateListing = '/api/ai/generate-listing';
  static const String aiPriceEstimate = '/api/ai/price-estimate';
  static const String aiStylistChat = '/api/ai/stylist-chat';
  static const String aiVisualSearch = '/api/ai/visual-search';
  static const String gameStart = '/api/game/start';
  static const String gameClaim = '/api/game/claim-reward';
  static const String styleReward = '/api/game/style-reward';
  static const String gameStatus = '/api/game/status';
  static const String gameVouchers = '/api/game/vouchers';
  static const String utilsMeta = '/api/utils/meta';
  static const String pamFeedback = '/api/pam-feedback';
  static const String pamFeedbackSync = '/api/pam-feedback/sync';
  static const String chatConversations = '/api/chat/conversations';
  static const String auctions = '/api/auctions';
  static const String myAuctions = '/api/auctions/my-auctions';
  static const String myBids = '/api/auctions/my-bids';
  static String auctionDetail(String id) => '/api/auctions/$id';
  static String auctionBids(String id) => '/api/auctions/$id/bids';
  static String auctionCheckout(String id) => '/api/auctions/$id/checkout';
  static String auctionResubmit(String id) => '/api/auctions/$id/resubmit';
  static String auctionByProduct(String productId) =>
      '/api/auctions/product/$productId';
  static String productRequestAuction(String productId) =>
      '/api/products/$productId/request-auction';
  static const String adminStats = '/api/admin/stats';
  static const String adminAuctions = '/api/admin/auctions';
  static const String adminUsers = '/api/admin/users';
  static const String adminDisputes = '/api/admin/orders/disputes';
  static const String adminEscrow = '/api/admin/escrow';
  static const String adminSafeCodSpots = '/api/admin/safe-cod-spots';
  static String adminAuctionAction(String id) => '/api/admin/auctions/$id';

  // Indonesian Region API (Emsifa Public Open API)
  static const String emsifaProvinces =
      'https://emsifa.github.io/api-wilayah-indonesia/api/provinces.json';
  static String emsifaRegencies(String provinceId) =>
      'https://emsifa.github.io/api-wilayah-indonesia/api/regencies/$provinceId.json';
  static String emsifaDistricts(String regencyId) =>
      'https://emsifa.github.io/api-wilayah-indonesia/api/districts/$regencyId.json';

  // QR Code Generator API
  static String qrCodeUrl(String payload, {int size = 250}) =>
      'https://api.qrserver.com/v1/create-qr-code/?size=${size}x$size&data=${Uri.encodeComponent(payload)}';

  // GitHub Public-APIs: Live Exchange Rate API (Open Access)
  static const String publicExchangeRateApi =
      'https://open.er-api.com/v6/latest/IDR';
  static const String publicExchangeRateApiFallback =
      'https://api.exchangerate-api.com/v4/latest/IDR';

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
