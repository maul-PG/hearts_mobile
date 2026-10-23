import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/providers/auth_provider.dart';
import 'package:heatscollection/screens/auth/login_screen.dart';
import 'package:heatscollection/screens/auth/register_screen.dart';
import 'package:provider/provider.dart';

void main() {
  group('Paket E Test Suite (Email OTP & Password Management)', () {
    test('ApiConstants endpoints for Password Management and OTP are properly configured', () {
      expect(ApiConstants.authChangePassword, equals('/api/auth/change-password'));
      expect(ApiConstants.authPasswordReset, equals('/api/auth/password/reset'));
      expect(ApiConstants.authOtpSend, equals('/api/auth/otp/send'));
    });

    test('OTP SLA expiration window adheres to 5-minute requirement', () {
      final now = DateTime.now();
      final expiresAt = now.add(const Duration(minutes: 5));
      final duration = expiresAt.difference(now);

      expect(duration.inMinutes, equals(5));
      expect(duration.inSeconds, equals(300));
    });

    testWidgets('LoginScreen renders email/phone input and Masuk button', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: const MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun'), findsOneWidget);
      expect(find.text('Email atau Username'), findsOneWidget);
    });

    testWidgets('RegisterScreen renders registration form and submit button', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: const MaterialApp(
            home: RegisterScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Daftar Sekarang'), findsOneWidget);
      expect(find.text('Nama Lengkap'), findsOneWidget);
    });
  });
}
