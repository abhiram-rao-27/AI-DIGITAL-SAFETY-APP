import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Model representing a food product from Open Food Facts.
class FoodProduct {
  final String barcode;
  final String productName;
  final String? nutritionGrade;
  final Map<String, dynamic> nutriments;

  const FoodProduct({
    required this.barcode,
    required this.productName,
    this.nutritionGrade,
    this.nutriments = const {},
  });

  /// Factory constructor to parse Open Food Facts JSON response.
  factory FoodProduct.fromJson(
    Map<String, dynamic> json, {
    String barcode = '',
  }) {
    final rawNutriments = json['nutriments'];
    Map<String, dynamic> parsedNutriments = {};
    if (rawNutriments is Map<String, dynamic>) {
      parsedNutriments = Map<String, dynamic>.from(rawNutriments);
    } else if (rawNutriments is Map) {
      parsedNutriments = rawNutriments.map((k, v) => MapEntry(k.toString(), v));
    }

    final code =
        json['code'] as String? ?? json['barcode'] as String? ?? barcode;
    final name =
        json['product_name'] as String? ??
        json['product_name_en'] as String? ??
        json['generic_name'] as String? ??
        'Unknown Product';

    final gradeRaw =
        json['nutrition_grades'] ??
        json['nutrition_grade_fr'] ??
        json['nutrition_grades_tags'];
    String? grade;
    if (gradeRaw != null) {
      if (gradeRaw is List && gradeRaw.isNotEmpty) {
        grade = gradeRaw.first.toString().toLowerCase();
      } else {
        grade = gradeRaw.toString().toLowerCase();
      }
    }

    return FoodProduct(
      barcode: code,
      productName: name,
      nutritionGrade: grade,
      nutriments: parsedNutriments,
    );
  }

  /// Converts this [FoodProduct] to a JSON-serializable Map for local storage caching.
  Map<String, dynamic> toJson() {
    return {
      'barcode': barcode,
      'product_name': productName,
      'nutrition_grades': nutritionGrade,
      'nutriments': nutriments,
    };
  }

  /// Factory constructor to instantiate a [FoodProduct] from cached JSON.
  factory FoodProduct.fromCacheJson(Map<String, dynamic> json) {
    final rawNutriments = json['nutriments'];
    Map<String, dynamic> parsedNutriments = {};
    if (rawNutriments is Map<String, dynamic>) {
      parsedNutriments = Map<String, dynamic>.from(rawNutriments);
    } else if (rawNutriments is Map) {
      parsedNutriments = rawNutriments.map((k, v) => MapEntry(k.toString(), v));
    }

    return FoodProduct(
      barcode: json['barcode'] as String? ?? '',
      productName: json['product_name'] as String? ?? 'Unknown Product',
      nutritionGrade: json['nutrition_grades'] as String?,
      nutriments: parsedNutriments,
    );
  }

  // Convenience helper getters for common nutritional values
  num? get energyKcal =>
      _parseNum(nutriments['energy-kcal_100g'] ?? nutriments['energy-kcal']);
  num? get sugars =>
      _parseNum(nutriments['sugars_100g'] ?? nutriments['sugars']);
  num? get fat => _parseNum(nutriments['fat_100g'] ?? nutriments['fat']);
  num? get saturatedFat => _parseNum(
    nutriments['saturated-fat_100g'] ?? nutriments['saturated-fat'],
  );
  num? get proteins =>
      _parseNum(nutriments['proteins_100g'] ?? nutriments['proteins']);
  num? get salt => _parseNum(nutriments['salt_100g'] ?? nutriments['salt']);
  num? get sodium =>
      _parseNum(nutriments['sodium_100g'] ?? nutriments['sodium']);
  num? get fiber => _parseNum(nutriments['fiber_100g'] ?? nutriments['fiber']);

  static num? _parseNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }
}

/// Service to interact with the Open Food Facts API with local caching.
class OpenFoodFactsService {
  static const String _cachePrefix = 'cached_food_product_';
  final http.Client _client;

