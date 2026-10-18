import 'package:flutter_test/flutter_test.dart';

class TestHelper {
  /// Pumps and settles with a fallback duration for animations/tickers.
  static Future<void> pumpUntilSettled(
    WidgetTester tester, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (!tester.binding.hasScheduledFrame) {
        break;
      }
    }
  }

  /// Waits until a finder appears on screen within timeout.
  static Future<bool> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  /// Taps on a widget identified by [finder] safely.
  static Future<void> safeTap(WidgetTester tester, Finder finder) async {
    expect(finder, findsOneWidget);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }
}
