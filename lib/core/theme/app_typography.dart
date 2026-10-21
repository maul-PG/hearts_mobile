import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Semantic typography tokens derived from DESIGN.md.
///
/// DESIGN.md is explicit: "Headlines should stay calm and spacious, with no
/// heavy tracking or decorative casing" and "Labels and navigation are
/// typically sentence case, not all caps".
///
/// So: editorial serif for statements, functional sans for everything else,
/// and zero aggressive letter-spacing across the board.
///
/// Fonts are bundled in `assets/fonts` rather than fetched at runtime, so
/// the interface keeps its typography even with no connectivity.
class AppTypography {
  const AppTypography._();

  // ---------------------------------------------------------------------
  // Editorial (Playfair Display) — hero lines, section titles, statements
  // ---------------------------------------------------------------------

  /// Large editorial statement. e.g. screen titles.
  static TextStyle get display => const TextStyle(
        fontFamily: 'PlayfairDisplay',
        fontSize: 32,
        fontWeight: FontWeight.w400,
        height: 38 / 32,
        color: AppColors.onSurface,
      );

  /// Mid editorial statement. e.g. sheet titles, price blocks.
  static TextStyle get headline => const TextStyle(
        fontFamily: 'PlayfairDisplay',
        fontSize: 24,
        fontWeight: FontWeight.w400,
        height: 29 / 24,
        color: AppColors.onSurface,
      );

  /// Small editorial statement. e.g. dialog titles, card headings.
  static TextStyle get title => const TextStyle(
        fontFamily: 'PlayfairDisplay',
        fontSize: 18,
        fontWeight: FontWeight.w400,
        height: 24 / 18,
        color: AppColors.onSurface,
      );

  /// Editorial accent for secondary statements.
  static TextStyle get titleAccent => const TextStyle(
        fontFamily: 'PlayfairDisplay',
        fontSize: 18,
        fontWeight: FontWeight.w400,
        height: 24 / 18,
        color: AppColors.secondary,
      );

  // ---------------------------------------------------------------------
  // Functional (Inter) — navigation, body copy, labels, system messaging
  // ---------------------------------------------------------------------

  /// Screen title inside an AppBar. Sentence case, editorial serif.
  static TextStyle get screenTitle => const TextStyle(
        fontFamily: 'PlayfairDisplay',
        fontSize: 22,
        fontWeight: FontWeight.w400,
        height: 30 / 22,
        color: AppColors.onSurface,
      );

  /// Small label above a group of controls. Sentence case, no tracking.
  static TextStyle get label => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 18 / 13,
        color: AppColors.secondary,
      );

  /// Emphasis label. Sentence case, no tracking.
  static TextStyle get labelStrong => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        color: AppColors.onSurface,
      );

  /// Uppercase micro-label is reserved for genuinely structural markers
  /// (status pills, category tags) and kept at a restrained tracking.
  static TextStyle get microLabel => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 10,
        fontWeight: FontWeight.w600,
        height: 14 / 10,
        letterSpacing: 0.8,
        color: AppColors.secondary,
      );

  static TextStyle get body => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        color: AppColors.onSurface,
      );

  static TextStyle get bodyMuted => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        color: AppColors.secondary,
      );

  static TextStyle get bodySmall => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 17 / 12,
        color: AppColors.secondary,
      );

  /// Monospace for hashes, addresses, tracking numbers.
  static TextStyle get mono => const TextStyle(
        fontFamily: 'monospace',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 18 / 12,
        color: AppColors.onSurface,
      );

  /// Price / numeric emphasis.
  static TextStyle get price => const TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 21 / 15,
        color: AppColors.onSurface,
      );
}
