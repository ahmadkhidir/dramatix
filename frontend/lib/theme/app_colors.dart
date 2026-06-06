/// Dramatix brand color palette.
///
/// Canonical design tokens used throughout the app.
/// See docs/Dramatix/branding.md for the complete style guide.
library;

import 'package:flutter/material.dart';

/// Brand color tokens — single source of truth.
final class AppColors {
  AppColors._();

  /// Primary brand accent — CTAs, logo mark, key actions
  static const Color dramaticCrimson = Color(0xFFD4343E);

  /// Secondary — highlights, premium indicators, featured content
  static const Color stageGold = Color(0xFFF5A623);

  /// Dark backgrounds — headers, video player chrome
  static const Color backstageBlack = Color(0xFF1A1A2E);

  /// Light backgrounds — cards, input fields, text surfaces
  static const Color scriptWhite = Color(0xFFF8F5F0);

  /// Muted — secondary text, disabled states, dividers
  static const Color sceneGray = Color(0xFF6B7280);

  /// Semantic: success states, approved segments
  static const Color successGreen = Color(0xFF2E7D32);

  /// Semantic: low credit warnings
  static const Color warningAmber = Color(0xFFE65100);

  /// Semantic: errors, failed segments, destructive actions
  static const Color errorRed = Color(0xFFC62828);
}
