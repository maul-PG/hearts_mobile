import 'package:flutter/foundation.dart';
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

  /// Register new user
  Future<void> register({
    required String fullName,
    required String username,
    required String email,
    required String password,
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
          'password': password,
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
