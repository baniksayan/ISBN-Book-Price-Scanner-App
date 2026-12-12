import 'package:flutter/services.dart';

/// Contract for opening the platform App Settings screen (e.g. camera permissions).
abstract interface class AppSettingsService {
  /// Opens the app's system settings page; returns `true` if launched.
  Future<bool> openAppSettings();
}

/// Default implementation invoking the native Android App Settings channel.
class PlatformAppSettingsService implements AppSettingsService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.book_store/app_settings',
  );

  @override
  Future<bool> openAppSettings() async {
    try {
      final result = await _channel.invokeMethod<bool>('openAppSettings');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}
