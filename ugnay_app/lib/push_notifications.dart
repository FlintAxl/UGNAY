import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'contributions_api.dart';
import 'notifications_api.dart';
import 'screens/contribution_receipt_screen.dart';
import 'storage.dart';

const _channelId = 'ugnay_contributions';
const _channelName = 'Contribution Receipts';
const _channelDesc =
    'Notifications when weekly contribution payments are posted or voided.';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static bool _firebaseReady = false;
  static Future<void>? _initFuture;
  static GlobalKey<NavigatorState>? _navigatorKey;

  static Future<void> init(GlobalKey<NavigatorState> navigatorKey) {
    _navigatorKey = navigatorKey;
    return _initFuture ??= _doInit(navigatorKey);
  }

  static Future<void> _doInit(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;

    try {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _local.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (details) {
          final payload = details.payload;
          if (payload == null || payload.isEmpty) return;
          try {
            final map = Map<String, dynamic>.from(jsonDecode(payload) as Map);
            _handleTap(
              contributionId: map['contribution_id']?.toString(),
              notificationId: map['notification_id']?.toString(),
            );
          } catch (_) {}
        },
      );

      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
        ),
      );
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {
      // Ignore local notification initialization errors on unsupported targets.
    }

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (_) {
      // Firebase stays disabled until google-services.json is placed in android/app/.
      _firebaseReady = false;
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    try {
      await FirebaseMessaging.instance.requestPermission();
    } catch (_) {}

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleTap(
        contributionId: message.data['contribution_id']?.toString(),
        notificationId: message.data['notification_id']?.toString(),
      );
    });

    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleTap(
            contributionId: initial.data['contribution_id']?.toString(),
            notificationId: initial.data['notification_id']?.toString(),
          );
        });
      }
    } catch (_) {}

    FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      final access = await TokenStorage.accessToken();
      if (access == null) return;
      try {
        await registerDeviceToken(token);
      } catch (_) {}
    });

    unawaited(syncDeviceToken());
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final title = message.notification?.title ?? 'Ugnay';
    final body = message.notification?.body ?? '';
    final payload = jsonEncode({
      'contribution_id': message.data['contribution_id']?.toString() ?? '',
      'notification_id': message.data['notification_id']?.toString() ?? '',
    });

    try {
      await _local.show(
        message.hashCode,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: payload,
      );
    } catch (_) {}
  }

  static Future<void> syncDeviceToken() async {
    if (!_firebaseReady && _initFuture != null) {
      await _initFuture;
    }
    if (!_firebaseReady) return;
    final access = await TokenStorage.accessToken();
    if (access == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await registerDeviceToken(token);
      }
    } catch (_) {}
  }

  static Future<void> unregisterDeviceToken() async {
    if (!_firebaseReady && _initFuture != null) {
      await _initFuture;
    }
    if (!_firebaseReady) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await deleteDeviceToken(token);
      }
    } catch (_) {}
  }

  static Future<void> _handleTap({
    String? contributionId,
    String? notificationId,
  }) async {
    if (notificationId != null && notificationId.isNotEmpty) {
      try {
        await markNotificationRead(notificationId);
      } catch (_) {}
    }
    if (contributionId == null || contributionId.isEmpty) return;

    final access = await TokenStorage.accessToken();
    if (access == null) return;

    try {
      final record = await getMyContribution(contributionId);
      _navigatorKey?.currentState?.push(
        MaterialPageRoute(
          builder: (_) => ContributionReceiptScreen(record: record),
        ),
      );
    } catch (_) {}
  }
}
