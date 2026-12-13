import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Enforces device-appropriate orientation policies:
/// - Mobile phones (`shortestSide < 600dp`): strict portrait lock.
/// - Tablets / unfolded foldables (`shortestSide >= 600dp`): portrait + landscape.
abstract final class DeviceOrientationPolicy {
  /// Breakpoint in logical dp separating mobile handsets from tablets.
  static const double tabletShortestSideBreakpoint = 600.0;

  /// Returns `true` when [shortestSideDp] represents a tablet-sized screen.
  static bool isTabletShortestSide(double shortestSideDp) {
    return shortestSideDp >= tabletShortestSideBreakpoint;
  }

  /// Returns the allowed orientations for a display with [shortestSideDp].
  static List<DeviceOrientation> allowedOrientationsForShortestSide(
    double shortestSideDp,
  ) {
    if (isTabletShortestSide(shortestSideDp)) {
      return const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ];
    }
    return const [DeviceOrientation.portraitUp];
  }

  /// Reads the active view's physical metrics and applies the orientation lock.
  static Future<void> applyForCurrentDisplay() async {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;

    final view = views.first;
    final dpr = view.devicePixelRatio;
    if (dpr <= 0) return;

    final shortestSideDp = view.physicalSize.shortestSide / dpr;
    await SystemChrome.setPreferredOrientations(
      allowedOrientationsForShortestSide(shortestSideDp),
    );
  }
}
