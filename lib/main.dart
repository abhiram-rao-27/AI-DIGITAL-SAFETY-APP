import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'providers/emergency_provider.dart';
import 'providers/medication_provider.dart';
import 'screens/home_screen.dart';
import 'screens/food_scanner_screen.dart';
import 'screens/medicine_scanner_screen.dart';
import 'screens/emergency_vault_screen.dart';
import 'screens/medication_calendar_screen.dart';
import 'screens/safety_report_screen.dart';
import 'screens/safety_check_screen.dart';
import 'services/message_flagging_service.dart';
import 'screens/message_review_screen.dart';
import 'screens/settings_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  await dotenv.load(fileName: ".env");

  // Initialize notifications and request permissions (Android 13+)
  NotificationService.navigatorKey = navigatorKey;
  final notificationService = NotificationService();
  await notificationService.initialize();
  await notificationService.requestNotificationsPermission();

  // If app was launched by tapping a notification, navigate to destination
  final launchDetails = await notificationService.getNotificationAppLaunchDetails();
  if (launchDetails?.didNotificationLaunchApp ?? false) {
    final payload = launchDetails?.notificationResponse?.payload;
    if (payload != null && payload.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState?.pushNamed(payload);
      });
    }
  }

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('en'),
        Locale('kn'),
        Locale('hi'),
      ],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'), 
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => EmergencyProvider()),
        ChangeNotifierProvider(
          create: (context) => MedicationProvider()..loadTodayMedications(),
        ),
        ChangeNotifierProvider(
          create: (context) => MessageFlaggingService()..initialize(),
        ),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Digital Guardian',
        localizationsDelegates: context.localizationDelegates,
        supportedLocales: context.supportedLocales,
        locale: context.locale,
        theme: AppTheme.theme,
        home: const HomeScreen(),
        routes: {
          '/home': (context) => const HomeScreen(),
          '/food_scanner': (context) => const FoodScannerScreen(),
          '/medicine_scanner': (context) => const MedicineScannerScreen(),
          '/emergency_vault': (context) => const EmergencyVaultScreen(),
          '/medication_calendar': (context) => const MedicationCalendarScreen(),
          '/safety_report': (context) => const SafetyReportScreen(),
          '/safety_check': (context) => const SafetyCheckScreen(),
          '/message_review': (context) => const MessageReviewScreen(),
          '/settings': (context) => const SettingsScreen(),
        },
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}

