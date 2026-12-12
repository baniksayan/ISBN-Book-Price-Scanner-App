import 'package:shared_preferences/shared_preferences.dart';

/// Contract for persisting lightweight user preferences locally.
abstract interface class UserPreferencesService {
  /// Returns the locally stored user name, or `null` if not set.
  Future<String?> getUserName();

  /// Persists [name] locally on the device.
  Future<void> saveUserName(String name);
}

/// [UserPreferencesService] backed by `SharedPreferences`.
class SharedPreferencesUserService implements UserPreferencesService {
  /// Creates a [SharedPreferencesUserService].
  SharedPreferencesUserService({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance;

  static const String _userNameKey = 'book_store_user_name';

  final Future<SharedPreferences> Function() _preferencesProvider;

  @override
  Future<String?> getUserName() async {
    final prefs = await _preferencesProvider();
    return prefs.getString(_userNameKey);
  }

  @override
  Future<void> saveUserName(String name) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_userNameKey, name);
  }
}

/// In-memory [UserPreferencesService] for unit and widget tests.
class InMemoryUserPreferencesService implements UserPreferencesService {
  /// Creates an [InMemoryUserPreferencesService] optionally seeded with [initialUserName].
  InMemoryUserPreferencesService({String? initialUserName})
    : _userName = initialUserName;

  String? _userName;

  @override
  Future<String?> getUserName() async => _userName;

  @override
  Future<void> saveUserName(String name) async {
    _userName = name;
  }
}
