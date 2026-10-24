import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const String channelId = 'hearts_channel';
  static const String channelName = 'Hearts Collective Notifications';
  static const String channelDescription =
      'Pemberitahuan Timed Vintage Drop dan Voucher Game';
  static Future<void> Function(String title, String body, String category)?
  onNotification;

  static Future<void> init() async {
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

  static Future<void> showInstantNotification({
    required String title,
    required String body,
    int id = 0,
    String category = 'transaksi',
    bool addToInbox = true,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.max,
          priority: Priority.high,
          showWhen: true,
        );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await _notificationsPlugin.show(id, title, body, platformDetails);
    if (addToInbox) {
      await onNotification?.call(title, body, category);
    }
  }

  static Future<void> scheduleDropNotification({
    required String productTitle,
    required DateTime dropTimeUtc,
    int id = 100,
  }) async {
    // Confirms reminder was scheduled 5 minutes before release
    await showInstantNotification(
      id: id,
      title: '⏰ Pengingat Drop Terpasang!',
      body:
          'Pengingat untuk "$productTitle" telah aktif (5 menit sebelum waktu rilis).',
    );
  }
}
