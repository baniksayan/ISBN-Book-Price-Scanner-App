import '../../domain/models/book_category.dart';
import '../services/book_category_service.dart';

/// Repository managing dynamic inventory/investment categories.
class CategoryRepository {
  /// Creates a [CategoryRepository] backed by [categoryService].
  CategoryRepository({required this._categoryService});

  final BookCategoryService _categoryService;
  List<BookCategory>? _cache;

  /// Palette of distinct accessible colors cycled for newly created categories.
  static const List<int> colorPalette = [
    0xFF1F4E5F,
    0xFF7C3AED,
    0xFF0D9488,
    0xFFB45309,
    0xFF2563EB,
    0xFFBE185D,
    0xFF15803D,
  ];

  /// Loads all persisted dynamic categories.
  Future<List<BookCategory>> getCategories({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) return _cache!;
    final loaded = await _categoryService.fetchCategories();
    _cache = List.unmodifiable(loaded);
    return _cache!;
  }

  /// Creates and persists a new dynamic category named [rawName].
  ///
  /// Throws an [ArgumentError] if blank or a duplicate name already exists.
  Future<BookCategory> addCategory({
    required String rawName,
    String description = '',
    int? colorValue,
  }) async {
    final name = rawName.trim();
    if (name.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    final current = List<BookCategory>.from(await getCategories());
    final duplicate = current.any(
      (c) => c.name.toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError('Category "$name" already exists.');
    }

    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id =
        '${slug.isEmpty ? 'cat' : slug}_${DateTime.now().microsecondsSinceEpoch}';
    final pickedColor =
        colorValue ?? colorPalette[current.length % colorPalette.length];

    final category = BookCategory(
      id: id,
      name: name,
      description: description.trim(),
      colorValue: pickedColor,
      createdAt: DateTime.now(),
    );

    current.add(category);
    await _categoryService.saveCategories(current);
    _cache = List.unmodifiable(current);
    return category;
  }

  /// Updates an existing dynamic category's name/description/color and returns the old + new names.
  Future<({BookCategory updated, String previousName})> updateCategory(
    BookCategory category, {
    required String newName,
    String? newDescription,
    int? newColorValue,
  }) async {
    final trimmedName = newName.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    final current = List<BookCategory>.from(await getCategories());
    final duplicate = current.any(
      (c) =>
          c.id != category.id &&
          c.name.toLowerCase() == trimmedName.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError('Category "$trimmedName" already exists.');
    }

    final idx = current.indexWhere((c) => c.id == category.id);
    if (idx == -1) {
      throw StateError('Category no longer exists.');
    }

    final prevName = current[idx].name;
    final updated = current[idx].copyWith(
      name: trimmedName,
      description: newDescription?.trim() ?? current[idx].description,
      colorValue: newColorValue ?? current[idx].colorValue,
    );
    current[idx] = updated;
    await _categoryService.saveCategories(current);
    _cache = List.unmodifiable(current);
    return (updated: updated, previousName: prevName);
  }

  /// Deletes a dynamic category by [categoryId] and returns the deleted category name.
  Future<String?> deleteCategory(String categoryId) async {
    final current = List<BookCategory>.from(await getCategories());
    final idx = current.indexWhere((c) => c.id == categoryId);
    if (idx == -1) return null;

    final removed = current.removeAt(idx);
    await _categoryService.saveCategories(current);
    _cache = List.unmodifiable(current);
    return removed.name;
  }
}
