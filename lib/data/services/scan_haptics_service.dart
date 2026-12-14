import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Contract for tactile haptic feedback triggered by ISBN barcode scan results.
abstract interface class ScanHapticsService {
  /// Triggers a crisp affirmative vibration when a scanned book is found.
  Future<void> playScanSuccess();

  /// Triggers a distinct decline/error vibration when no scanned book is found.
  Future<void> playScanFailure();
}

/// Platform implementation invoking distinct native waveforms on Android
/// (`Vibrator` single click vs. double decline pulse) and iOS notification
/// haptics (`successNotification` vs. `errorNotification`), with graceful fallback.
class PlatformScanHapticsService implements ScanHapticsService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.book_store/scan_haptics',
  );

  @override
  Future<void> playScanSuccess() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final handled = await _channel.invokeMethod<bool>('playSuccess');
        if (handled == true) return;
      } catch (_) {}
    }

    try {
      await HapticFeedback.successNotification();
    } catch (_) {}
  }

  @override
  Future<void> playScanFailure() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final handled = await _channel.invokeMethod<bool>('playFailure');
        if (handled == true) return;
      } catch (_) {}
    }

    try {
      await HapticFeedback.errorNotification();
    } catch (_) {}
  }
}

/// In-memory test double recording triggered scan haptic events without device hardware.
class FakeScanHapticsService implements ScanHapticsService {
  final List<String> events = [];

  int get successCount => events.where((e) => e == 'success').length;
  int get failureCount => events.where((e) => e == 'failure').length;

  @override
  Future<void> playScanSuccess() async {
    events.add('success');
  }

  @override
  Future<void> playScanFailure() async {
    events.add('failure');
  }
}
