import '../../features/app/notifications/presentation/view-model/notifications_badge_cubit/notifications_badge_cubit.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../utils/colors.dart';
import '../utils/services_locater.dart';
import 'fcm_token_sync.dart';
import 'notification_router.dart';

/// Runs in a separate isolate when a message arrives in the background. The
/// pragma keeps release (AOT) builds from tree-shaking it away.
///
/// Deliberately shows nothing: the system already displays a message that
/// carries a `notification`, so showing it here as well put every push in the
/// tray twice.
@pragma('vm:entry-point')
Future<void> handleBackgroundMessage(RemoteMessage message) async {}

/// White-on-transparent glyph. Android draws only the alpha channel of a small
/// icon, so the launcher icon showed up as a solid square.
const String _notificationIcon = '@drawable/ic_notification';

/// Shows the system's notification prompt (once; later calls do nothing).
/// Called when the splash is over, so the prompt does not cover the logo.
Future<void> askForNotificationPermission() async {
  try {
    final api = getit.get<FirebaseApi>();
    await api.requestNotificationPermission();
    // iOS only hands out a push token after this, so the attempt made at
    // startup may have come back empty.
    if (Platform.isIOS) await api.saveToken();
  } catch (error) {
    // Firebase may have failed to start; the app works without push.
    log('Could not ask for notification permission: $error');
  }
}

class FirebaseApi {
  final _firebaseMessaging = FirebaseMessaging.instance;

  StreamSubscription<String>? _tokenRefreshSubscription;

  final _androidChannel = const AndroidNotificationChannel(
    'high_importance_channel',
    'Highly Important Notifications',
    description: 'This Channel is used for important notifications',
    importance: Importance.max,
  );

  final _localNotifications = FlutterLocalNotificationsPlugin();

  /// A tapped push opens what its payload points at.
  void handleMessage(RemoteMessage? message) {
    if (message == null) return;
    log("Notification opened (type: ${message.data['type']})");
    NotificationRouter.instance.openPayload(
      message.data,
      title: message.notification?.title,
      body: message.notification?.body,
    );
  }

  /// The banner shown for a push that arrived in the foreground was tapped.
  void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is! Map) return;
      final map = Map<String, dynamic>.from(data);
      final title = map.remove('_title')?.toString();
      final body = map.remove('_body')?.toString();
      NotificationRouter.instance.openPayload(map, title: title, body: body);
    } catch (error) {
      log('Unreadable notification payload: $error');
    }
  }

  Future initLocalNotifications() async {
    const android = AndroidInitializationSettings(_notificationIcon);
    const ios = DarwinInitializationSettings(
      // Asked by [askForNotificationPermission], not while the app starts.
      requestSoundPermission: false,
      requestBadgePermission: false,
      requestAlertPermission: false,
    );

    const settings = InitializationSettings(android: android, iOS: ios);

    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );
    final platform = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await platform?.createNotificationChannel(_androidChannel);
  }

  Future<void> initPushNotifications() async {
    // Display notification in foreground
    FirebaseMessaging.onMessage.listen((message) {
      // Arrived while the app is open, so it is unread — bump the bell without
      // a round trip. The count is corrected from the server the next time the
      // notifications screen or the top bar fetches.
      if (getit.isRegistered<NotificationsBadgeCubit>()) {
        getit.get<NotificationsBadgeCubit>().increment();
      }

      // An administrator decided a profile change: show it without a restart.
      if (message.data['type'] == 'profile_change') {
        unawaited(NotificationRouter.refreshProfile());
      }

      final notification = message.notification;
      final android = message.notification?.android;
      if (notification != null && android != null) {
        _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
            android: AndroidNotificationDetails(
              _androidChannel.id,
              _androidChannel.name,
              channelDescription: _androidChannel.description,
              icon: _notificationIcon,
              color: AppColors.primaryColors,
              importance: Importance.max,
              priority: Priority.high,
            ),
          ),
          // The title and body ride along for the feedback-reply sheet.
          payload: jsonEncode({
            ...message.data,
            '_title': notification.title,
            '_body': notification.body,
          }),
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      handleMessage(message);
    });

    // Handle initial message when app is launched from terminated state
    RemoteMessage? initialMessage = await _firebaseMessaging
        .getInitialMessage();
    if (initialMessage != null) {
      handleMessage(initialMessage);
    }

    // Save the FCM token
    await saveToken();
  }

  /// Fetches the FCM registration token, stores it, and pushes it to the
  /// backend when the backend does not have this one yet.
  ///
  /// Both platforms need `getToken()` — that is the FCM registration token the
  /// server sends to. On iOS it only becomes available once APNS has handed the
  /// app its own token, so that is awaited first; a simulator or a device that
  /// refused notifications simply never returns one, which is not an error.
  Future<void> saveToken() async {
    try {
      if (Platform.isIOS) {
        final apnsToken = await _firebaseMessaging.getAPNSToken();
        if (apnsToken == null) {
          log('APNS token not available yet; FCM token deferred to refresh');
          _listenForTokenRefresh();
          return;
        }
      }

      final fcmToken = await _firebaseMessaging.getToken();

      final tokenSync = getit.get<FcmTokenSync>();
      await tokenSync.saveToken(fcmToken);
      await tokenSync.syncIfNeeded();
    } catch (error) {
      // Never let a messaging failure take the app down at startup.
      log('Failed to obtain the FCM token: $error');
    }

    _listenForTokenRefresh();
  }

  void _listenForTokenRefresh() {
    _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = _firebaseMessaging.onTokenRefresh.listen((
      newToken,
    ) async {
      log('FCM token refreshed');
      await getit.get<FcmTokenSync>().onTokenRefreshed(newToken);
    });
  }

  Future<void> requestNotificationPermission() async {
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      log("Notification permission denied");
    } else if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      log("Notification permission granted");
    } else {
      log("Notification permission granted provisionally");
    }
  }

  Future<void> initNotifications() async {
    // The channel must exist before the first message; fetching the token below
    // can take seconds on a slow connection.
    await initLocalNotifications();
    await initPushNotifications();
  }
}
