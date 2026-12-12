import '../services/user_preferences_service.dart';

/// Repository managing the locally persisted user profile/name.
class UserRepository {
  /// Creates a [UserRepository] backed by [_preferencesService].
  UserRepository({required this._preferencesService});

  final UserPreferencesService _preferencesService;

  /// Returns the saved non-empty user name, or `null` if none exists.
  Future<String?> getSavedUserName() async {
    final stored = await _preferencesService.getUserName();
    final trimmed = stored?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  /// Validates and saves [rawName] locally, returning the normalized name.
  ///
  /// Throws an [ArgumentError] if [rawName] is blank after trimming.
  Future<String> saveUserName(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(rawName, 'rawName', 'Name cannot be empty');
    }
    await _preferencesService.saveUserName(trimmed);
    return trimmed;
  }
}
