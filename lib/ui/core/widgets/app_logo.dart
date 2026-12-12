import 'package:flutter/material.dart';

import '../app_constants.dart';
import '../app_theme.dart';

/// Displays the decorative Book Store logo with graceful asset fallback.
class AppLogo extends StatelessWidget {
  /// Creates an [AppLogo] with square dimensions [size].
  const AppLogo({super.key, this.size = 88, this.showShadow = true});

  final double size;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.24);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: showShadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Image.asset(
            AppConstants.appLogoAsset,
            width: size,
            height: size,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) {
              return ColoredBox(
                color: AppTheme.accentTeal,
                child: Icon(
                  Icons.menu_book_rounded,
                  size: size * 0.54,
                  color: AppTheme.surfaceWarm,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
