import 'package:flutter/material.dart';

import 'app_typography.dart';

class AppColors {
  static const Color primary = Color(0xFF1E1E1E);
  static const Color secondary = Color(0xFF6B6B6B);
  static const Color tertiary = Color(0xFFDB2124);
  static const Color neutral = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF5F5F2);
  static const Color onSurface = Color(0xFF1E1E1E);
  static const Color border = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFFF1F1EE);
  static const Color error = Color(0xFFDB2124);

  static const Color brandBurgundy = Color(0xFF800020);
  static const Color statusSuccess = Color(0xFF166534);
  static const Color statusWarning = Color(0xFFB45309);
  static const Color statusError = Color(0xFFDB2124);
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
    final textTheme = _buildTextTheme();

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
      textTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),

      cardTheme: CardThemeData(
        color: AppColors.neutral,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),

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
          textStyle: textTheme.labelMedium,
        ),
      ),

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
          textStyle: textTheme.labelMedium,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.neutral,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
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
        labelStyle: textTheme.bodySmall?.copyWith(color: AppColors.secondary),
        hintStyle: textTheme.bodySmall?.copyWith(color: AppColors.secondary),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.neutral,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.secondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: textTheme.labelSmall,
      ),

      // Chip gaya pill editorial: garis tipis, tanpa centang, tanpa warna
      // bawaan Material 3 (abu-abu) yang tidak sesuai brand.
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.neutral,
        selectedColor: AppColors.primary,
        side: const BorderSide(color: AppColors.border, width: 1),
        labelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.neutral,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        showCheckmark: false,
      ),
    );
  }

  static TextTheme _buildTextTheme() {
    return TextTheme(
      displayLarge: AppTypography.display,
      displayMedium: AppTypography.display,
      displaySmall: AppTypography.headline,
      headlineLarge: AppTypography.display,
      headlineMedium: AppTypography.headline,
      headlineSmall: AppTypography.title,
      titleLarge: AppTypography.title,
      titleMedium: AppTypography.labelStrong,
      titleSmall: AppTypography.labelStrong,
      bodyLarge: AppTypography.body,
      bodyMedium: AppTypography.body,
      bodySmall: AppTypography.bodySmall,
      labelLarge: AppTypography.labelStrong,
      labelMedium: AppTypography.labelStrong,
      labelSmall: AppTypography.microLabel,
    );
  }
}
