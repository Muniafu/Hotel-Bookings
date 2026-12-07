import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get isFirebaseAvailable => Firebase.apps.isNotEmpty;

  Future<void> initFCM() async {
    if (!isFirebaseAvailable) {
      debugPrint('NotificationService: Firebase unavailable, skipping FCM init.');
      return;
    }
    if (_initialized) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings();
      const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
      await _localNotifications.initialize(initSettings);
      FirebaseMessaging.onMessage.listen(_showLocalNotification);
      FirebaseMessaging.onMessageOpenedApp.listen((_) {});
      _initialized = true;
    } catch (e) {
      debugPrint('Error initializing FCM: $e');
    }
  }

  Future<String?> getDeviceToken() async {
    if (!isFirebaseAvailable) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('Error getting device token: $e');
      return null;
    }
  }

  void onNotificationReceived(void Function(dynamic message) onMessage) {
    if (!isFirebaseAvailable) return;
    FirebaseMessaging.onMessage.listen(onMessage);
  }

  void onNotificationOpened(void Function(dynamic message) onOpen) {
    if (!isFirebaseAvailable) return;
    FirebaseMessaging.onMessageOpenedApp.listen(onOpen);
  }

  Future<void> _showLocalNotification(dynamic message) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'default_channel',
        'Default',
        importance: Importance.high,
        priority: Priority.high,
      );
      const details = NotificationDetails(android: androidDetails);
      await _localNotifications.show(
        message.hashCode,
        message.notification?.title ?? 'New Notification',
        message.notification?.body ?? '',
        details,
      );
    } catch (e) {
      debugPrint('Error showing local notification: $e');
    }
  }
}