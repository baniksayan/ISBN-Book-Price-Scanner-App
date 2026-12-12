/// Application-wide branding and timing constants.
abstract final class AppConstants {
  /// Display name of the application.
  static const String appName = 'Book Store';

  /// Short branding tagline shown on onboarding screens.
  static const String appTagline = 'Instant ISBN Price Check';

  /// Asset path for the application logo image.
  static const String appLogoAsset = 'assets/images/app_logo.png';

  /// Default duration the initial splash screen stays visible.
  static const Duration defaultSplashDuration = Duration(milliseconds: 1400);

  /// Default duration of the transition loading screen before opening the scanner.
  static const Duration defaultLoadingDuration = Duration(milliseconds: 900);
}
