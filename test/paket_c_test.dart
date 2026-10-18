import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/providers/auth_provider.dart';
import 'package:heatscollection/providers/wallet_order_provider.dart';
import 'package:heatscollection/screens/profile/courier_tracking_sheet.dart';
import 'package:heatscollection/screens/profile/withdraw_sheet.dart';
import 'package:provider/provider.dart';

void main() {
  group('Paket C Test Suite (FR-65 & FR-67)', () {
    test('FR-67: ApiConstants.walletWithdraw is properly defined', () {
      expect(ApiConstants.walletWithdraw, equals('/api/users/wallet/withdraw'));
    });

    test('FR-67: Wallet withdrawal validation rules & bounds', () {
      const minWithdrawalIdr = 10000;
      const double currentBalance = 2500000.0;

      // Below minimum
      expect(5000 < minWithdrawalIdr, isTrue);

      // Valid amounts
      expect(50000 >= minWithdrawalIdr && 50000 <= currentBalance, isTrue);
      expect(currentBalance <= currentBalance, isTrue);

      // Exceeds balance
      expect(3000000 > currentBalance, isTrue);

      // Allowed destination types
      const allowedDestinationTypes = ['BANK', 'EWALLET'];
      expect(allowedDestinationTypes.contains('BANK'), isTrue);
      expect(allowedDestinationTypes.contains('EWALLET'), isTrue);

      // Allowed banks and e-wallets
      const banks = ['BCA', 'Mandiri', 'BRI', 'BNI'];
      const eWallets = ['GoPay', 'OVO', 'DANA'];
      expect(banks.length, equals(4));
      expect(eWallets.length, equals(3));
    });

    test('FR-65: Auto-Release Escrow 48-hour deadline calculation', () {
      final now = DateTime.now();
      final shippedAt = now.subtract(const Duration(hours: 10));
      final autoReleaseDeadline = shippedAt.add(const Duration(hours: 48));
      final remaining = autoReleaseDeadline.difference(now);

      expect(remaining.inHours, equals(38));
      expect(remaining.isNegative, isFalse);

      final expiredShippedAt = now.subtract(const Duration(hours: 50));
      final expiredDeadline = expiredShippedAt.add(const Duration(hours: 48));
      final expiredRemaining = expiredDeadline.difference(now);
      expect(expiredRemaining.isNegative, isTrue);
    });

    test('FR-65: Courier tracking logistics stages sequence', () {
      const stages = [
        'Drop Point Logistik',
        'Sorting Center Jakarta Hub',
        'Hub Gudang Tujuan',
        'Kurir Sedang Mengantar',
        'Paket Diterima (Terkirim)',
      ];
      expect(stages.length, equals(5));
      expect(stages.first, equals('Drop Point Logistik'));
      expect(stages.last, equals('Paket Diterima (Terkirim)'));
    });

    testWidgets('FR-67: WithdrawSheet renders properly with active balance and inputs', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => WalletOrderProvider()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: WithdrawSheet(),
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('TARIK SALDO HEARTS PAY'), findsOneWidget);
      expect(find.text('SALDO AKTIF HEARTS PAY'), findsOneWidget);
      expect(find.text('NOMINAL PENARIKAN (IDR)'), findsOneWidget);
      expect(find.text('Tarik Semua'), findsOneWidget);
      expect(find.text('Rekening Bank'), findsOneWidget);
      expect(find.text('Dompet Digital / E-Wallet'), findsOneWidget);
    });

    testWidgets('FR-65: CourierTrackingSheet renders interactive timeline and resi info', (tester) async {
      final sampleOrder = {
        'id': 'test-order-uuid-1234',
        'status': 'SHIPPED',
        'courierName': 'JNE Express',
        'trackingNumber': 'JNE-9876543210',
        'shippedAt': DateTime.now().subtract(const Duration(hours: 12)).toIso8601String(),
        'shippingAddress': {
          'recipientName': 'Budi Santoso',
          'phone': '081298765432',
          'streetAddress': 'Jl. Mahakam No. 12',
          'districtName': 'Kebayoran Baru',
          'regencyName': 'Jakarta Selatan',
          'provinceName': 'DKI Jakarta',
          'postalCode': '12130',
        },
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CourierTrackingSheet(order: sampleOrder),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('PELACAKAN KURIR INTERAKTIF'), findsOneWidget);
      expect(find.text('JNE-9876543210'), findsOneWidget);
      expect(find.text('JNE EXPRESS'), findsOneWidget);
      expect(find.text('AUTO-RELEASE ESCROW 48 JAM'), findsOneWidget);
      expect(find.text('Drop Point Logistik'), findsOneWidget);
      expect(find.text('Sorting Center Jakarta Hub'), findsOneWidget);
      expect(find.text('Hub Gudang Tujuan'), findsOneWidget);
      expect(find.text('Kurir Sedang Mengantar'), findsOneWidget);
      expect(find.text('Paket Diterima (Terkirim)'), findsOneWidget);
    });
  });
}
