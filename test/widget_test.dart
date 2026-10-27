import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/core/theme/app_theme.dart';
import 'package:heatscollection/core/utils/currency_converter.dart';
import 'package:heatscollection/core/utils/time_converter.dart';
import 'package:heatscollection/screens/splash/splash_screen.dart';
import 'package:heatscollection/widgets/app_ui.dart';

void main() {
  test('CurrencyConverter formats IDR correctly', () {
    final formatted = CurrencyConverter.format(1250000.0, currency: 'IDR');
    expect(formatted.contains('1.250.000'), isTrue);
  });

  test('CurrencyConverter formats all 4 currencies', () {
    const double idr = 1000000.0;
    final usd = CurrencyConverter.format(idr, currency: 'USD');
    final gbp = CurrencyConverter.format(idr, currency: 'GBP');
    final eur = CurrencyConverter.format(idr, currency: 'EUR');

    expect(usd.contains(r'$'), isTrue);
    expect(gbp.contains('£'), isTrue);
    expect(eur.contains('€'), isTrue);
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

  test('ApiConstants.resolveImageUrl handles relative and absolute URLs', () {
    final full = ApiConstants.resolveImageUrl('https://example.com/photo.jpg');
    expect(full, 'https://example.com/photo.jpg');

    final relative = ApiConstants.resolveImageUrl('/uploads/sample.jpg');
    expect(relative.contains('/uploads/sample.jpg'), isTrue);
    expect(relative.startsWith('http'), isTrue);
  });

  testWidgets('SplashScreen choreographs 3-act motion on empty gradient canvas', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(autoNavigate: false),
      ),
    );

    expect(find.text('Hearts Collective'), findsOneWidget);
    expect(find.text('Preloved, reloved'), findsOneWidget);
    expect(find.text('Menyiapkan kanvas...'), findsOneWidget);
    expect(find.byKey(const Key('splash_loading_indicator')), findsOneWidget);

    // Act 2 mid-flight (~1600ms)
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Memuat koleksi terkurasi...'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);

    // Act 3 bow release & settled state (~3400ms total)
    await tester.pump(const Duration(milliseconds: 1850));
    expect(find.text('Siap dijelajahi'), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('splash_loading_indicator')),
    );
    expect(progress.value, closeTo(1.0, 0.01));
  });

  testWidgets('BrandedLoader renders gradient canvas, Cupid mark, and label', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BrandedLoader(label: 'Memuat sesi...'),
        ),
      ),
    );

    expect(find.text('Memuat sesi...'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
    await tester.pumpAndSettle();
  });
}