  OpenFoodFactsService({http.Client? client})
    : _client = client ?? http.Client();

  /// Fetches food product information for the given [barcode].
  ///
  /// - Checks local cache (`shared_preferences`) first.
  /// - Builds URL: `https://world.openfoodfacts.net/api/v2/product/${barcode}?fields=product_name,nutriments,nutrition_grades`
  /// - Performs GET request using `http`.
  /// - Handles product not found (status 0) by returning `null`.
  /// - Caches successful product responses to local storage.
  Future<FoodProduct?> fetchProduct(String barcode) async {
    final cleanBarcode = barcode.trim();
    if (cleanBarcode.isEmpty) {
      return null;
    }

    try {
      // 1. Check local cache first
      final cachedProduct = await getCachedProduct(cleanBarcode);
      if (cachedProduct != null) {
        debugPrint(
          '[OpenFoodFactsService] Cache hit for barcode: $cleanBarcode',
        );
        return cachedProduct;
      }

      // 2. Build the API URL
      final uri = Uri.parse(
        'https://world.openfoodfacts.net/api/v2/product/$cleanBarcode?fields=product_name,nutriments,nutrition_grades',
      );

      // 3. Make GET request
      final response = await _client.get(
        uri,
        headers: {
          'User-Agent': 'DigitalGuardianApp/1.0 (digital-safety-app)',
          'Accept': 'application/json',
        },
      );

      // 4. Parse response
      if (response.statusCode == 200) {
        final Map<String, dynamic> data =
            json.decode(response.body) as Map<String, dynamic>;

        // Handle case where status code is 0 (product not found)
        final status = data['status'];
        if (status == 0 || status == '0' || data['product'] == null) {
          debugPrint(
            '[OpenFoodFactsService] Product not found (status 0) for barcode: $cleanBarcode',
          );
          return null;
        }

        final productData = data['product'] as Map<String, dynamic>;
        final product = FoodProduct.fromJson(
          productData,
          barcode: cleanBarcode,
        );

        // 5. Save to local cache
        await saveProductToCache(cleanBarcode, product);
        return product;
      } else {
        debugPrint(
          '[OpenFoodFactsService] HTTP ${response.statusCode} for barcode: $cleanBarcode',
        );
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint(
        '[OpenFoodFactsService] Error fetching product ($cleanBarcode): $e\n$stackTrace',
      );
      return null;
    }
  }

  /// Retrieves a [FoodProduct] from local storage cache if available.
  Future<FoodProduct?> getCachedProduct(String barcode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = '$_cachePrefix$barcode';
      final cachedData = prefs.getString(cacheKey);

      if (cachedData != null && cachedData.isNotEmpty) {
        final Map<String, dynamic> jsonMap =
            json.decode(cachedData) as Map<String, dynamic>;
        return FoodProduct.fromCacheJson(jsonMap);
      }
    } catch (e) {
      debugPrint('[OpenFoodFactsService] Error reading cache for $barcode: $e');
    }
    return null;
  }

  /// Saves a [FoodProduct] to local storage cache (`shared_preferences`).
  Future<bool> saveProductToCache(String barcode, FoodProduct product) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = '$_cachePrefix$barcode';
      final jsonString = json.encode(product.toJson());
      return await prefs.setString(cacheKey, jsonString);
    } catch (e) {
      debugPrint('[OpenFoodFactsService] Error saving cache for $barcode: $e');
      return false;
    }
  }

  /// Removes a cached product from local storage.
  Future<bool> removeCachedProduct(String barcode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove('$_cachePrefix$barcode');
    } catch (e) {
      debugPrint(
        '[OpenFoodFactsService] Error removing cache for $barcode: $e',
      );
      return false;
    }
  }

  /// Clears all cached food products.
  Future<void> clearAllCachedProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((key) => key.startsWith(_cachePrefix));
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('[OpenFoodFactsService] Error clearing food cache: $e');
    }
  }
}
