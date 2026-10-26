import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart' show GlobalKey, NavigatorState;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// Global navigator key to navigate to screens when notifications are tapped.
  static GlobalKey<NavigatorState>? navigatorKey;

  /// Optional listener hook for notification taps.
  static void Function(String? payload)? onNotificationTapped;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  static const String channelId = 'medication_reminders_channel';
  static const String channelName = 'Medication Reminders';
  static const String channelDescription =
      'Timely reminder alerts for elderly medication doses';

  static const String scamChannelId = 'scam_alerts_channel';
  static const String scamChannelName = 'Scam Alerts';
  static const String scamChannelDescription =
      'Urgent alerts for detected scam or fraudulent messages';

  /// Initializes the local notifications plugin and sets up timezone handling.
  Future<bool> initialize() async {
    if (kIsWeb) {
      debugPrint('[NotificationService] Running on Web - notifications disabled.');
      return false;
    }

    if (_isInitialized) return true;

    try {
      // Initialize timezone database
      tz.initializeTimeZones();
      final String currentTimeZone = _resolveLocalTimeZone();
      try {
        tz.setLocalLocation(tz.getLocation(currentTimeZone));
      } catch (e) {
        debugPrint('[NotificationService] Failed to set location to $currentTimeZone: $e. Falling back to UTC.');
        tz.setLocalLocation(tz.UTC);
      }

      // Android initialization settings
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // Darwin / iOS fallback settings
      const DarwinInitializationSettings initializationSettingsDarwin =
          DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const InitializationSettings initializationSettings =
          InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsDarwin,
      );

      final bool? initialized = await _notificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint(
              '[NotificationService] Notification clicked: payload=${response.payload}');
          _handleNotificationTap(response.payload);
        },
      );

      // Create Android Notification Channels explicitly
      if (!kIsWeb && Platform.isAndroid) {
        final androidImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();

        final AndroidNotificationChannel medicationChannel = AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );

        final AndroidNotificationChannel scamChannel = AndroidNotificationChannel(
          scamChannelId,
          scamChannelName,
          description: scamChannelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );

        await androidImpl?.createNotificationChannel(medicationChannel);
        await androidImpl?.createNotificationChannel(scamChannel);
      }

      _isInitialized = initialized ?? true;
      debugPrint('[NotificationService] Initialized: $_isInitialized');
      return _isInitialized;
    } catch (e, stack) {
      debugPrint('[NotificationService] Error during initialization: $e\n$stack');
      _isInitialized = false;
      return false;
    }
  }

  /// Handles routing when a notification response is received.
  static void _handleNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      if (onNotificationTapped != null) {
        onNotificationTapped!(payload);
      } else if (navigatorKey?.currentState != null) {
        navigatorKey!.currentState!.pushNamed(payload);
      }
    } catch (e) {
      debugPrint('[NotificationService] Error navigating on notification tap: $e');
    }
  }

  /// Returns launch details if the app was opened by tapping a notification.
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async {
    if (kIsWeb) return null;
    try {
      return await _notificationsPlugin.getNotificationAppLaunchDetails();
    } catch (e) {
      debugPrint('[NotificationService] Error getting launch details: $e');
      return null;
    }
  }

  /// Immediately displays a high-priority system push notification for a detected scam message.
  /// - Title: "⚠️ Scam Alert!"
  /// - Body: "A suspicious message was detected from [Sender Name]. Open Digital Guardian to review."
  /// - Payload: "/message_review" (routes to Message Review Screen on tap)
  Future<bool> showScamAlert({
    required String senderName,
    String payload = '/message_review',
  }) async {
    if (kIsWeb) return false;

    if (!_isInitialized) {
      await initialize();
    }

    try {
      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        scamChannelId,
        scamChannelName,
        channelDescription: scamChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
        ticker: 'Scam Alert',
        icon: '@mipmap/ic_launcher',
        playSound: true,
        enableVibration: true,
      );

      const NotificationDetails platformDetails =
          NotificationDetails(android: androidDetails);

      final int notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      await _notificationsPlugin.show(
        id: notificationId,
        title: '⚠️ Scam Alert!',
        body: 'A suspicious message was detected from $senderName. Open Digital Guardian to review.',
        notificationDetails: platformDetails,
        payload: payload,
      );

      debugPrint('[NotificationService] Scam alert notification shown for $senderName');
      return true;
    } catch (e, stack) {
      debugPrint('[NotificationService] Failed to show scam alert notification: $e\n$stack');
      return false;
    }
  }

  /// Resolves the local timezone name or a safe UTC fallback
  String _resolveLocalTimeZone() {
    try {
      final now = DateTime.now();
      final offset = now.timeZoneOffset;
      final hours = offset.inHours;
      final minutes = (offset.inMinutes % 60).abs();
      // Match common Asia/Kolkata timezone if +5:30
      if (hours == 5 && minutes == 30) {
        return 'Asia/Kolkata';
      }
      return now.timeZoneName.isNotEmpty ? now.timeZoneName : 'UTC';
    } catch (_) {
      return 'UTC';
    }
  }

  /// Requests notification permissions on Android 13+ (API 33+)
  Future<bool> requestNotificationsPermission() async {
    if (kIsWeb) return false;

    try {
      if (Platform.isAndroid) {
        final androidImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();

        final bool? granted =
            await androidImplementation?.requestNotificationsPermission();

        // Also check/request exact alarm permission if required
        try {
          await androidImplementation?.requestExactAlarmsPermission();
        } catch (_) {}

        return granted ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error requesting notification permissions: $e');
      return false;
    }
  }

  /// Schedules a daily repeating reminder for a medicine.
  Future<bool> scheduleDailyReminder(
    String medicineName,
    int hour,
    int minute,
    int notificationId,
  ) async {
    if (kIsWeb) return false;

    if (!_isInitialized) {
      await initialize();
    }

    try {
      final scheduledDate = _nextInstanceOfTime(hour, minute);

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        ticker: 'Medication Reminder',
        icon: '@mipmap/ic_launcher',
        playSound: true,
        enableVibration: true,
      );

      const NotificationDetails platformDetails =
          NotificationDetails(android: androidDetails);

      await _notificationsPlugin.zonedSchedule(
        id: notificationId,
        title: '💊 Medication Reminder',
        body: 'Time to take your medicine: $medicineName',
        scheduledDate: scheduledDate,
        notificationDetails: platformDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: medicineName,
      );

      debugPrint(
          '[NotificationService] Scheduled daily reminder for $medicineName (id: $notificationId) at $hour:${minute.toString().padLeft(2, '0')} (next: $scheduledDate)');
      return true;
    } catch (e, stack) {
      debugPrint(
          '[NotificationService] Failed to schedule daily reminder for $medicineName: $e\n$stack');
      return false;
    }
  }

  /// Calculates the next TZDateTime for the given hour and minute.
  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  /// Cancels a specific reminder by notificationId.
  Future<bool> cancelReminder(int notificationId) async {
    if (kIsWeb) return false;

    try {
      await _notificationsPlugin.cancel(id: notificationId);
      debugPrint('[NotificationService] Cancelled reminder with id: $notificationId');
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error cancelling reminder $notificationId: $e');
      return false;
    }
  }

  /// Cancels all scheduled and delivered reminders.
  Future<bool> cancelAllReminders() async {
    if (kIsWeb) return false;

    try {
      await _notificationsPlugin.cancelAll();
      debugPrint('[NotificationService] Cancelled all reminders');
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error cancelling all reminders: $e');
      return false;
    }
  }

  /// Returns a list of active scheduled reminder IDs (for display/tracking purposes).
  Future<List<int>> getScheduledReminders() async {
    if (kIsWeb) return [];

    try {
      final List<PendingNotificationRequest> pendingRequests =
          await _notificationsPlugin.pendingNotificationRequests();
      return pendingRequests.map((req) => req.id).toList();
    } catch (e) {
      debugPrint('[NotificationService] Error getting scheduled reminders: $e');
      return [];
    }
  }
}
