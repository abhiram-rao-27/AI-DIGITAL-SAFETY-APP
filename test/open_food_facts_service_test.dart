import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:digital_guardian_app/services/open_food_facts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FoodProduct', () {
    test('parses from Open Food Facts API response correctly', () {
      final json = {
        'code': '737628064502',
        'product_name': 'Peanut Butter Cookies',
        'nutrition_grades': 'd',
        'nutriments': {
          'energy-kcal_100g': 450,
          'sugars_100g': 22.5,
          'fat_100g': 18.0,
          'proteins_100g': 7.5,
        },
      };

      final product = FoodProduct.fromJson(json);
      expect(product.barcode, '737628064502');
      expect(product.productName, 'Peanut Butter Cookies');
      expect(product.nutritionGrade, 'd');
      expect(product.energyKcal, 450);
      expect(product.sugars, 22.5);
      expect(product.fat, 18.0);
      expect(product.proteins, 7.5);
    });

    test('serializes and deserializes from cache json correctly', () {
      final product = FoodProduct(
        barcode: '123456',
        productName: 'Organic Milk',
        nutritionGrade: 'b',
        nutriments: {'fat_100g': 3.5, 'sugars_100g': 4.8},
      );

      final jsonMap = product.toJson();
      final restored = FoodProduct.fromCacheJson(jsonMap);

      expect(restored.barcode, '123456');
      expect(restored.productName, 'Organic Milk');
      expect(restored.nutritionGrade, 'b');
      expect(restored.fat, 3.5);
      expect(restored.sugars, 4.8);
    });
  });

  group('OpenFoodFactsService', () {
    test('fetches product from API and caches it', () async {
      final mockClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://world.openfoodfacts.net/api/v2/product/737628064502?fields=product_name,nutriments,nutrition_grades',
        );
        return http.Response(
          json.encode({
            'status': 1,
            'code': '737628064502',
            'product': {
              'product_name': 'Rice Crackers',
              'nutrition_grades': 'b',
              'nutriments': {'sugars_100g': 1.2},
            },
          }),
          200,
        );
      });

      final service = OpenFoodFactsService(client: mockClient);

      // First call: gets from API
      final product = await service.fetchProduct('737628064502');
      expect(product, isNotNull);
      expect(product!.productName, 'Rice Crackers');
      expect(product.nutritionGrade, 'b');
      expect(product.sugars, 1.2);

      // Verify it was cached in SharedPreferences
      final cached = await service.getCachedProduct('737628064502');
      expect(cached, isNotNull);
      expect(cached!.productName, 'Rice Crackers');
    });

    test('returns cached product without hitting network if present', () async {
      final serviceWithFailClient = OpenFoodFactsService(
        client: MockClient((_) async => throw Exception('Network should not be called')),
      );

      // Pre-populate cache
      await serviceWithFailClient.saveProductToCache(
        '999999',
        const FoodProduct(
          barcode: '999999',
          productName: 'Cached Snack',
          nutritionGrade: 'a',
        ),
      );

      final product = await serviceWithFailClient.fetchProduct('999999');
      expect(product, isNotNull);
      expect(product!.productName, 'Cached Snack');
      expect(product.nutritionGrade, 'a');
    });

    test('returns null when product is not found (status 0)', () async {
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
      final product = await service.fetchProduct('0000000000000');
      expect(product, isNull);
    });
  });
}
