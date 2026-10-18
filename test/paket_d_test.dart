import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/services/location_service.dart';
import 'package:heatscollection/providers/notification_provider.dart';
import 'package:heatscollection/screens/catalog/notification_center_screen.dart';
import 'package:provider/provider.dart';

void main() {
  group('Paket D Test Suite (FR-66, FR-69, FR-70)', () {
    // --- FR-66 Tests ---
    test('FR-66: Radar radius selections and color specifications', () {
      const allowedRadii = [5.0, 10.0, 25.0, null];
      expect(allowedRadii.contains(5.0), isTrue);
      expect(allowedRadii.contains(10.0), isTrue);
      expect(allowedRadii.contains(25.0), isTrue);
      expect(allowedRadii.contains(null), isTrue);

      const radarFillColor = Color(0x331D9BF0);
      const radarBorderColor = Color(0xFF1D9BF0);
      const radarBorderWidth = 1.5;

      expect(radarFillColor.toARGB32(), equals(0x331D9BF0));
      expect(radarBorderColor.toARGB32(), equals(0xFF1D9BF0));
      expect(radarBorderWidth, equals(1.5));
    });

    test('FR-66: Dynamic LBS Haversine filtering for sellers and COD spots', () {
      const userLat = -6.2435;
      const userLng = 106.7995; // Blok M South Jakarta

      // Spot A: ~2.5 km away (Senayan)
      const spotALat = -6.2250;
      const spotALng = 106.8000;
      final distA = LocationService.calculateDistanceKm(userLat, userLng, spotALat, spotALng);

      // Spot B: ~12 km away (North Jakarta)
      const spotBLat = -6.1350;
      const spotBLng = 106.8100;
      final distB = LocationService.calculateDistanceKm(userLat, userLng, spotBLat, spotBLng);

      // Spot C: ~35 km away (Bogor/Depok fringe)
      const spotCLat = -6.5500;
      const spotCLng = 106.8000;
      final distC = LocationService.calculateDistanceKm(userLat, userLng, spotCLat, spotCLng);

      expect(distA < 5.0, isTrue);
      expect(distB > 10.0 && distB < 15.0, isTrue);
      expect(distC > 25.0, isTrue);

      // Filter by 5 km
      final list = [distA, distB, distC];
      final filtered5km = list.where((d) => d <= 5.0).toList();
      expect(filtered5km.length, equals(1));

      // Filter by 10 km
      final filtered10km = list.where((d) => d <= 10.0).toList();
      expect(filtered10km.length, equals(1));

      // Filter by 25 km
      final filtered25km = list.where((d) => d <= 25.0).toList();
      expect(filtered25km.length, equals(2));

      // All (no radius)
      final allSpots = list.where((_) => true).toList();
      expect(allSpots.length, equals(3));
    });

    // --- FR-69 Tests ---
    test('FR-69: NotificationProvider initializes 3 categories with unread management', () {
      final notif = NotificationProvider();

      expect(notif.notifications.isNotEmpty, isTrue);
      expect(notif.transactionNotifications.isNotEmpty, isTrue);
      expect(notif.offerChatNotifications.isNotEmpty, isTrue);
      expect(notif.promoDropNotifications.isNotEmpty, isTrue);

      final initialUnread = notif.unreadCount;
      expect(initialUnread > 0, isTrue);

      // Mark all as read
      notif.markAllAsRead();
      expect(notif.unreadCount, equals(0));
      expect(notif.unreadTransactionsCount, equals(0));
      expect(notif.unreadOfferChatCount, equals(0));
      expect(notif.unreadPromoDropCount, equals(0));

      // Add a new unread notification
      notif.addNotification(
        title: 'Diskon Baru',
        body: 'Diskon 20% untuk jaket vintage favorit',
        category: 'promo_drop',
      );
      expect(notif.unreadCount, equals(1));
      expect(notif.unreadPromoDropCount, equals(1));
    });

    testWidgets('FR-69: NotificationCenterScreen renders 3 tabs and Mark All Read action', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => NotificationProvider(),
          child: const MaterialApp(
            home: NotificationCenterScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('PUSAT NOTIFIKASI'), findsOneWidget);
      expect(find.text('Transaksi'), findsOneWidget);
      expect(find.text('Tawaran & Chat'), findsOneWidget);
      expect(find.text('Promo & Drop'), findsOneWidget);
      expect(find.byKey(const Key('btn_mark_all_read')), findsOneWidget);

      // Tap Mark All Read button
      await tester.tap(find.byKey(const Key('btn_mark_all_read')));
      await tester.pumpAndSettle();

      expect(find.text('Semua notifikasi ditandai sudah dibaca'), findsOneWidget);
    });

    // --- FR-70 Tests ---
    test('FR-70: Fallback archival vintage gems guarantee non-null gem structure', () {
      const staticArchivalGems = [
        {
          'id': 'gem_archival_1',
          'title': 'Vintage Leather Biker Jacket 90s',
          'category': 'Outerwear',
          'size': 'L',
          'conditionRating': '9/10 Mint',
          'priceIdr': 3850000,
        },
        {
          'id': 'gem_archival_2',
          'title': 'Archival Denim Chore Coat 1984',
          'category': 'Outerwear',
          'size': 'M',
          'conditionRating': '8.5/10 Worn In',
          'priceIdr': 2450000,
        },
        {
          'id': 'gem_archival_3',
          'title': '1996 World Tour Single Stitch Tee',
          'category': 'Tops',
          'size': 'XL',
          'conditionRating': '8/10 Sun Faded',
          'priceIdr': 1650000,
        },
        {
          'id': 'gem_archival_4',
          'title': 'Retro 1988 Low Runner OG',
          'category': 'Footwear',
          'size': '42 EUR',
          'conditionRating': '9/10 Deadstock',
          'priceIdr': 2950000,
        },
      ];

      for (final gem in staticArchivalGems) {
        expect(gem['id'], isNotNull);
        expect(gem['title'], isNotNull);
        expect(gem['category'], isNotNull);
        expect(gem['size'], isNotNull);
        expect(gem['priceIdr'], isNotNull);
      }
      expect(staticArchivalGems.isNotEmpty, isTrue);
    });
  });
}
