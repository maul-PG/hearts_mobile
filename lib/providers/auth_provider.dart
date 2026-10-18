import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/services/biometric_service.dart';
import '../core/services/hive_service.dart';

class AuthProvider with ChangeNotifier {
  Map<String, dynamic>? _currentUser;
  bool _isLoading = false;
  bool _isInitializing = true;
  bool _isAuthenticated = false;
  bool _isBiometricLocked = false;
  bool _biometricEnabled = false;

  Map<String, dynamic>? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  bool get isAuthenticated => _isAuthenticated;
  bool get isBiometricLocked => _isBiometricLocked;
  bool get biometricEnabled => _biometricEnabled;
  bool get isVacationMode => _currentUser?['isVacationMode'] == true;
  String? get vacationMessage => _currentUser?['vacationMessage'] as String?;
  double get sellerRating => (_currentUser?['sellerRating'] as num?)?.toDouble() ?? 5.0;
  int get totalReviews => (_currentUser?['totalReviews'] as num?)?.toInt() ?? 0;
  String? get bio => _currentUser?['bio'] as String?;

  AuthProvider() {
    initAuth();
  }

  /// Checks stored JWT token and initiates biometric lock or offline profile
  Future<void> initAuth() async {
    _isInitializing = true;
    notifyListeners();

    try {
      final token = await ApiService.getToken();
      _biometricEnabled = HiveService.isBiometricEnabled();

      if (token != null && token.isNotEmpty) {
        // If biometric lock is enabled, lock app until verified
        if (_biometricEnabled) {
          _isBiometricLocked = true;
        }

        // 1. Load offline cached profile first for instant load
        final cachedUser = HiveService.getUserCache();
        if (cachedUser != null) {
          _currentUser = cachedUser;
          _isAuthenticated = true;
          notifyListeners();
        }

        // 2. Fetch fresh user data from server if online
        try {
          final data = await ApiService.get(ApiConstants.usersMe) as Map<String, dynamic>?;
          if (data != null) {
            _currentUser = data;
            _isAuthenticated = true;
            _biometricEnabled = data['biometricEnabled'] ?? _biometricEnabled;
            await HiveService.saveUserCache(data);
            await HiveService.setBiometricEnabled(_biometricEnabled);
          }
        } on ApiException catch (e) {
          if (e.statusCode == 401) {
            await logout();
          }
        } catch (_) {
          // Offline network error: retain cached profile
        }
      }
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  /// Unlocks app with biometric fingerprint / Face ID
  Future<bool> unlockBiometric() async {
    final success = await BiometricService.authenticate(
      reason: 'Pindai sidik jari atau wajah untuk membuka Hearts Collective',
    );

    if (success) {
      _isBiometricLocked = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Login with email or username
  Future<void> login({
    required String identifier,
    required String password,
    String? deviceName,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.authLogin,
        body: {
          'identifier': identifier.trim(),
          'password': password,
          'deviceName': deviceName ?? 'Flutter Mobile App',
        },
      ) as Map<String, dynamic>;

      final token = response['token'] as String;
      final user = response['user'] as Map<String, dynamic>;

      await ApiService.saveToken(token);
      await HiveService.saveUserCache(user);

      _currentUser = user;
      _isAuthenticated = true;
      _isBiometricLocked = false;
      _biometricEnabled = user['biometricEnabled'] ?? false;
      await HiveService.setBiometricEnabled(_biometricEnabled);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Send OTP to phone or email (FR-42, FR-44)
  Future<Map<String, dynamic>> sendOtp({
    required String target,
    required String purpose,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.authOtpSend,
        body: {
          'target': target.trim(),
          'purpose': purpose,
        },
      ) as Map<String, dynamic>;
      return response;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Register new user with verified OTP (FR-42)
  Future<void> register({
    required String fullName,
    required String username,
    required String email,
    required String phone,
    required String password,
    required String otpCode,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.authRegister,
        body: {
          'fullName': fullName.trim(),
          'username': username.trim().toLowerCase(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
          'password': password,
          'otpCode': otpCode.trim(),
        },
      ) as Map<String, dynamic>;

      final token = response['token'] as String;
      final user = response['user'] as Map<String, dynamic>;

      await ApiService.saveToken(token);
      await HiveService.saveUserCache(user);

      _currentUser = user;
      _isAuthenticated = true;
      _isBiometricLocked = false;
      _biometricEnabled = false;
      await HiveService.setBiometricEnabled(false);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Reset forgotten password with OTP (FR-44)
  Future<String> resetPassword({
    required String target,
    required String otpCode,
    required String newPassword,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.post(
        ApiConstants.authPasswordReset,
        body: {
          'target': target.trim(),
          'otpCode': otpCode.trim(),
          'newPassword': newPassword,
        },
      ) as Map<String, dynamic>;

      return response['message'] as String? ?? 'Kata sandi berhasil diperbarui.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Authentic Google Sign-In with ID Token & Verification (FR-68)
  Future<void> loginWithGoogle() async {
    _isLoading = true;
    notifyListeners();

    try {
      GoogleSignInAccount? account;
      bool isPlatformError = false;

      try {
        final GoogleSignIn googleSignIn = GoogleSignIn(
          scopes: ['email', 'profile'],
        );
        account = await googleSignIn.signIn();
      } catch (signInErr) {
        debugPrint('Google Sign-In interactive attempt exception: $signInErr');
        isPlatformError = true;
      }

      // If user cancelled the dialog explicitly or platform without GMS
      if (account == null) {
        if (isPlatformError) {
          // Graceful fallback to dev Google account if Google Play Services is missing
          await googleLogin();
        }
        return;
      }

      final GoogleSignInAuthentication auth = await account.authentication;
      final String? idToken = auth.idToken;
      final String? accessToken = auth.accessToken;

      final body = <String, dynamic>{
        'email': account.email,
        'fullName': account.displayName ?? 'Google User',
        'avatarUrl': account.photoUrl,
        'deviceName': 'Google Mobile Client',
      };
      if (idToken != null && idToken.isNotEmpty) {
        body['idToken'] = idToken;
      }
      if (accessToken != null && accessToken.isNotEmpty) {
        body['accessToken'] = accessToken;
      }

      final response = await ApiService.post(
        ApiConstants.authGoogle,
        body: body,
      ) as Map<String, dynamic>;

      final token = response['token'] as String;
      final user = response['user'] as Map<String, dynamic>;

      await ApiService.saveToken(token);
      await HiveService.saveUserCache(user);

      _currentUser = user;
      _isAuthenticated = true;
      _isBiometricLocked = false;
      _biometricEnabled = user['biometricEnabled'] ?? false;
      await HiveService.setBiometricEnabled(_biometricEnabled);
    } catch (e) {
      if (e.toString().contains('sign_in_canceled') ||
          e.toString().contains('CANCELED') ||
          e.toString().contains('canceled')) {
        // User cancelled peacefully, do not propagate error
        return;
      }
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// One-touch Google Sign-In Simulator (FR-45)
  Future<void> googleLogin({
    String? email,
    String? fullName,
    String? avatarUrl,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'deviceName': 'Google Sign-In Mobile Simulator',
      };
      if (email != null) body['email'] = email;
      if (fullName != null) body['fullName'] = fullName;
      if (avatarUrl != null) body['avatarUrl'] = avatarUrl;

      final response = await ApiService.post(
        ApiConstants.authGoogleLogin,
        body: body,
      ) as Map<String, dynamic>;

      final token = response['token'] as String;
      final user = response['user'] as Map<String, dynamic>;

      await ApiService.saveToken(token);
      await HiveService.saveUserCache(user);

      _currentUser = user;
      _isAuthenticated = true;
      _isBiometricLocked = false;
      _biometricEnabled = user['biometricEnabled'] ?? false;
      await HiveService.setBiometricEnabled(_biometricEnabled);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Verify Seller KYC Document via Gemini AI Vision (FR-43)
  Future<Map<String, dynamic>> verifyKyc(File documentFile) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.postMultipart(
        ApiConstants.usersKycVerify,
        fileFieldName: 'document',
        file: documentFile,
      ) as Map<String, dynamic>;

      if (response['user'] != null) {
        _currentUser = response['user'] as Map<String, dynamic>;
        await HiveService.saveUserCache(_currentUser!);
      } else if (response['isKycVerified'] == true) {
        _currentUser = Map<String, dynamic>.from(_currentUser ?? {});
        _currentUser!['isKycVerified'] = true;
        if (response['kycDocumentUrl'] != null) {
          _currentUser!['kycDocumentUrl'] = response['kycDocumentUrl'];
        }
        await HiveService.saveUserCache(_currentUser!);
      }

      return response;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Toggle biometric authentication setting
  Future<void> toggleBiometric(bool enabled) async {
    _biometricEnabled = enabled;
    await HiveService.setBiometricEnabled(enabled);
    notifyListeners();

    try {
      await ApiService.put(
        ApiConstants.usersProfile,
        body: {'biometricEnabled': enabled},
      );
    } catch (_) {
      // Retain local setting if server offline
    }
  }

  /// Toggle seller vacation mode (FR-60)
  Future<void> toggleVacationMode(bool enabled, {String? message}) async {
    if (_currentUser != null) {
      _currentUser = Map<String, dynamic>.from(_currentUser!);
      _currentUser!['isVacationMode'] = enabled;
      _currentUser!['vacationMessage'] = message;
      await HiveService.saveUserCache(_currentUser!);
      notifyListeners();
    }

    try {
      final res = await ApiService.put(
        ApiConstants.usersProfile,
        body: {
          'isVacationMode': enabled,
          'vacationMessage': ?message,
        },
      ) as Map<String, dynamic>?;

      if (res != null && res['user'] != null) {
        _currentUser = res['user'] as Map<String, dynamic>;
        await HiveService.saveUserCache(_currentUser!);
        notifyListeners();
      }
    } catch (_) {
      // Retain local setting if offline
    }
  }

  /// Update user profile (FR-64): fullName, phone, bio
  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? bio,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final body = <String, dynamic>{};
      if (fullName != null) body['fullName'] = fullName.trim();
      if (phone != null) body['phone'] = phone.trim();
      if (bio != null) body['bio'] = bio.trim();

      final res = await ApiService.put(
        ApiConstants.usersProfile,
        body: body,
      ) as Map<String, dynamic>?;

      if (res != null && res['user'] != null) {
        _currentUser = Map<String, dynamic>.from(res['user'] as Map);
        await HiveService.saveUserCache(_currentUser!);
        notifyListeners();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logout and revoke session
  Future<void> logout() async {
    try {
      await ApiService.post(ApiConstants.authLogout);
    } catch (_) {}

    await ApiService.deleteToken();
    await HiveService.clearUserCache();

    _currentUser = null;
    _isAuthenticated = false;
    _isBiometricLocked = false;
    notifyListeners();
  }
}
