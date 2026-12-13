import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/book_category.dart';

/// Contract for offline persistence of dynamic book categories.
abstract interface class BookCategoryService {
  /// Returns all stored dynamic categories.
  Future<List<BookCategory>> fetchCategories();

  /// Persists the complete [categories] list offline.
  Future<void> saveCategories(List<BookCategory> categories);
}

/// Offline [BookCategoryService] backed by `SharedPreferences`.
///
/// Seeds starter dynamic categories only once on initial run (when key has never
/// been created) so custom additions, edits, and deletions persist permanently.
class SharedPreferencesCategoryService implements BookCategoryService {
  /// Creates a [SharedPreferencesCategoryService].
  SharedPreferencesCategoryService({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance;

  static const String _categoriesKey = 'book_store_dynamic_categories_v1';

  final Future<SharedPreferences> Function() _preferencesProvider;

  @override
  Future<List<BookCategory>> fetchCategories() async {
    final prefs = await _preferencesProvider();
    if (!prefs.containsKey(_categoriesKey)) {
      final starters = buildStarterBookCategories();
      await saveCategories(starters);
      return starters;
    }

    final raw = prefs.getString(_categoriesKey);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(BookCategory.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveCategories(List<BookCategory> categories) async {
    final prefs = await _preferencesProvider();
    final encoded = jsonEncode(categories.map((c) => c.toJson()).toList());
    await prefs.setString(_categoriesKey, encoded);
  }
}

/// In-memory [BookCategoryService] for unit and widget tests.
class InMemoryCategoryService implements BookCategoryService {
  /// Creates an [InMemoryCategoryService].
  InMemoryCategoryService({List<BookCategory>? initialCategories})
    : _categories = List<BookCategory>.from(
        initialCategories ?? buildStarterBookCategories(),
      );

  List<BookCategory> _categories;

  @override
  Future<List<BookCategory>> fetchCategories() async =>
      List.unmodifiable(_categories);

  @override
  Future<void> saveCategories(List<BookCategory> categories) async {
    _categories = List<BookCategory>.from(categories);
  }
}
