import 'package:flutter/foundation.dart';

import '../../../core/app_constants.dart';

/// ViewModel managing the short loading transition before the scanner opens.
class LoadingSplashViewModel extends ChangeNotifier {
  /// Creates a [LoadingSplashViewModel] for [userName].
  LoadingSplashViewModel({
    required this.userName,
    this.isReturningUser = false,
    this._loadingDuration = AppConstants.defaultLoadingDuration,
  });

  /// Display name of the active user.
  final String userName;

  /// Whether the user skipped login because their name was already saved.
  final bool isReturningUser;

  final Duration _loadingDuration;

  bool _isReady = false;
  bool _hasStarted = false;

  /// Whether the loading delay has completed and the scanner should open.
  bool get isReady => _isReady;

  /// Personalized greeting shown on the loading screen.
  String get greetingText =>
      isReturningUser ? 'Welcome back, $userName' : 'Welcome, $userName';

  /// Starts the brief loading sequence.
  Future<void> startLoading() async {
    if (_hasStarted) return;
    _hasStarted = true;

    await Future<void>.delayed(_loadingDuration);
    _isReady = true;
    notifyListeners();
  }
}
