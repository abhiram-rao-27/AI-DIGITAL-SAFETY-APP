import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_guardian_app/services/groq_service.dart';
import 'package:digital_guardian_app/services/safety_check_service.dart';
import 'package:digital_guardian_app/services/message_flagging_service.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GroqService.clearCache();
  });

  group('GroqService Unit Tests', () {
    test('analyzeMessage parses clean JSON response correctly', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), 'https://api.groq.com/openai/v1/chat/completions');
        expect(request.headers['Authorization'], 'Bearer test_key');

        final responseBody = {
          'choices': [
            {
              'message': {
                'content': jsonEncode({
                  'verdict': 'SCAM',
                  'risk_score': 95,
                  'reason': 'Urgent request for OTP',
                }),
              },
            },
          ],
        };
        return http.Response(jsonEncode(responseBody), 200);
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeMessage('URGENT: send your bank OTP now!');

      expect(result['verdict'], 'SCAM');
      expect(result['risk_score'], 95);
      expect(result['reason'], 'Urgent request for OTP');
    });

    test('analyzeMessage strips markdown fences (```json ... ```)', () async {
      final mockClient = MockClient((request) async {
        final responseBody = {
          'choices': [
            {
              'message': {
                'content': "```json\n{\n  \"verdict\": \"SAFE\",\n  \"risk_score\": 5,\n  \"reason\": \"Normal personal text\"\n}\n```",
              },
            },
          ],
        };
        return http.Response(jsonEncode(responseBody), 200);
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeMessage('Hi Mom, see you at 5pm.');

      expect(result['verdict'], 'SAFE');
      expect(result['risk_score'], 5);
      expect(result['reason'], 'Normal personal text');
    });

    test('analyzeApp parses HIGH RISK response correctly', () async {
      final mockClient = MockClient((request) async {
        final responseBody = {
          'choices': [
            {
              'message': {
                'content': jsonEncode({
                  'verdict': 'HIGH RISK',
                  'risk_score': 90,
                  'reason': 'Flashlight app requests SMS and microphone permissions.',
                }),
              },
            },
          ],
        };
        return http.Response(jsonEncode(responseBody), 200);
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeApp(
        'Flashlight Pro',
        'com.sketchy.flashlight',
        ['android.permission.SEND_SMS', 'android.permission.RECORD_AUDIO'],
      );

      expect(result['verdict'], 'HIGH RISK');
      expect(result['risk_score'], 90);
      expect(result['reason'], contains('Flashlight app requests SMS'));
    });

    test('handles API HTTP errors gracefully by returning UNKNOWN', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Rate limit exceeded', 429);
      });

      final service = GroqService(client: mockClient, apiKey: 'test_key');
      final result = await service.analyzeMessage('Any message');

      expect(result['verdict'], 'UNKNOWN');
      expect(result['risk_score'], 0);
    });

    test('handles missing API key without throwing', () async {
      final service = GroqService(apiKey: '');
      final result = await service.analyzeMessage('Test message');

      expect(result['verdict'], 'UNKNOWN');
      expect(result['reason'], contains('API key'));
    });
  });

  group('SafetyCheckService Whitelist & Groq Integration Tests', () {
    test('whitelisted apps (Amazon, BookMyShow, Flipkart, JioHotstar, LinkedIn, Meesho, Myntra) are marked SAFE and skip AI check', () async {
      bool aiWasCalled = false;

      final service = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Amazon India', packageName: 'in.amazon.mShop.android.shopping'),
          const AppInfo(appName: 'BookMyShow', packageName: 'com.bt.bms'),
          const AppInfo(appName: 'Flipkart', packageName: 'com.flipkart.android'),
          const AppInfo(appName: 'JioHotstar', packageName: 'in.startv.hotstar'),
          const AppInfo(appName: 'LinkedIn', packageName: 'com.linkedin.android'),
          const AppInfo(appName: 'Meesho', packageName: 'com.meesho.supply'),
          const AppInfo(appName: 'Myntra', packageName: 'com.myntra.android'),
          const AppInfo(appName: 'WhatsApp', packageName: 'com.whatsapp'),
          const AppInfo(appName: 'PhonePe', packageName: 'com.phonepe.app'),
        ],
        customPermissionsLoader: (pkg) async => [
          'android.permission.READ_CONTACTS',
          'android.permission.RECORD_AUDIO',
          'android.permission.ACCESS_FINE_LOCATION',
          'android.permission.READ_SMS',
          'android.permission.SEND_SMS',
        ],
        customAppAnalyzer: (appName, pkg, perms) async {
          aiWasCalled = true;
          return {'verdict': 'HIGH RISK', 'risk_score': 99, 'reason': 'Should not be called'};
        },
      );

      final report = await service.runSafetyCheck();

      expect(aiWasCalled, isFalse);
      expect(report.suspiciousCount, 0);
      expect(report.safeCount, 9);
      expect(report.hasThreats, isFalse);
    });

    test('apps with no dangerous permissions skip AI check and are marked SAFE', () async {
      bool aiWasCalled = false;

      final service = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Simple Clock', packageName: 'com.simple.clock'),
          const AppInfo(appName: 'Calculator', packageName: 'com.math.calculator'),
        ],
        customPermissionsLoader: (pkg) async => ['android.permission.VIBRATE'],
        customAppAnalyzer: (appName, pkg, perms) async {
          aiWasCalled = true;
          return {'verdict': 'HIGH RISK', 'risk_score': 99, 'reason': 'Should not be called'};
        },
      );

      final report = await service.runSafetyCheck();

      expect(aiWasCalled, isFalse);
      expect(report.suspiciousCount, 0);
      expect(report.safeCount, 2);
    });

    test('non-whitelisted apps invoke AI and flag HIGH RISK', () async {
      final service = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Trojan Game', packageName: 'com.malware.trojan'),
          const AppInfo(appName: 'Clean Notes', packageName: 'com.simple.notes'),
        ],
        customPermissionsLoader: (pkg) async => ['android.permission.SEND_SMS'],
        customAppAnalyzer: (appName, pkg, perms) async {
          if (pkg == 'com.malware.trojan') {
            return {
              'verdict': 'HIGH RISK',
              'risk_score': 98,
              'reason': 'Malicious app targeting SMS OTPs',
            };
          }
          return {
            'verdict': 'SAFE',
            'risk_score': 0,
            'reason': 'Safe note taking app',
          };
        },
      );

      final report = await service.runSafetyCheck();

      expect(report.suspiciousCount, 1);
      expect(report.safeCount, 1);
      expect(report.suspiciousApps.first.appName, 'Trojan Game');
      expect(report.suspiciousApps.first.isHighSeverity, isTrue);
      expect(report.suspiciousApps.first.reason, 'Malicious app targeting SMS OTPs');
    });
  });

  group('MessageFlaggingService Groq AI Integration Tests', () {
    test('analyzeMessage delegates to GroqService and returns verdict', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'verdict': 'SCAM',
                    'risk_score': 90,
                    'reason': 'Phishing attempt',
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final groq = GroqService(client: mockClient, apiKey: 'test_key');
      final service = MessageFlaggingService(groqService: groq);

      final result = await service.analyzeMessage('Click here to win a million dollars!');
      expect(result['verdict'], 'SCAM');
      expect(result['risk_score'], 90);
    });
  });
}
