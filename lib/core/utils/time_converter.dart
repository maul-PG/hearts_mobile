import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class TimeConverter {
  static bool _initialized = false;

  static void initTimeZones() {
    if (!_initialized) {
      tz.initializeTimeZones();
      _initialized = true;
    }
  }

  /// Converts a UTC DateTime to 4 timezones: WIB, WITA, WIT, and London
  static Map<String, String> formatIn4Timezones(DateTime utcDateTime) {
    initTimeZones();

    final wibZone = tz.getLocation('Asia/Jakarta');
    final witaZone = tz.getLocation('Asia/Makassar');
    final witZone = tz.getLocation('Asia/Jayapura');
    final londonZone = tz.getLocation('Europe/London');

    final wib = tz.TZDateTime.from(utcDateTime, wibZone);
    final wita = tz.TZDateTime.from(utcDateTime, witaZone);
    final wit = tz.TZDateTime.from(utcDateTime, witZone);
    final london = tz.TZDateTime.from(utcDateTime, londonZone);

    final formatter = DateFormat('HH:mm');

    return {
      'WIB': '${formatter.format(wib)} WIB',
      'WITA': '${formatter.format(wita)} WITA',
      'WIT': '${formatter.format(wit)} WIT',
      'London': '${formatter.format(london)} London',
    };
  }
}
