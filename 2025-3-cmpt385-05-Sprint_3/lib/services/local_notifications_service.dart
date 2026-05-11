import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotificationsService {
    // private constructor for singleton pattern
    LocalNotificationsService._internal();

    // Singleton instance
    static final LocalNotificationsService _instance = LocalNotificationsService._internal();

    // Factory constructor to return singleton instance
    factory LocalNotificationsService.instance() => _instance;

    // Main plugin instance for handling notifs
    late FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin;

    // Android specific initialization settings using app launcher icon
    final _androidInitializationSettings = const AndroidInitializationSettings('@mipmap/ic_launcher');

    // Android notifs channel config
    final _androidChannel = const AndroidNotificationChannel(
      'channel_id', 
      'Channel name',
      description: 'Android push notification channel',
      importance: Importance.max,
    );

    // Flag to trac initialization status
    bool _isFlutterLocalNotificationInitialized = false;

    // Counter for generating unique notification IDs
    int _notificationIdCounter = 0;

    /// Initializes the local notifications plugin for Android.
    Future<void> init() async {
      // Check if already initialized to avoid redundant setup.
      if (_isFlutterLocalNotificationInitialized) {
        return;
      }

      // Create plugin instance
      _flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

      // Combine platform-specific settings
      final initializationSettings = InitializationSettings(
        android: _androidInitializationSettings,
      );

      await _flutterLocalNotificationsPlugin.initialize(initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          // Handle notification tap in foreground
          print('Foreground notification has been tapped: ${response.payload}');
      });

      await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);

      _isFlutterLocalNotificationInitialized = true;
    }

    /// Show a local notif with the given title body and payload.
    Future<void> showNotification(
      String? title,
      String? body,
      String? payload
    ) async {
      // Android specific notification details
      AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        _androidChannel.id,
        _androidChannel.name,
        channelDescription: _androidChannel.description,
        importance: Importance.max,
        priority: Priority.high,
      );

      // Combine platform-specific details
      final notificationDetails = NotificationDetails(
        android: androidDetails
      );

      // Display the notif
      await _flutterLocalNotificationsPlugin.show(
        _notificationIdCounter++,
        title,
        body,
        notificationDetails,
        payload: payload,
      );
    }
}