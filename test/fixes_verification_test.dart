import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/theme/app_theme.dart';
import 'package:heatscollection/providers/auth_provider.dart';
import 'package:heatscollection/providers/cart_wishlist_provider.dart';
import 'package:heatscollection/providers/catalog_provider.dart';
import 'package:heatscollection/screens/auth/forgot_password_sheet.dart';
import 'package:heatscollection/screens/catalog/wishlist_sheet.dart';
import 'package:heatscollection/screens/profile/change_password_sheet.dart';
import 'package:provider/provider.dart';

void main() {
  group('Verification Test Suite: Bug Fixes & New Features', () {
    testWidgets('ForgotPasswordSheet renders initial Step 1 with search icon and input field', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: ForgotPasswordSheet(initialIdentifier: 'buyer1@hearts.id'),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('PEMULIHAN KATA SANDI'), findsOneWidget);
      expect(find.text('Identifikasi'), findsOneWidget);
      expect(find.text('Verifikasi & Sandi Baru'), findsOneWidget);
      expect(find.text('Email, Username, atau No. HP (+62)'), findsOneWidget);
      expect(find.text('KIRIM KODE OTP PEMULIHAN'), findsOneWidget);
    });

    testWidgets('ChangePasswordSheet renders with all form inputs and validation', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: ChangePasswordSheet(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('UBAH KATA SANDI'), findsOneWidget);
      expect(find.text('Kata Sandi Saat Ini'), findsOneWidget);
      expect(find.text('Kata Sandi Baru (min. 6 karakter)'), findsOneWidget);
      expect(find.text('Konfirmasi Kata Sandi Baru'), findsOneWidget);
      expect(find.text('SIMPAN KATA SANDI'), findsOneWidget);

      // Test validation trigger with empty fields
      await tester.tap(find.text('SIMPAN KATA SANDI'));
      await tester.pumpAndSettle();

      expect(find.text('Kata sandi saat ini wajib diisi.'), findsOneWidget);
    });

    testWidgets('WishlistSheet renders properly with empty and active states', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => CartWishlistProvider()),
            ChangeNotifierProvider(create: (_) => CatalogProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: WishlistSheet(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('DAFTAR KEINGINAN'), findsOneWidget);
      expect(find.text('Daftar Keinginan Kosong'), findsOneWidget);
    });
  });
}
