import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../utils/time_converter.dart';

enum DropScheduleStatus {
  scheduledBeforeRelease,
  scheduledAtRelease,
  alreadyStarted,
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const String channelId = 'hearts_channel';
  static const String channelName = 'Hearts Collective Notifications';
  static const String channelDescription =
      'Pemberitahuan Timed Vintage Drop dan Voucher Game';
  static Future<void> Function(String title, String body, String category)?
  onNotification;

  static const NotificationDetails _platformDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static Future<void> init() async {
    TimeConverter.initTimeZones();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notificationsPlugin.initialize(initSettings);

    // Request Android 13+ Notification Permission
    final androidPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();
  }

  /// Generates a deterministic positive 30-bit notification ID for a product.
  static int dropNotificationId(String key) {
    return 1000 + (key.hashCode & 0x0FFFFFFF);
  }

  static Future<void> showInstantNotification({
    required String title,
    required String body,
    int id = 0,
    String category = 'transaksi',
    bool addToInbox = true,
  }) async {
    await _notificationsPlugin.show(id, title, body, _platformDetails);
    if (addToInbox) {
      await onNotification?.call(title, body, category);
    }
  }

  static Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    final androidPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      final canExact = await androidPlugin?.canScheduleExactNotifications();
      if (canExact == true) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (_) {
      // Fallback to inexact alarm mode on restricted devices/emulators
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static Future<DropScheduleStatus> scheduleDropNotification({
    required String productTitle,
    required DateTime dropTimeUtc,
    int? id,
    DateTime? nowUtcOverride,
  }) async {
    TimeConverter.initTimeZones();

    final baseId = id ?? dropNotificationId(productTitle);
    final scheduledId = baseId + 1;
    final nowUtc = (nowUtcOverride ?? DateTime.now().toUtc()).toUtc();
    final targetUtc = dropTimeUtc.toUtc();

    if (!targetUtc.isAfter(nowUtc)) {
      await showInstantNotification(
        id: baseId,
        category: 'promo_drop',
        title: '🔥 Drop Sudah Dimulai!',
        body: '"$productTitle" sudah rilis sekarang. Cek sebelum kehabisan!',
      );
      return DropScheduleStatus.alreadyStarted;
    }

    final reminderUtc = targetUtc.subtract(const Duration(minutes: 5));
    final bool hasFiveMinutesBuffer = reminderUtc.isAfter(nowUtc);
    final DateTime scheduledInstantUtc =
        hasFiveMinutesBuffer ? reminderUtc : targetUtc;
    final tz.TZDateTime scheduledDate = tz.TZDateTime.from(
      scheduledInstantUtc,
      tz.UTC,
    );

    final androidScheduleMode = await _resolveAndroidScheduleMode();

    await _notificationsPlugin.zonedSchedule(
      scheduledId,
      hasFiveMinutesBuffer
          ? '🔥 5 Menit Menuju Drop!'
          : '🔥 Drop Dimulai Sekarang!',
      hasFiveMinutesBuffer
          ? '"$productTitle" akan rilis dalam 5 menit. Siapkan Hearts Pay Anda!'
          : '"$productTitle" resmi dirilis sekarang. Segera checkout!',
      scheduledDate,
      _platformDetails,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: androidScheduleMode,
      payload: 'drop:$productTitle',
    );

    await showInstantNotification(
      id: baseId,
      category: 'promo_drop',
      title: '⏰ Pengingat Drop Terpasang!',
      body: hasFiveMinutesBuffer
          ? 'Pengingat untuk "$productTitle" dijadwalkan 5 menit sebelum waktu rilis.'
          : 'Waktu rilis "$productTitle" kurang dari 5 menit; pengingat dijadwalkan tepat saat rilis.',
    );

    return hasFiveMinutesBuffer
        ? DropScheduleStatus.scheduledBeforeRelease
        : DropScheduleStatus.scheduledAtRelease;
  }

  static Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }
}
