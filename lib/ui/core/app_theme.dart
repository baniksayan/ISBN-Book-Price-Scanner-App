import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared application theme definitions.
abstract final class AppTheme {
  static const Color _seedColor = Color(0xFF1F4E5F);
  static const Color surfaceWarm = Color(0xFFFAF9F6);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color inkPrimary = Color(0xFF171A1C);
  static const Color inkSecondary = Color(0xFF5D646B);
  static const Color accentTeal = Color(0xFF1F4E5F);
  static const Color accentTealDark = Color(0xFF163A47);
  static const Color accentAmber = Color(0xFFB45309); // >= 4.5:1 on white
  static const Color highlightAmber = Color(0xFFF59E0B);
  static const Color successGreen = Color(0xFF15803D);
  static const Color successGreenText = Color(0xFF166534); // >= 4.5:1 on tint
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
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: cardWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accentTeal,
        circularTrackColor: accentTeal.withValues(alpha: 0.14),
        linearTrackColor: accentTeal.withValues(alpha: 0.14),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: inkPrimary,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
