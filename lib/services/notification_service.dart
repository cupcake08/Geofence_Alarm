import 'package:flutter_alarm_clock/flutter_alarm_clock.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  static const int _alarmNotificationId = 999;

  static Future<void> initialize() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    await _notificationsPlugin.initialize(initializationSettings);
  }

  static Future<void> triggerAlarm(String message) async {
    FlutterAlarmClock.createAlarm(
      hour: DateTime.now().hour,
      minutes: DateTime.now().minute,
      title: 'Geofence Alert!',
    );

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'alarm_channel',
      'Geofence Alarm',
      channelDescription:
          'Notification triggered when you enter the geofence.',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      ongoing: true,
      autoCancel: false,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _notificationsPlugin.show(
      _alarmNotificationId,
      'Geofence Alert!',
      'You have entered the designated area.',
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
    );
  }

  static void dismissAlarm() {
    _notificationsPlugin.cancel(_alarmNotificationId);
  }
}
