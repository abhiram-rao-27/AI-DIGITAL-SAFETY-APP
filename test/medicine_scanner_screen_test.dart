import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:digital_guardian_app/screens/medicine_scanner_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget createTestWidget() {
    return const MaterialApp(
      home: MedicineScannerScreen(),
    );
  }

  testWidgets('MedicineScannerScreen renders camera frame, buttons, and presets', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createTestWidget());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Scan Medicine Strip'), findsOneWidget);
    expect(find.text('Upload Photo'), findsOneWidget);
    expect(find.text('Enter Manually'), findsOneWidget);
    expect(find.text('⚡ Quick Test Samples (Tap to Verify):'), findsOneWidget);
    expect(find.byType(ActionChip), findsWidgets);
  });

  testWidgets('Manual medicine entry displays result card with valid status', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createTestWidget());
    await tester.pump(const Duration(milliseconds: 200));

    // Tap "Enter Manually"
    await tester.tap(find.text('Enter Manually'));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify dialog opened
    expect(find.text('Enter Medicine'), findsOneWidget);

    // Enter medicine details
    await tester.enterText(find.widgetWithText(TextField, 'Medicine Name *'), 'Paracetamol 500mg');
    await tester.enterText(find.widgetWithText(TextField, 'Dosage'), '500mg');
    await tester.enterText(find.widgetWithText(TextField, 'Expiry Date (YYYY-MM-DD or MM/YY)'), '2028-06-30');
    await tester.enterText(find.widgetWithText(TextField, 'Batch Number'), 'B-12345');

    // Tap "Save & Check"
    await tester.tap(find.text('Save & Check'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify result card content
    expect(find.text('Paracetamol 500mg'), findsOneWidget);
    expect(find.text('✅ Medicine is Valid (Safe to Take)'), findsOneWidget);
    expect(find.text('500mg'), findsOneWidget);
    expect(find.text('2028-06-30'), findsOneWidget);
    expect(find.text('B-12345'), findsOneWidget);
    expect(find.text('Mark Taken'), findsOneWidget);
    expect(find.text('Add Vault'), findsOneWidget);
    expect(find.text('Rescan'), findsOneWidget);
  });

  testWidgets('Manual entry with expired date displays expired warning banner', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createTestWidget());
    await tester.pump(const Duration(milliseconds: 200));

    // Tap "Enter Manually"
    await tester.tap(find.text('Enter Manually'));
    await tester.pump(const Duration(milliseconds: 300));

    // Enter expired medicine details
    await tester.enterText(find.widgetWithText(TextField, 'Medicine Name *'), 'Amoxicillin 250mg');
    await tester.enterText(find.widgetWithText(TextField, 'Expiry Date (YYYY-MM-DD or MM/YY)'), '2023-01-15');

    // Tap "Save & Check"
    await tester.tap(find.text('Save & Check'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify expired warning is rendered
    expect(find.text('⚠️ WARNING: EXPIRED MEDICINE (Do Not Take!)'), findsOneWidget);
    expect(find.text('Amoxicillin 250mg'), findsOneWidget);
  });

}
