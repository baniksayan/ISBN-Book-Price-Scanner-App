import 'package:flutter/material.dart';

/// Shared application theme definitions.
abstract final class AppTheme {
  static const Color _seedColor = Color(0xFF1F4E5F);
  static const Color surfaceWarm = Color(0xFFFAF9F6);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color inkPrimary = Color(0xFF171A1C);
  static const Color inkSecondary = Color(0xFF5D646B);
  static const Color accentTeal = Color(0xFF1F4E5F);
  static const Color accentAmber = Color(0xFFD97706);
  static const Color successGreen = Color(0xFF15803D);
  static const Color dangerRed = Color(0xFFB91C1C);

  /// Light theme tailored for quick high-contrast reading in a bookstore.
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
      surface: surfaceWarm,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceWarm,
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceWarm,
        foregroundColor: inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: cardWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
      ),
    );
  }
}
