import 'package:flutter/material.dart';

class AppTheme {
  // Color definitions (DO NOT CHANGE)
  static const Color calmBlue = Color(0xFF2E6B9E);
  static const Color softMint = Color(0xFF7BC8A4);
  static const Color gentleCoral = Color(0xFFFF6B6B);
  static const Color warmPeach = Color(0xFFFFB07C);
  static const Color creamWhite = Color(0xFFFDF8F0);
  static const Color charcoal = Color(0xFF2D2D2D);
  static const Color softGray = Color(0xFF8A7E72);
  static const Color lightGray = Color(0xFFE8E0D8);
  static const Color goldenYellow = Color(0xFFFFD93D);

  // ThemeData
  static ThemeData get theme {
    return ThemeData(
      primaryColor: calmBlue,
      scaffoldBackgroundColor: creamWhite,
      appBarTheme: const AppBarTheme(
        backgroundColor: calmBlue,
        foregroundColor: creamWhite,
        centerTitle: true,
        elevation: 0,
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: charcoal,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: charcoal,
        ),
        bodyLarge: TextStyle(fontSize: 18, color: charcoal),
        bodyMedium: TextStyle(fontSize: 16, color: softGray),
        bodySmall: TextStyle(fontSize: 14, color: softGray),
      ),
      cardTheme: CardThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        margin: const EdgeInsets.all(8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightGray,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: calmBlue, width: 2),
        ),
      ),
      buttonTheme: ButtonThemeData(
        buttonColor: calmBlue,
        textTheme: ButtonTextTheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: calmBlue,
          foregroundColor: creamWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        selectedItemColor: calmBlue,
        unselectedItemColor: softGray,
        backgroundColor: creamWhite,
      ),
    );
  }
}
