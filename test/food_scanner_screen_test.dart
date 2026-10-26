import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:convert';
import 'package:digital_guardian_app/screens/food_scanner_screen.dart';
import 'package:digital_guardian_app/services/open_food_facts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget createTestWidget(OpenFoodFactsService service) {
    return MaterialApp(
      home: FoodScannerScreen(foodService: service),
    );
  }

  testWidgets('FoodScannerScreen renders search bar, quick test chips, and controls', (tester) async {
    final mockClient = MockClient((request) async => http.Response('{}', 404));
    final service = OpenFoodFactsService(client: mockClient);

    await tester.pumpWidget(createTestWidget(service));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Enter food barcode (e.g. 737628064502)'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('⚡ Quick Test Samples (Tap to Scan):'), findsOneWidget);
    expect(find.text('🍪 Cookies'), findsOneWidget);
    expect(find.text('🍫 Nutella'), findsOneWidget);
    expect(find.text('Flash OFF'), findsOneWidget);
    expect(find.text('Enter Code'), findsOneWidget);
  });

  testWidgets('FoodScannerScreen displays product info on successful search', (tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        json.encode({
          'status': 1,
          'code': '737628064502',
          'product': {
            'product_name': 'Crunchy Peanut Cookies',
            'nutrition_grades': 'c',
            'nutriments': {
              'energy-kcal_100g': 480,
              'sugars_100g': 18.5,
              'fat_100g': 22.0,
              'proteins_100g': 8.0,
              'salt_100g': 0.6,
            },
          },
        }),
        200,
      );
    });
    final service = OpenFoodFactsService(client: mockClient);

    await tester.pumpWidget(createTestWidget(service));
    await tester.pump(const Duration(milliseconds: 100));

    // Type barcode and search
    await tester.enterText(find.byType(TextField).first, '737628064502');
    await tester.tap(find.text('Search'));
    await tester.pump(); // Start search

    await tester.pump(const Duration(milliseconds: 300));

    // Verify result sheet displays product details
    expect(find.text('Product Details'), findsOneWidget);
    expect(find.text('Crunchy Peanut Cookies'), findsOneWidget);
    expect(find.text('NUTRI-SCORE C'), findsOneWidget);
    expect(find.text('480 kcal'), findsOneWidget);
    expect(find.text('18.5 g'), findsOneWidget);
    expect(find.text('Scan Another Item'), findsOneWidget);
  });

  testWidgets('FoodScannerScreen displays not found error message when product is null', (tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        json.encode({
          'status': 0,
          'status_verbose': 'product not found',
        }),
        200,
      );
    });
    final service = OpenFoodFactsService(client: mockClient);

    await tester.pumpWidget(createTestWidget(service));
    await tester.pump(const Duration(milliseconds: 100));

    // Type invalid barcode and tap Search
    await tester.enterText(find.byType(TextField).first, '0000000000000');
    await tester.tap(find.text('Search'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Product not found. Please try again.'), findsWidgets);
    expect(find.text('Try Again'), findsOneWidget);
  });
}
