import 'package:flutter/material.dart';

class AppColors {
  // Vestiaire Collective Aesthetic Palette (from DESIGN.md)
  static const Color primary = Color(0xFF1E1E1E); // Deep Near-Black
  static const Color secondary = Color(0xFF6B6B6B); // Muted Graphite Gray
  static const Color tertiary = Color(0xFFDB2124); // Vivid Sale Red / Accent
  static const Color neutral = Color(0xFFFFFFFF); // Pure White
  static const Color surface = Color(0xFFF5F5F2); // Soft Alabaster
  static const Color onSurface = Color(0xFF1E1E1E);
  static const Color border = Color(0xFFE5E7EB); // Neutral 1px Border
  static const Color muted = Color(0xFFF1F1EE); // Pale Warm Gray Banner
  static const Color error = Color(0xFFDB2124);

  // Semantic Status Colors
  static const Color statusSuccess = Color(0xFF166534); // Verified / Completed
  static const Color statusWarning = Color(0xFFB45309); // In Escrow / Pending
  static const Color statusError = Color(0xFFDB2124); // Tampered / Cancelled
}

class AppSpacing {
  static const double xs = 2.0;
  static const double sm = 10.0;
  static const double md = 20.0;
  static const double lg = 24.0;
  static const double xl = 38.0;
}

class AppRadius {
  static const double none = 0.0;
  static const double sm = 4.0;
  static const double md = 8.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double full = 9999.0;
  static const double pill = 9999.0;
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.surface,
      primaryColor: AppColors.primary,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: AppColors.primary,
        onPrimary: AppColors.neutral,
        secondary: AppColors.secondary,
        onSecondary: AppColors.neutral,
        error: AppColors.error,
        onError: AppColors.neutral,
        surface: AppColors.surface,
        onSurface: AppColors.onSurface,
      ),
      fontFamily: 'sans-serif',

      // AppBar Theme (Editorial, flat, minimal)
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.primary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          fontFamily: 'serif',
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: AppColors.primary),
      ),

      // Card Theme (Flat, 1px border, 8px radius)
      cardTheme: CardThemeData(
        color: AppColors.neutral,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),

      // Primary Button Theme (Dark Near-Black pill button, 48px height)
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.neutral,
          elevation: 0,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
          ),
        ),
      ),

      // Secondary Button Theme (White pill with border, 48px height)
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.neutral,
          foregroundColor: AppColors.primary,
          elevation: 0,
          minimumSize: const Size(double.infinity, 48),
          side: const BorderSide(color: AppColors.border, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
          ),
        ),
      ),

      // Input Decoration Theme (Pill input with neutral border)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.neutral,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.full),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.full),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.full),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.full),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
        labelStyle: const TextStyle(color: AppColors.secondary, fontSize: 14),
        hintStyle: const TextStyle(color: AppColors.secondary, fontSize: 14),
      ),

      // Bottom Navigation Bar Theme
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.neutral,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.secondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
      ),
    );
  }
}
