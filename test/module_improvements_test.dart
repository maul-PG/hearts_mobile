import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/models/notification_item.dart';
import 'package:heatscollection/core/services/notification_service.dart';
import 'package:heatscollection/core/services/preferences_service.dart';
import 'package:heatscollection/widgets/countdown_text.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NotificationItemAdapter (Hive TypeAdapter)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hive_adapter_test_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(NotificationItemAdapter.typeIdValue)) {
        Hive.registerAdapter(NotificationItemAdapter());
      }
    });

    tearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists and restores NotificationItem with metadata', () async {
      final box = await Hive.openBox<NotificationItem>('test_notifications');
      final timestamp = DateTime.utc(2026, 11, 26, 10, 30, 0);
      final original = NotificationItem(
        id: 'notif_1',
        title: 'Drop Reminder',
        body: 'Item will launch soon',
        category: 'promo_drop',
        timestamp: timestamp,
        isRead: true,
        metadata: {'productId': 'prod_42', 'minutesBefore': 5},
      );

      await box.put('user1::0000::notif_1', original);
      await box.close();

      final reopened = await Hive.openBox<NotificationItem>('test_notifications');
      final restored = reopened.get('user1::0000::notif_1');

      expect(restored, isNotNull);
      expect(restored!.id, 'notif_1');
      expect(restored.title, 'Drop Reminder');
      expect(restored.body, 'Item will launch soon');
      expect(restored.category, 'promo_drop');
      expect(restored.timestamp.millisecondsSinceEpoch, timestamp.millisecondsSinceEpoch);
      expect(restored.isRead, isTrue);
      expect(restored.metadata, {'productId': 'prod_42', 'minutesBefore': 5});
    });
  });

  group('PreferencesService (SharedPreferences)', () {
    test('stores and clears non-sensitive currency and drop reminders', () async {
      SharedPreferences.setMockInitialValues({});
      await PreferencesService.init();

      expect(PreferencesService.getSelectedCurrency('user_1'), isNull);
      await PreferencesService.setSelectedCurrency('user_1', 'USD');
      expect(PreferencesService.getSelectedCurrency('user_1'), 'USD');

      expect(PreferencesService.isDropReminderActive('drop_1'), isFalse);
      await PreferencesService.markDropReminderActive('drop_1');
      expect(PreferencesService.isDropReminderActive('drop_1'), isTrue);

      await PreferencesService.clearUserPreferences('user_1');
      expect(PreferencesService.getSelectedCurrency('user_1'), isNull);
    });
  });

  group('NotificationService.scheduleDropNotification (zonedSchedule)', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'canScheduleExactNotifications') {
              return false;
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('schedules zonedSchedule 5 minutes before drop when >5m away', () async {
      final now = DateTime.utc(2026, 11, 26, 12, 0, 0);
      final drop = now.add(const Duration(minutes: 20));

      final status = await NotificationService.scheduleDropNotification(
        productTitle: 'Vintage Jacket',
        dropTimeUtc: drop,
        id: 2000,
        nowUtcOverride: now,
      );

      expect(status, DropScheduleStatus.scheduledBeforeRelease);
      expect(calls.any((c) => c.method == 'zonedSchedule'), isTrue);
      expect(calls.any((c) => c.method == 'show'), isTrue);

      final zonedCall = calls.firstWhere((c) => c.method == 'zonedSchedule');
      final args = Map<String, dynamic>.from(zonedCall.arguments as Map);
      expect(args['id'], 2001);
      expect(args['title'], '🔥 5 Menit Menuju Drop!');
    });

    test('schedules at release when <5m away and skips zonedSchedule when past', () async {
      final now = DateTime.utc(2026, 11, 26, 12, 0, 0);

      final soonStatus = await NotificationService.scheduleDropNotification(
        productTitle: 'Soon Tee',
        dropTimeUtc: now.add(const Duration(minutes: 2)),
        id: 3000,
        nowUtcOverride: now,
      );
      expect(soonStatus, DropScheduleStatus.scheduledAtRelease);
      expect(calls.any((c) => c.method == 'zonedSchedule'), isTrue);

      calls.clear();
      final pastStatus = await NotificationService.scheduleDropNotification(
        productTitle: 'Live Tee',
        dropTimeUtc: now.subtract(const Duration(seconds: 10)),
        id: 4000,
        nowUtcOverride: now,
      );
      expect(pastStatus, DropScheduleStatus.alreadyStarted);
      expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);
      expect(calls.any((c) => c.method == 'show'), isTrue);
    });
  });

  group('CountdownText (ValueNotifier)', () {
    testWidgets('updates countdown label cleanly over time', (tester) async {
      var now = DateTime.utc(2026, 11, 26, 12, 0, 0);
      final target = now.add(const Duration(seconds: 5));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CountdownText(
              targetUtc: target,
              nowProvider: () => now,
              showHoursWhenZero: false,
            ),
          ),
        ),
      );

      expect(find.text('00:05'), findsOneWidget);

      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:04'), findsOneWidget);
    });
  });
}
