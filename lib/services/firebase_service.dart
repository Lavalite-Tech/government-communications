import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

// Top-level function for background message handler
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('Handling background message: ${message.messageId}');
  // Handle background notification
  await FirebaseService._handleBackgroundMessage(message);
}

class FirebaseService {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  static final FlutterSecureStorage _storage = const FlutterSecureStorage();
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  
  // Notification callback for when user taps notification
  static Function(Map<String, dynamic>)? onNotificationTap;

  static Future<void> initialize() async {
    // Initialize Firebase
    await Firebase.initializeApp();

    // Request notification permissions
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('User granted notification permission');
    } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
      print('User granted provisional notification permission');
    } else {
      print('User declined or has not accepted notification permission');
      return;
    }

    // Initialize local notifications
    await _initializeLocalNotifications();

    // Get and store FCM token
    String? token = await _firebaseMessaging.getToken();
    if (token != null) {
      print('FCM Token: $token');
      await _sendTokenToServer(token);
    }

    // Listen for token refresh
    _firebaseMessaging.onTokenRefresh.listen((newToken) async {
      print('FCM Token refreshed: $newToken');
      await _sendTokenToServer(newToken);
    });

    // Set up foreground message handler
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Set up background message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Handle notification taps when app is in background or terminated
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // Check if app was opened from a terminated state via notification
    RemoteMessage? initialMessage = await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

  static Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings = 
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null) {
          final payload = jsonDecode(response.payload!);
          if (onNotificationTap != null) {
            onNotificationTap!(payload);
          }
        }
      },
    );

    // Create notification channels for Android
    const AndroidNotificationChannel messageChannel = AndroidNotificationChannel(
      'messages_channel',
      'Messages',
      description: 'Notifications for new messages',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );

    const AndroidNotificationChannel commentChannel = AndroidNotificationChannel(
      'comments_channel',
      'Comments',
      description: 'Notifications for comments on your posts',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );

    const AndroidNotificationChannel mentionChannel = AndroidNotificationChannel(
      'mentions_channel',
      'Mentions',
      description: 'Notifications when someone mentions you',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(messageChannel);
    
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(commentChannel);
    
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(mentionChannel);
  }

  static Future<void> _sendTokenToServer(String token) async {
    try {
      final authToken = await _storage.read(key: "auth_token");
      if (authToken == null) {
        print('No auth token found, skipping FCM token update');
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/fcm/token'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
          'Accept': 'application/json',
        },
        body: jsonEncode({'fcm_token': token}),
      );

      if (response.statusCode == 200) {
        print('FCM token sent to server successfully');
      } else {
        print('Failed to send FCM token: ${response.statusCode}');
      }
    } catch (e) {
      print('Error sending FCM token to server: $e');
    }
  }

  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('Foreground message received: ${message.messageId}');
    
    final notification = message.notification;
    final data = message.data;

    if (notification != null) {
      await _showLocalNotification(
        title: notification.title ?? 'New Notification',
        body: notification.body ?? '',
        payload: jsonEncode(data),
        type: data['type'] ?? 'default',
      );
    }
  }

  static Future<void> _handleBackgroundMessage(RemoteMessage message) async {
    print('Background message received: ${message.messageId}');
    // Background messages are automatically shown by the system
    // You can add custom handling here if needed
  }

  static void _handleNotificationTap(RemoteMessage message) {
    print('Notification tapped: ${message.messageId}');
    
    if (onNotificationTap != null) {
      onNotificationTap!(message.data);
    }
  }

  static Future<void> _showLocalNotification({
  required String title,
  required String body,
  required String payload,
  required String type,
}) async {
  String channelId;
  String channelName;

  switch (type) {
    case 'message':
      channelId = 'messages_channel';
      channelName = 'Messages';
      break;
    case 'comment':
      channelId = 'comments_channel';
      channelName = 'Comments';
      break;
    case 'reply':
      channelId = 'comments_channel'; // Use same channel as comments
      channelName = 'Replies';
      break;
    case 'mention':
      channelId = 'mentions_channel';
      channelName = 'Mentions';
      break;
    case 'like':
      channelId = 'likes_channel';
      channelName = 'Likes';
      break;
    case 'follow':
      channelId = 'follows_channel';
      channelName = 'Follows';
      break;
    default:
      channelId = 'default_channel';
      channelName = 'Notifications';
  }

  final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
    channelId,
    channelName,
    importance: Importance.high,
    priority: Priority.high,
    showWhen: true,
    enableVibration: true,
    playSound: true,
  );

  final NotificationDetails notificationDetails = NotificationDetails(
    android: androidDetails,
    iOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  await _localNotifications.show(
    DateTime.now().millisecondsSinceEpoch ~/ 1000,
    title,
    body,
    notificationDetails,
    payload: payload,
  );
}

  static Future<String?> getToken() async {
    return await _firebaseMessaging.getToken();
  }

  static Future<void> deleteToken() async {
    await _firebaseMessaging.deleteToken();
    
    try {
      final authToken = await _storage.read(key: "auth_token");
      if (authToken != null) {
        await http.delete(
          Uri.parse('$baseUrl/fcm/token'),
          headers: {
            'Authorization': 'Bearer $authToken',
            'Accept': 'application/json',
          },
        );
      }
    } catch (e) {
      print('Error deleting FCM token from server: $e');
    }
  }

  static Future<void> subscribeToTopic(String topic) async {
    await _firebaseMessaging.subscribeToTopic(topic);
    print('Subscribed to topic: $topic');
  }

  static Future<void> unsubscribeFromTopic(String topic) async {
    await _firebaseMessaging.unsubscribeFromTopic(topic);
    print('Unsubscribed from topic: $topic');
  }
}