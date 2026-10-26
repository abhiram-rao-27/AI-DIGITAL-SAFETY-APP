import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';
import 'package:digital_guardian_app/models/safety_check_result.dart';
import 'package:digital_guardian_app/services/safety_check_service.dart';
import 'package:digital_guardian_app/providers/emergency_provider.dart';
import 'package:digital_guardian_app/providers/medication_provider.dart';
import 'package:digital_guardian_app/screens/safety_check_screen.dart';
import 'package:digital_guardian_app/screens/home_screen.dart';
import 'package:digital_guardian_app/services/message_flagging_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SafetyCheckResult & SafetyScanReport Models', () {
    test('SafetyCheckResult fields and severity getters work', () {
      final highResult = SafetyCheckResult(
        appName: 'Unknown Spyware',
        packageName: 'com.shady.flashlight',
        flaggedPermissions: const ['android.permission.SEND_SMS', 'android.permission.RECORD_AUDIO'],
        allPermissions: const ['android.permission.SEND_SMS', 'android.permission.RECORD_AUDIO', 'android.permission.INTERNET'],
        severity: 'high',
        isSuspicious: true,
        reason: 'Can send SMS and record audio.',
      );

      expect(highResult.isHighSeverity, isTrue);
      expect(highResult.isMediumSeverity, isFalse);
      expect(highResult.flaggedPermissions.length, 2);

      final map = highResult.toMap();
      expect(map['app_name'], 'Unknown Spyware');
      expect(map['severity'], 'high');

      final reconstructed = SafetyCheckResult.fromMap(map);
      expect(reconstructed.appName, 'Unknown Spyware');
      expect(reconstructed.packageName, 'com.shady.flashlight');
      expect(reconstructed.isSuspicious, isTrue);
    });

    test('SafetyScanReport counts and hasThreats getter work', () {
      final report = SafetyScanReport(
        suspiciousApps: [
          const SafetyCheckResult(
            appName: 'Fake Game',
            packageName: 'com.fake.game',
            flaggedPermissions: ['android.permission.READ_SMS'],
            severity: 'high',
            isSuspicious: true,
            reason: 'Access to SMS',
          ),
        ],
        safeApps: [
          const SafetyCheckResult(
            appName: 'Calculator',
            packageName: 'com.android.calculator',
            flaggedPermissions: [],
            severity: 'safe',
            isSuspicious: false,
            reason: 'No dangerous permissions',
          ),
        ],
        totalScanned: 2,
        scanTime: DateTime.now(),
      );

      expect(report.totalScanned, 2);
      expect(report.suspiciousCount, 1);
      expect(report.safeCount, 1);
      expect(report.hasThreats, isTrue);
    });
  });

  group('SafetyCheckService Rule-Based Logic', () {
    test('flags suspicious app with dangerous permissions', () async {
      final service = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Free Wallpaper HD', packageName: 'com.random.wallpaper'),
          const AppInfo(appName: 'Calculator Plus', packageName: 'com.tools.calculator'),
          const AppInfo(appName: 'Google Maps', packageName: 'com.google.android.apps.maps'),
        ],
        customPermissionsLoader: (pkg) async {
          if (pkg == 'com.random.wallpaper') {
            return [
              'android.permission.SEND_SMS',
              'android.permission.READ_CONTACTS',
              'android.permission.INTERNET',
            ];
          } else if (pkg == 'com.tools.calculator') {
            return ['android.permission.VIBRATE'];
          } else if (pkg == 'com.google.android.apps.maps') {
            return ['android.permission.ACCESS_FINE_LOCATION'];
          }
          return [];
        },
      );

      final report = await service.runSafetyCheck();

      // Free Wallpaper HD should be suspicious
      expect(report.suspiciousCount, 1);
      final flaggedApp = report.suspiciousApps.first;
      expect(flaggedApp.appName, 'Free Wallpaper HD');
      expect(flaggedApp.packageName, 'com.random.wallpaper');
      expect(flaggedApp.isHighSeverity, isTrue); // SMS is high risk
      expect(flaggedApp.flaggedPermissions.contains('android.permission.SEND_SMS'), isTrue);
      expect(flaggedApp.flaggedPermissions.contains('android.permission.READ_CONTACTS'), isTrue);

      // Calculator & Google Maps should be safe
      expect(report.safeCount, 2);
      expect(report.safeApps.any((a) => a.packageName == 'com.tools.calculator'), isTrue);
      expect(report.safeApps.any((a) => a.packageName == 'com.google.android.apps.maps'), isTrue);
    });

    test('classifies single permission without SMS as medium risk', () async {
      final service = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Strange Game', packageName: 'com.strange.game'),
        ],
        customPermissionsLoader: (pkg) async => ['android.permission.RECORD_AUDIO'],
      );

      final report = await service.runSafetyCheck();
      expect(report.suspiciousCount, 1);
      expect(report.suspiciousApps.first.severity, 'medium');
    });

    test('customUninstallHandler is invoked on uninstallApp', () async {
      bool uninstalled = false;
      final service = SafetyCheckService(
        customUninstallHandler: (pkg) async {
          if (pkg == 'com.bad.app') {
            uninstalled = true;
            return true;
          }
          return false;
        },
      );

      final success = await service.uninstallApp('com.bad.app');
      expect(success, isTrue);
      expect(uninstalled, isTrue);
    });
  });

  group('SafetyCheckScreen Widget Tests', () {
    testWidgets('renders suspicious apps, uninstall button, and safe apps', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool uninstallRequested = false;

      final mockService = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Flashlight Pro', packageName: 'com.fake.flashlight'),
          const AppInfo(appName: 'Clean Clock', packageName: 'com.simple.clock'),
        ],
        customPermissionsLoader: (pkg) async {
          if (pkg == 'com.fake.flashlight') {
            return ['android.permission.SEND_SMS', 'android.permission.ACCESS_FINE_LOCATION'];
          }
          return [];
        },
        customUninstallHandler: (pkg) async {
          uninstallRequested = true;
          return true;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SafetyCheckScreen(
            safetyCheckService: mockService,
          ),
        ),
      );

      // Loading state
      expect(find.text('Scanning Installed Apps...'), findsOneWidget);

      await tester.pumpAndSettle();

      // Header and summary check
      expect(find.text('🛡️ Routine Safety Check'), findsOneWidget);
      expect(find.text('⚠️ 1 Suspicious App Found'), findsOneWidget);

      // Suspicious section
      expect(find.text('Flashlight Pro'), findsOneWidget);
      expect(find.text('com.fake.flashlight'), findsOneWidget);
      expect(find.text('High Risk'), findsOneWidget);
      expect(find.text('Uninstall App'), findsOneWidget);

      // Safe section
      expect(find.text('Safe Apps (1)'), findsOneWidget);

      // Tap "Uninstall App"
      await tester.tap(find.text('Uninstall App'));
      await tester.pumpAndSettle();

      // Dialog opens
      expect(find.text('Uninstall App?'), findsOneWidget);
      expect(find.text('Do you want to remove "Flashlight Pro" from your device?'), findsOneWidget);

      // Tap confirm "Uninstall" inside dialog
      final dialogUninstallButton = find.widgetWithText(ElevatedButton, 'Uninstall');
      await tester.tap(dialogUninstallButton);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(uninstallRequested, isTrue);
    });

    testWidgets('collapsible safe apps expands and shows apps', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final mockService = SafetyCheckService(
        customAppListLoader: () async => [
          const AppInfo(appName: 'Clean Notes', packageName: 'com.simple.notes'),
        ],
        customPermissionsLoader: (pkg) async => [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SafetyCheckScreen(
            safetyCheckService: mockService,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('✅ All Apps Passed Safety Check'), findsOneWidget);
      expect(find.text('Safe Apps (1)'), findsOneWidget);

      // Expand Safe Apps
      await tester.tap(find.text('Safe Apps (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Clean Notes'), findsOneWidget);
      expect(find.text('com.simple.notes'), findsOneWidget);
      expect(find.text('Safe'), findsOneWidget);
    });

    testWidgets('HomeScreen Safety Report tile navigates to SafetyCheckScreen', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => EmergencyProvider()),
            ChangeNotifierProvider(create: (_) => MedicationProvider()),
            ChangeNotifierProvider(create: (_) => MessageFlaggingService()),
          ],
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find the Safety Report action tile by its icon
      final safetyReportTile = find.byIcon(Icons.assignment_rounded);
      expect(safetyReportTile, findsOneWidget);

      await tester.tap(safetyReportTile);
      await tester.pumpAndSettle();

      // Verifies navigation to SafetyCheckScreen
      expect(find.text('🛡️ Routine Safety Check'), findsOneWidget);
    });
  });
}
