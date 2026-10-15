import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityProvider with ChangeNotifier {
  bool _isOffline = false;
  late StreamSubscription<List<ConnectivityResult>> _subscription;

  bool get isOffline => _isOffline;

  ConnectivityProvider() {
    _initConnectivity();
    _subscription = Connectivity().onConnectivityChanged.listen(_updateConnectionStatus);
  }

  Future<void> _initConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _updateConnectionStatus(results);
    } catch (e) {
      _isOffline = false;
    }
  }

  void _updateConnectionStatus(List<ConnectivityResult> results) {
    final bool offline = results.isEmpty || results.contains(ConnectivityResult.none);
    if (_isOffline != offline) {
      _isOffline = offline;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
