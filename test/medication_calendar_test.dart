import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:digital_guardian_app/models/medication_history.dart';
import 'package:digital_guardian_app/services/database_service.dart';
import 'package:digital_guardian_app/providers/medication_provider.dart';
import 'package:digital_guardian_app/providers/emergency_provider.dart';
import 'package:digital_guardian_app/screens/medication_calendar_screen.dart';
import 'package:digital_guardian_app/screens/home_screen.dart';
import 'package:digital_guardian_app/services/message_flagging_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MedicationHistoryRecord Model', () {
    test('toMap and fromMap work accurately', () {
      final record = MedicationHistoryRecord(
        id: 1,
        date: '2026-10-21',
        medicineName: 'Paracetamol',
        status: 'taken',
      );

      final map = record.toMap();
      expect(map['id'], 1);
      expect(map['date'], '2026-10-21');
      expect(map['medicine_name'], 'Paracetamol');
      expect(map['status'], 'taken');

      final reconstructed = MedicationHistoryRecord.fromMap(map);
      expect(reconstructed.id, 1);
      expect(reconstructed.date, '2026-10-21');
      expect(reconstructed.medicineName, 'Paracetamol');
      expect(reconstructed.isTaken, isTrue);
      expect(reconstructed.isMissed, isFalse);
    });

    test('status missed evaluates isMissed to true', () {
      final record = MedicationHistoryRecord(
        date: '2026-10-21',
        medicineName: 'Dolo 650',
        status: 'missed',
      );
      expect(record.isTaken, isFalse);
      expect(record.isMissed, isTrue);
    });
  });

  group('DatabaseService Medication History operations', () {
    test('save and retrieve medication history records', () async {
      final dbService = DatabaseService();
      await dbService.deleteAllMedicationHistory();

      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final record1 = MedicationHistoryRecord(
        date: todayStr,
        medicineName: 'Dolo 650',
        status: 'taken',
      );

      final id = await dbService.saveMedicationHistoryRecord(record1);
      expect(id, isNonZero);

      final forDate = await dbService.getMedicationHistoryForDate(todayStr);
      expect(forDate.length, 1);
      expect(forDate.first.medicineName, 'Dolo 650');
      expect(forDate.first.status, 'taken');

      // Update same medicine to missed
      await dbService.markMedicationMissed(medicineName: 'Dolo 650', date: todayStr);
      final updated = await dbService.getMedicationHistoryForDate(todayStr);
      expect(updated.length, 1);
      expect(updated.first.status, 'missed');
    });

    test('getMedicationHistoryRange filters by date range correctly', () async {
      final dbService = DatabaseService();
      await dbService.deleteAllMedicationHistory();

      await dbService.saveMedicationHistoryRecord(
        const MedicationHistoryRecord(date: '2026-10-01', medicineName: 'Med A', status: 'taken'),
      );
      await dbService.saveMedicationHistoryRecord(
        const MedicationHistoryRecord(date: '2026-10-15', medicineName: 'Med B', status: 'taken'),
      );
      await dbService.saveMedicationHistoryRecord(
        const MedicationHistoryRecord(date: '2026-10-31', medicineName: 'Med C', status: 'missed'),
      );

      final range = await dbService.getMedicationHistoryRange('2026-10-10', '2026-10-20');
      expect(range.length, 1);
      expect(range.first.medicineName, 'Med B');
    });
  });

  group('MedicationProvider', () {
    test('loads vault medications and matches scanned names', () async {
      final dbService = DatabaseService();
      await dbService.saveEmergencyInfo({
        'medications': 'Paracetamol 500mg, Dolo 650, Aspirin',
      });

      final provider = MedicationProvider(databaseService: dbService);
      await provider.loadTodayMedications();

      expect(provider.vaultMedications.length, 3);
      expect(provider.vaultMedications.contains('Dolo 650'), isTrue);

      // Substring matching
      expect(provider.findMatchingVaultMedicine('Paracetamol'), 'Paracetamol 500mg');
      expect(provider.findMatchingVaultMedicine('dolo 650'), 'Dolo 650');
      expect(provider.findMatchingVaultMedicine('Aspirin 75mg'), 'Aspirin');
      expect(provider.findMatchingVaultMedicine('Unknown Medicine'), isNull);
    });

    test('marks as taken, updates today progress and day status', () async {
      final dbService = DatabaseService();
      await dbService.saveEmergencyInfo({
        'medications': 'Paracetamol, Dolo 650',
      });

      final provider = MedicationProvider(databaseService: dbService);
      await provider.loadTodayMedications();

      expect(provider.totalMedicationsCount, 2);
      expect(provider.takenTodayCount, 0);
      expect(provider.todayProgress, 0.0);

      final today = DateTime.now();

      // None taken
      expect(provider.getDayStatus(today), DayMedicationStatus.noneTaken);

      // Mark one taken
      await provider.markAsTaken('Paracetamol');
      expect(provider.isTakenToday('Paracetamol'), isTrue);
      expect(provider.isTakenToday('Dolo 650'), isFalse);
      expect(provider.takenTodayCount, 1);
      expect(provider.todayProgress, 0.5);
      expect(provider.getDayStatus(today), DayMedicationStatus.partiallyTaken);

      // Mark second taken -> All taken
      await provider.markAsTaken('Dolo 650');
      expect(provider.takenTodayCount, 2);
      expect(provider.todayProgress, 1.0);
      expect(provider.getDayStatus(today), DayMedicationStatus.allTaken);

      // Toggle status to missed
      await provider.toggleStatus('Paracetamol');
      expect(provider.isTakenToday('Paracetamol'), isFalse);
      expect(provider.takenTodayCount, 1);
    });
  });

  group('MedicationCalendarScreen & HomeScreen Checklist Widget', () {
    testWidgets('MedicationCalendarScreen renders calendar, legend and checklist', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final dbService = DatabaseService();
      await dbService.saveEmergencyInfo({
        'medications': 'Paracetamol, Dolo 650',
      });

      final medProvider = MedicationProvider(databaseService: dbService);
      await medProvider.loadTodayMedications();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: medProvider),
            ChangeNotifierProvider(create: (_) => EmergencyProvider()),
            ChangeNotifierProvider(create: (_) => MessageFlaggingService()),
          ],
          child: const MaterialApp(
            home: MedicationCalendarScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header
      expect(find.text('📅 Medication Calendar'), findsOneWidget);

      // Check legend items
      expect(find.text('All Taken'), findsOneWidget);
      expect(find.text('Partially Taken'), findsOneWidget);
      expect(find.text('None Taken'), findsOneWidget);

      // Check scheduled meds in checklist
      expect(find.text('Paracetamol'), findsOneWidget);
      expect(find.text('Dolo 650'), findsOneWidget);

      // Tap 'Mark Taken' on Paracetamol
      final markTakenButtons = find.text('Mark Taken');
      expect(markTakenButtons, findsWidgets);
      await tester.tap(markTakenButtons.first);
      await tester.pumpAndSettle();

      // Should now show 'Taken'
      expect(find.text('Taken'), findsWidgets);
    });

    testWidgets('HomeScreen displays today medication checklist card', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final dbService = DatabaseService();
      await dbService.saveEmergencyInfo({
        'medications': 'Paracetamol 500mg, Calpol',
      });

      final medProvider = MedicationProvider(databaseService: dbService);
      await medProvider.loadTodayMedications();
      await medProvider.markAsTaken('Calpol');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: medProvider),
            ChangeNotifierProvider(create: (_) => EmergencyProvider()),
            ChangeNotifierProvider(create: (_) => MessageFlaggingService()),
          ],
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Expect checklist text: "Today's Medicines: 1/2 taken"
      expect(find.text("Today's Medicines: 1/2 taken"), findsOneWidget);
      expect(find.text("Calendar"), findsOneWidget);

      // Tap on the checklist widget
      await tester.tap(find.text("Today's Medicines: 1/2 taken"));
      await tester.pumpAndSettle();

      // Should navigate to MedicationCalendarScreen
      expect(find.text('📅 Medication Calendar'), findsOneWidget);
    });
  });
}
