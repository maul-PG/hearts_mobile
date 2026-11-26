import 'package:shared_preferences/shared_preferences.dart';

/// Stores strictly non-sensitive UI/user preferences in [SharedPreferences].
///
/// Sensitive credentials such as JWT tokens and AES keys remain exclusively
/// in [FlutterSecureStorage].
class PreferencesService {
  static SharedPreferences? _prefs;

  static const String _currencyPrefix = 'pref_currency_';
  static const String _dropRemindersKey = 'pref_scheduled_drop_ids';

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static String? getSelectedCurrency(String userId) {
    return _prefs?.getString('$_currencyPrefix$userId');
  }

  static Future<void> setSelectedCurrency(
    String userId,
    String currency,
  ) async {
    await init();
    await _prefs?.setString('$_currencyPrefix$userId', currency);
  }

  static Future<void> clearUserPreferences(String userId) async {
    await _prefs?.remove('$_currencyPrefix$userId');
  }

  static List<String> getScheduledDropIds() {
    return _prefs?.getStringList(_dropRemindersKey) ?? const [];
  }

  static bool isDropReminderActive(String productKey) {
    return getScheduledDropIds().contains(productKey);
  }

  static Future<void> markDropReminderActive(String productKey) async {
    if (productKey.isEmpty) return;
    await init();
    final current = List<String>.from(getScheduledDropIds());
    if (!current.contains(productKey)) {
      current.add(productKey);
      await _prefs?.setStringList(_dropRemindersKey, current);
    }
  }
}
