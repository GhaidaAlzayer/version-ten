// lib/services/notification_service.dart
// Fix: changed .update() to .set(merge:true) for fcmToken
// .update() fails with an exception if the field doesn't exist yet,
// which was crashing the app before booking could complete.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class NotificationService {
  static final _messaging  = FirebaseMessaging.instance;
  static final _localNotif = FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings     = DarwinInitializationSettings();
    await _localNotif.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      if (notification == null) return;
      await _localNotif.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'qlife_channel', 'QLife Notifications',
            channelDescription: 'QLife app notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    });

    await _saveFcmToken();
  }

  // ── FIX: use set(merge:true) instead of update() ──────────────────────────
  // update() throws if the field has never been set before.
  // set(merge:true) creates or updates — never throws.
  static Future<void> _saveFcmToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final token = await _messaging.getToken();
      if (token == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'fcmToken': token}, SetOptions(merge: true)); // ← FIX

      _messaging.onTokenRefresh.listen((newToken) {
        FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({'fcmToken': newToken}, SetOptions(merge: true)); // ← FIX
      });
    } catch (_) {
      // Never let FCM token saving crash the app
    }
  }

  static Future<void> addNotification({
    required String type,
    required String title,
    required String message,
  }) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .add({
        'type':    type,
        'title':   title,
        'message': message,
        'time':    FieldValue.serverTimestamp(),
        'read':    false,
      });
    } catch (_) {}
  }

  static Future<bool> areNotificationsEnabled() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return true;
      final doc = await FirebaseFirestore.instance
          .collection('users').doc(user.uid).get();
      return doc.data()?['notificationsEnabled'] ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setNotificationsEnabled(bool enabled) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'notificationsEnabled': enabled}, SetOptions(merge: true));
      if (!kIsWeb) {
        await _messaging.setForegroundNotificationPresentationOptions(
          alert: enabled, badge: enabled, sound: enabled,
        );
      }
    } catch (_) {}
  }
}