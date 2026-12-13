import 'package:flutter/foundation.dart';

import '../../../../data/repositories/activity_log_repository.dart';
import '../../../../data/repositories/book_repository.dart';
import '../../../../data/repositories/category_repository.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/book_category.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// Aggregated inventory metrics for one dynamic category.
class CategorySummary {
  /// Creates a [CategorySummary].
  const CategorySummary({
    required this.category,
    required this.titleCount,
    required this.remainingCopies,
    required this.soldCopies,
    required this.totalInvestment,
  });

  final BookCategory category;
  final int titleCount;
  final int remainingCopies;
  final int soldCopies;
  final double totalInvestment;

  String get formattedTitleCount => IndianNumberFormatter.formatInt(titleCount);

  String get formattedRemainingCopies =>
      IndianNumberFormatter.formatInt(remainingCopies);

  String get formattedInvestment =>
      IndianNumberFormatter.formatCurrency(totalInvestment);
}

/// ViewModel managing dynamic book/investment categories (create, rename, delete).
class CategoryManagerViewModel extends ChangeNotifier {
  /// Creates a [CategoryManagerViewModel].
  CategoryManagerViewModel({
    required this._categoryRepository,
    required this._bookRepository,
    this.activityLogRepository,
  });

  final CategoryRepository _categoryRepository;
  final BookRepository _bookRepository;
  final ActivityLogRepository? activityLogRepository;

  List<CategorySummary> _summaries = const [];
  bool _isLoading = false;
  String? _errorMessage;

  List<CategorySummary> get summaries => List.unmodifiable(_summaries);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Loads categories and aggregates per-category book/stock/investment metrics.
  Future<void> loadCategories() async {
    _isLoading = _summaries.isEmpty;
    if (_isLoading) notifyListeners();

    try {
      final categories = await _categoryRepository.getCategories(
        forceRefresh: true,
      );
      final books = await _bookRepository.getAllBooks();
      _summaries = _buildSummaries(categories, books);
      _errorMessage = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Creates a new dynamic category.
  Future<BookCategory?> createCategory({
    required String name,
    String description = '',
    int? colorValue,
  }) async {
    try {
      final created = await _categoryRepository.addCategory(
        rawName: name,
        description: description,
        colorValue: colorValue,
      );
      await loadCategories();
      await activityLogRepository?.record(
        category: ActivityCategory.category,
        action: 'Added category',
        details: created.name,
        reason: 'Created dynamic investment/book category',
      );
      return created;
    } on ArgumentError catch (e) {
      _errorMessage = e.message?.toString() ?? 'Invalid category name.';
      notifyListeners();
      return null;
    }
  }

  /// Renames [category] and propagates the new name to all assigned catalog books.
  Future<bool> renameCategory(
    BookCategory category, {
    required String newName,
    String? newDescription,
  }) async {
    try {
      final result = await _categoryRepository.updateCategory(
        category,
        newName: newName,
        newDescription: newDescription,
      );
      if (result.previousName.toLowerCase() !=
          result.updated.name.toLowerCase()) {
        await _bookRepository.renameCategoryInBooks(
          oldName: result.previousName,
          newName: result.updated.name,
        );
      }
      await loadCategories();
      await activityLogRepository?.record(
        category: ActivityCategory.category,
        action: 'Updated category',
        details: '${result.previousName} -> ${result.updated.name}',
        reason: 'Modified dynamic category configuration',
      );
      return true;
    } on ArgumentError catch (e) {
      _errorMessage = e.message?.toString() ?? 'Invalid category name.';
      notifyListeners();
      return false;
    }
  }

  /// Deletes [category] and clears that category tag from existing books cleanly.
  Future<void> deleteCategory(BookCategory category) async {
    final removedName = await _categoryRepository.deleteCategory(category.id);
    if (removedName == null) return;

    await _bookRepository.renameCategoryInBooks(
      oldName: removedName,
      newName: '',
    );
    await loadCategories();
    await activityLogRepository?.record(
      category: ActivityCategory.category,
      action: 'Deleted category',
      details: removedName,
      reason: 'Removed dynamic category via Manage Categories',
    );
  }

  List<CategorySummary> _buildSummaries(
    List<BookCategory> categories,
    List<Book> books,
  ) {
    return categories
        .map((category) {
          final matching = books.where(
            (b) => b.category.toLowerCase() == category.name.toLowerCase(),
          );
          var titles = 0;
          var remaining = 0;
          var sold = 0;
          var invested = 0.0;
          for (final b in matching) {
            titles++;
            remaining += b.availableQuantity;
            sold += b.soldQuantity;
            invested += (b.buyingPrice ?? 0) * b.initialQuantity;
          }
          return CategorySummary(
            category: category,
            titleCount: titles,
            remainingCopies: remaining,
            soldCopies: sold,
            totalInvestment: invested,
          );
        })
        .toList(growable: false);
  }
}
