import 'package:flutter/foundation.dart';

import '../../../../data/repositories/user_repository.dart';

/// ViewModel managing the one-time local user name input screen.
class NameLoginViewModel extends ChangeNotifier {
  /// Creates a [NameLoginViewModel].
  NameLoginViewModel({required this._userRepository});

  final UserRepository _userRepository;

  String? _validationError;
  bool _isSaving = false;

  /// Validation error message for the name field, if any.
  String? get validationError => _validationError;

  /// Whether saving the name is currently in progress.
  bool get isSaving => _isSaving;

  /// Clears any displayed validation error when the user edits the field.
  void clearValidationError() {
    if (_validationError != null) {
      _validationError = null;
      notifyListeners();
    }
  }

  /// Validates and saves [rawName] locally.
  ///
  /// Returns the normalized saved name on success, or `null` if invalid.
  Future<String?> submitName(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      _validationError = 'Please enter your name to continue.';
      notifyListeners();
      return null;
    }

    _isSaving = true;
    _validationError = null;
    notifyListeners();

    try {
      final saved = await _userRepository.saveUserName(trimmed);
      return saved;
    } catch (_) {
      _validationError = 'Could not save your name locally. Please try again.';
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
