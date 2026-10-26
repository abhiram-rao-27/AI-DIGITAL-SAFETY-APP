import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:digital_guardian_app/screens/home_screen.dart';
import 'package:digital_guardian_app/providers/medication_provider.dart';
import 'package:digital_guardian_app/providers/emergency_provider.dart';
import 'package:digital_guardian_app/services/message_flagging_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('HomeScreen renders without overflow on 360x800 screen', (tester) async {
    final originalOnError = FlutterError.onError;
    final caughtErrors = <dynamic>[];
    FlutterError.onError = (FlutterErrorDetails details) {
      debugPrint('DETAILS: ${details.toString()}');
      caughtErrors.add(details.exception);
    };
    addTearDown(() {
      FlutterError.onError = originalOnError;
    });
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MedicationProvider()),
          ChangeNotifierProvider(create: (_) => EmergencyProvider()),
          ChangeNotifierProvider.value(value: MessageFlaggingService()),
        ],
        child: const MaterialApp(
          home: HomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    FlutterError.onError = originalOnError;

    debugPrint('Caught errors: $caughtErrors');
    expect(caughtErrors, isEmpty);
  });

  testWidgets('HomeScreen renders without overflow with large text scale', (tester) async {
    final originalOnError = FlutterError.onError;
    final caughtErrors = <dynamic>[];
    FlutterError.onError = (FlutterErrorDetails details) {
      debugPrint('DETAILS: ${details.toString()}');
      caughtErrors.add(details.exception);
    };
    addTearDown(() {
      FlutterError.onError = originalOnError;
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MedicationProvider()),
          ChangeNotifierProvider(create: (_) => EmergencyProvider()),
          ChangeNotifierProvider.value(value: MessageFlaggingService()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    FlutterError.onError = originalOnError;

    expect(caughtErrors, isEmpty);
  });
}
