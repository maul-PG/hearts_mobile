import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/theme/app_theme.dart';
import 'package:heatscollection/core/utils/currency_converter.dart';
import 'package:heatscollection/core/utils/time_converter.dart';

void main() {
  test('CurrencyConverter formats IDR correctly', () {
    final formatted = CurrencyConverter.format(1250000.0, currency: 'IDR');
    expect(formatted.contains('1.250.000'), isTrue);
  });

  test('TimeConverter converts to 4 timezones', () {
    final utc = DateTime.utc(2026, 10, 15, 12, 0);
    final zones = TimeConverter.formatIn4Timezones(utc);

    expect(zones.containsKey('WIB'), isTrue);
    expect(zones.containsKey('WITA'), isTrue);
    expect(zones.containsKey('WIT'), isTrue);
    expect(zones.containsKey('London'), isTrue);
  });

  test('AppColors matches Vestiaire Collective Palette', () {
    expect(AppColors.primary, const Color(0xFF1E1E1E));
    expect(AppColors.tertiary, const Color(0xFFDB2124));
    expect(AppColors.surface, const Color(0xFFF5F5F2));
  });
}
