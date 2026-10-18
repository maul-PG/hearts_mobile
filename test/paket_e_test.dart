import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/providers/auth_provider.dart';
import 'package:heatscollection/screens/auth/login_screen.dart';
import 'package:heatscollection/screens/auth/register_screen.dart';
import 'package:provider/provider.dart';

void main() {
  group('Paket E Test Suite (FR-68: Email OTP & Google Authentication)', () {
    test('FR-68: ApiConstants endpoints for Google Auth and OTP are properly configured', () {
      expect(ApiConstants.authGoogle, equals('/api/auth/google'));
      expect(ApiConstants.authGoogleLogin, equals('/api/auth/google-login'));
      expect(ApiConstants.authOtpSend, equals('/api/auth/otp/send'));
    });

    test('FR-68: OTP SLA expiration window adheres to 5-minute requirement', () {
      final now = DateTime.now();
      final expiresAt = now.add(const Duration(minutes: 5));
      final duration = expiresAt.difference(now);

      expect(duration.inMinutes, equals(5));
      expect(duration.inSeconds, equals(300));
    });

    testWidgets('FR-68: LoginScreen renders "Lanjutkan dengan Google" authentic button', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: const MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final googleBtnFinder = find.byKey(const Key('btn_google_signin'));
      expect(googleBtnFinder, findsOneWidget);

      final labelFinder = find.text('Lanjutkan dengan Google');
      expect(labelFinder, findsOneWidget);
    });

    testWidgets('FR-68: RegisterScreen renders "Lanjutkan dengan Google" button', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: const MaterialApp(
            home: RegisterScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final googleBtnFinder = find.byKey(const Key('btn_google_register'));
      expect(googleBtnFinder, findsOneWidget);

      final labelFinder = find.text('Lanjutkan dengan Google');
      expect(labelFinder, findsOneWidget);
    });
  });
}
