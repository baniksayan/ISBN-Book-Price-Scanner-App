import 'package:flutter/foundation.dart';

import '../../../../data/repositories/user_repository.dart';
import '../../../core/app_constants.dart';

/// Destination after the initial splash check completes.
enum SplashDestination { login, loading }

/// ViewModel deciding whether to route to name entry or directly to loading.
class SplashViewModel extends ChangeNotifier {
  /// Creates a [SplashViewModel].
  SplashViewModel({
    required this._userRepository,
    this._splashDuration = AppConstants.defaultSplashDuration,
  });

  final UserRepository _userRepository;
  final Duration _splashDuration;

  SplashDestination? _destination;
  String? _savedUserName;
  bool _hasStarted = false;

  /// Resolved destination once initialization completes, or `null` while active.
  SplashDestination? get destination => _destination;

  /// Saved user name if already onboarded, otherwise `null`.
  String? get savedUserName => _savedUserName;

  /// Runs the splash delay and checks local user state in parallel.
  Future<void> initialize() async {
    if (_hasStarted) return;
    _hasStarted = true;

    final results = await Future.wait<Object?>([
      Future<void>.delayed(_splashDuration),
      _userRepository.getSavedUserName(),
    ]);

    _savedUserName = results[1] as String?;
    _destination = _savedUserName != null
        ? SplashDestination.loading
        : SplashDestination.login;
    notifyListeners();
  }
}
