import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:digital_guardian_app/services/groq_service.dart';
import 'package:digital_guardian_app/services/notification_service.dart';
import 'package:digital_guardian_app/services/message_flagging_service.dart';
import 'package:digital_guardian_app/services/database_service.dart';
import 'package:digital_guardian_app/screens/settings_screen.dart';
import 'package:digital_guardian_app/screens/emergency_vault_screen.dart';
import 'package:digital_guardian_app/providers/emergency_provider.dart';
import 'package:digital_guardian_app/providers/medication_provider.dart';
import 'package:digital_guardian_app/models/emergency_info.dart';

class MockNotificationService implements NotificationService {
  String? lastScamSender;
  String? lastScamPayload;
  int scamAlertCallCount = 0;

  @override
  bool get isInitialized => true;

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool> requestNotificationsPermission() async => true;

  @override
  Future<bool> scheduleDailyReminder(
    String medicineName,
    int hour,
    int minute,
    int notificationId,
  ) async => true;

  @override
  Future<bool> cancelReminder(int notificationId) async => true;

  @override
  Future<bool> cancelAllReminders() async => true;

  @override
  Future<List<int>> getScheduledReminders() async => [];

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async => null;

  @override
  Future<bool> showScamAlert({
    required String senderName,
    String payload = '/message_review',
  }) async {
    scamAlertCallCount++;
    lastScamSender = senderName;
    lastScamPayload = payload;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    GroqService.clearCache();
    await DatabaseService().deleteAllData();
    await MessageFlaggingService().clearAllFlags();
  });

  group('Step 2: Risk Threshold Logic Tests', () {
    test('GroqService.getVerdictFromScore evaluates thresholds correctly', () {
      // Score > 75: SCAM
      expect(GroqService.getVerdictFromScore(100), 'SCAM');
      expect(GroqService.getVerdictFromScore(76), 'SCAM');

      // Score <= 75 and > 40: SUSPICIOUS
      expect(GroqService.getVerdictFromScore(75), 'SUSPICIOUS');
      expect(GroqService.getVerdictFromScore(60), 'SUSPICIOUS');
      expect(GroqService.getVerdictFromScore(41), 'SUSPICIOUS');

      // Score <= 40: SAFE
      expect(GroqService.getVerdictFromScore(40), 'SAFE');
      expect(GroqService.getVerdictFromScore(20), 'SAFE');
      expect(GroqService.getVerdictFromScore(0), 'SAFE');
    });

    test('analyzeMessage returns SCAM for score > 75', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'MAYBE', // AI returned unstandardized string
                    'risk_score': 85,
                    'reason': 'Lottery phishing link',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeMessage('URGENT: You won a lottery, click here to claim');

      expect(result['verdict'], 'SCAM');
      expect(result['risk_score'], 85);
      expect(result['reason'], 'Lottery phishing link');
    });

    test('analyzeMessage returns SUSPICIOUS for score between 41 and 75', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'SAFE', // Even if AI returned SAFE, score 65 must make it SUSPICIOUS
                    'risk_score': 65,
                    'reason': 'Unverified sender asking for callback',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeMessage('Please call us back regarding your order');

      expect(result['verdict'], 'SUSPICIOUS');
      expect(result['risk_score'], 65);
    });

    test('analyzeMessage returns SAFE for score <= 40', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'SCAM', // Even if AI returned SCAM, score 30 must make it SAFE
                    'risk_score': 30,
                    'reason': 'Personal message',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeMessage('Hey Dad, dinner at 7?');

      expect(result['verdict'], 'SAFE');
      expect(result['risk_score'], 30);
    });
  });

  group('Step 3 & 4: Scam Alert Push Notification & Package Filtering', () {
    test('ignores notifications originating from com.example.digital_guardian_app', () async {
      int aiCallCount = 0;
      final mockClient = MockClient((request) async {
        aiCallCount++;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'SCAM',
                    'risk_score': 95,
                    'reason': 'Scam Alert notification body',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final mockNotificationService = MockNotificationService();
      final groq = GroqService(client: mockClient, apiKey: 'test_key');
      final service = MessageFlaggingService(
        groqService: groq,
        notificationService: mockNotificationService,
      );

      final event = ServiceNotificationEvent(
        id: 101,
        title: '⚠️ Scam Alert!',
        content: 'A suspicious message was detected from Unknown. Open Digital Guardian to review.',
        packageName: 'com.example.digital_guardian_app',
        canReply: false,
        haveExtraPicture: false,
        hasRemoved: false,
        onGoing: false,
        timestamp: 1234567890,
        appIcon: null,
        extrasPicture: null,
        largeIcon: null,
      );

      await service.handleNotificationEvent(event);

      // Verify self-notification was ignored without calling Groq AI or showing notification
      expect(aiCallCount, 0);
      expect(mockNotificationService.scamAlertCallCount, 0);
      expect(service.flaggedCount, 0);
    });

    test('triggers local scam alert push notification when message risk score > 75', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'SCAM',
                    'risk_score': 92,
                    'reason': 'Phishing lottery link with urgent call to action',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final mockNotificationService = MockNotificationService();
      final groq = GroqService(client: mockClient, apiKey: 'test_key');
      final service = MessageFlaggingService(
        groqService: groq,
        notificationService: mockNotificationService,
      );

      final event = ServiceNotificationEvent(
        id: 202,
        title: 'LotteryWinner',
        content: 'URGENT: You won a lottery, click here to claim',
        packageName: 'com.google.android.apps.messaging',
        canReply: false,
        haveExtraPicture: false,
        hasRemoved: false,
        onGoing: false,
        timestamp: 1234567890,
        appIcon: null,
        extrasPicture: null,
        largeIcon: null,
      );

      await service.handleNotificationEvent(event);

      // Verify that local scam notification was triggered immediately
      expect(mockNotificationService.scamAlertCallCount, 1);
      expect(mockNotificationService.lastScamSender, 'LotteryWinner');
      expect(mockNotificationService.lastScamPayload, '/message_review');

      // Verify message was saved to local database as flagged
      expect(service.flaggedCount, 1);
      expect(service.flaggedMessages.first.sender, 'LotteryWinner');
      expect(service.flaggedMessages.first.flaggedKeyword, contains('SCAM (92% risk)'));
    });

    test('does NOT trigger push notification when message risk score <= 75', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'SUSPICIOUS',
                    'risk_score': 60,
                    'reason': 'Unverified link',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final mockNotificationService = MockNotificationService();
      final groq = GroqService(client: mockClient, apiKey: 'test_key');
      final service = MessageFlaggingService(
        groqService: groq,
        notificationService: mockNotificationService,
      );

      final event = ServiceNotificationEvent(
        id: 303,
        title: 'UnknownDelivery',
        content: 'Your package is pending pickup at hub.',
        packageName: 'com.google.android.apps.messaging',
        canReply: false,
        haveExtraPicture: false,
        hasRemoved: false,
        onGoing: false,
        timestamp: 1234567890,
        appIcon: null,
        extrasPicture: null,
        largeIcon: null,
      );

      await service.handleNotificationEvent(event);

      // No high-risk push notification triggered for mild risk (60%)
      expect(mockNotificationService.scamAlertCallCount, 0);

      // Still persisted as suspicious message for manual review
      expect(service.flaggedCount, 1);
      expect(service.flaggedMessages.first.flaggedKeyword, contains('SUSPICIOUS (60% risk)'));
    });
  });

  group('Step 1: UI Overflow Regression Tests on Small Screens', () {
    testWidgets('SettingsScreen renders without overflow on 320x568 screen with 1.3x text scale', (tester) async {
      final originalOnError = FlutterError.onError;
      final caughtErrors = <dynamic>[];
      FlutterError.onError = (FlutterErrorDetails details) {
        debugPrint('FULL_ERROR: ${details.toString()}');
        if (details.exception.toString().contains('overflowed')) {
          caughtErrors.add(details.exception);
        }
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => EmergencyProvider()),
            ChangeNotifierProvider(create: (_) => MedicationProvider()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const SettingsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();
      FlutterError.onError = originalOnError;

      expect(caughtErrors, isEmpty, reason: 'SettingsScreen should not have UI overflows');
    });

    testWidgets('EmergencyVaultScreen renders without overflow on 320x568 screen with 1.3x text scale', (tester) async {
      final originalOnError = FlutterError.onError;
      final caughtErrors = <dynamic>[];
      FlutterError.onError = (FlutterErrorDetails details) {
        debugPrint('FULL_ERROR: ${details.toString()}');
        if (details.exception.toString().contains('overflowed')) {
          caughtErrors.add(details.exception);
        }
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final emergencyProvider = EmergencyProvider();
      await emergencyProvider.saveEmergencyInfo(EmergencyInfo(
        bloodGroup: 'O+ Positive',
        allergies: 'Penicillin, Dust',
        medications: 'Paracetamol 500mg, Metformin 500mg, Atorvastatin 20mg',
        medicalConditions: 'Type 2 Diabetes, Hypertension',
        organDonor: true,
        contact1Name: 'Emergency Contact 1',
        contact1Phone: '+91 9876543210',
      ));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: emergencyProvider),
            ChangeNotifierProvider(create: (_) => MedicationProvider()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const EmergencyVaultScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();
      FlutterError.onError = originalOnError;

      expect(caughtErrors, isEmpty, reason: 'EmergencyVaultScreen should not have UI overflows');
    });
  });
}
