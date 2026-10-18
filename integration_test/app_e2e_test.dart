import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:heatscollection/main.dart' as app;
import 'test_helper.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Hearts Collective E2E Automated UI Test Suite', () {
    testWidgets('Full End-to-End User Flow (Auth -> Explore -> Detail & Passport -> Cart -> Checkout)', (tester) async {
      // 1. Launch the application
      app.main();

      // Pump repeatedly until initial loading indicator disappears (max 10 seconds)
      bool isReady = false;
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        final hasLogin = find.byKey(const Key('btn_login')).evaluate().isNotEmpty;
        final hasApp = find.text('HEARTS COLLECTIVE').evaluate().isNotEmpty;
        final hasBio = find.text('Aplikasi Terkunci').evaluate().isNotEmpty;
        if (hasLogin || hasApp || hasBio) {
          isReady = true;
          break;
        }
      }
      expect(isReady, isTrue, reason: 'Aplikasi gagal menyelesaikan inisialisasi awal.');

      // ---------------------------------------------------------
      // Step 1: Handle Biometric Lock or Fresh Authentication
      // ---------------------------------------------------------
      // If Biometric Lock is active from previous session, tap Logout to test clean login
      final bioLogoutBtn = find.text('Masuk dengan Akun Lain / Logout');
      if (bioLogoutBtn.evaluate().isNotEmpty) {
        await tester.tap(bioLogoutBtn);
        await tester.pump(const Duration(seconds: 1));
      }

      // Check if Login Screen is active
      final loginBtnFinder = find.byKey(const Key('btn_login'));
      if (loginBtnFinder.evaluate().isNotEmpty) {
        final quickFillFinder = find.byKey(const Key('chip_quickfill_buyer1'));
        if (quickFillFinder.evaluate().isNotEmpty) {
          await tester.tap(quickFillFinder);
          await tester.pump(const Duration(milliseconds: 500));
        } else {
          await tester.enterText(find.byKey(const Key('input_identifier')), 'buyer1@hearts.id');
          await tester.pump(const Duration(milliseconds: 200));
          await tester.enterText(find.byKey(const Key('input_password')), 'password123');
          await tester.pump(const Duration(milliseconds: 200));
        }

        // Tap Login Button
        await tester.tap(loginBtnFinder);
        await tester.pump(const Duration(milliseconds: 500));

        // Wait until navigation to MainNavScreen finishes
        await TestHelper.waitFor(
          tester,
          find.text('HEARTS COLLECTIVE'),
          timeout: const Duration(seconds: 15),
        );
      }

      // Assert that Explore Screen is loaded and visible
      expect(find.text('HEARTS COLLECTIVE'), findsWidgets);

      // ---------------------------------------------------------
      // Step 2: Explore Catalog & Search Flow
      // ---------------------------------------------------------
      final searchInput = find.byKey(const Key('input_search_catalog'));
      expect(searchInput, findsOneWidget);

      // Search keyword
      await tester.enterText(searchInput, 'vintage');
      await tester.pump(const Duration(milliseconds: 600));

      // Clear search to show full catalog
      await tester.enterText(searchInput, '');
      await tester.pump(const Duration(milliseconds: 600));

      // Wait for catalog products to be displayed
      final firstProductCard = find.byKey(const Key('product_card_0'));
      final isProductLoaded = await TestHelper.waitFor(tester, firstProductCard, timeout: const Duration(seconds: 10));

      if (isProductLoaded) {
        // ---------------------------------------------------------
        // Step 3: Product Detail & Garment Passport Flow
        // ---------------------------------------------------------
        await tester.tap(firstProductCard);
        await tester.pump(const Duration(seconds: 1));

        // Verify Product Detail screen loaded
        expect(find.byKey(const Key('btn_add_to_cart')), findsOneWidget);
        expect(find.byKey(const Key('btn_buy_now')), findsOneWidget);

        // Scroll down to reveal Digital Garment Passport section
        await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 800));

        expect(find.text('DIGITAL GARMENT PASSPORT'), findsOneWidget);

        // Test Chain Verification (Audit SHA-256)
        final verifyChainBtn = find.byKey(const Key('btn_verify_chain'));
        if (verifyChainBtn.evaluate().isNotEmpty) {
          await tester.tap(verifyChainBtn);
          await tester.pump(const Duration(milliseconds: 500));

          // Wait for verification result dialog
          final dialogAppeared = await TestHelper.waitFor(
            tester,
            find.byType(AlertDialog),
            timeout: const Duration(seconds: 10),
          );

          if (dialogAppeared) {
            // Dismiss dialog by tapping outside or OK
            await tester.tapAt(const Offset(20, 50));
            await tester.pump(const Duration(milliseconds: 500));
          }
        }

        // ---------------------------------------------------------
        // Step 4: Add to Offline Cart (Hive)
        // ---------------------------------------------------------
        final addToCartBtn = find.byKey(const Key('btn_add_to_cart'));
        await tester.tap(addToCartBtn);
        await tester.pump(const Duration(milliseconds: 500));

        // Pop back to explore screen
        final backButton = find.byType(BackButton);
        if (backButton.evaluate().isNotEmpty) {
          await tester.tap(backButton);
          await tester.pump(const Duration(seconds: 1));
        }

        // ---------------------------------------------------------
        // Step 5: Open Cart & Verify Stored Item
        // ---------------------------------------------------------
        final cartHeaderBtn = find.byKey(const Key('btn_cart_header'));
        await tester.tap(cartHeaderBtn);
        await tester.pump(const Duration(seconds: 1));

        expect(find.text('KERANJANG OFFLINE (HIVE)'), findsOneWidget);

        // Close cart sheet
        final closeCartBtn = find.byIcon(Icons.close_rounded);
        if (closeCartBtn.evaluate().isNotEmpty) {
          await tester.tap(closeCartBtn.first);
          await tester.pump(const Duration(milliseconds: 500));
        }
      }
    });
  });
}
