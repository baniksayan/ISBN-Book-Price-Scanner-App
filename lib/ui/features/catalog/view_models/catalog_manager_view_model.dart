import 'package:flutter/foundation.dart';

import '../../../../data/repositories/activity_log_repository.dart';
import '../../../../data/repositories/book_repository.dart';
import '../../../../data/repositories/category_repository.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/book_category.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// ViewModel managing the "Manage Books" catalog browser, category filtering,
/// cost/floor visibility, and book deletions.
class CatalogManagerViewModel extends ChangeNotifier {
  /// Creates a [CatalogManagerViewModel].
  CatalogManagerViewModel({
    required this._bookRepository,
    required this._categoryRepository,
    this.activityLogRepository,
  });

  final BookRepository _bookRepository;
  final CategoryRepository _categoryRepository;
  final ActivityLogRepository? activityLogRepository;

  List<Book> _allBooks = const [];
  List<Book> _visibleBooks = const [];
  List<BookCategory> _categories = const [];
  String _searchQuery = '';
  String? _selectedCategory;
  bool _isLoading = false;
  int _requestId = 0;

  List<Book> get allBooks => List.unmodifiable(_allBooks);
  List<Book> get visibleBooks => List.unmodifiable(_visibleBooks);
  List<BookCategory> get categories => List.unmodifiable(_categories);
  String get searchQuery => _searchQuery;
  String? get selectedCategory => _selectedCategory;
  bool get isLoading => _isLoading;

  int get totalTitlesCount => _allBooks.length;
  int get totalCopiesRemaining =>
      _allBooks.fold<int>(0, (sum, b) => sum + b.availableQuantity);

  double get totalCostInvestment => _allBooks.fold<double>(
    0,
    (sum, b) => sum + (b.buyingPrice ?? 0) * b.initialQuantity,
  );

  double get unsoldStockCost => _allBooks.fold<double>(
    0,
    (sum, b) => sum + (b.buyingPrice ?? 0) * b.availableQuantity,
  );

  String get formattedTotalTitles =>
      IndianNumberFormatter.formatInt(totalTitlesCount);

  String get formattedRemainingCopies =>
      IndianNumberFormatter.formatInt(totalCopiesRemaining);

  String get formattedTotalInvestment =>
      IndianNumberFormatter.formatCurrency(totalCostInvestment);

  String get formattedUnsoldStockCost =>
      IndianNumberFormatter.formatCurrency(unsoldStockCost);

  /// Loads catalog books and dynamic categories offline.
  Future<void> loadCatalog() async {
    _isLoading = _allBooks.isEmpty;
    if (_isLoading) notifyListeners();

    try {
      _categories = await _categoryRepository.getCategories(forceRefresh: true);
      _allBooks = await _bookRepository.getAllBooks();
      await _recomputeVisible();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    await _recomputeVisible();
    notifyListeners();
  }

  Future<void> setCategoryFilter(String? categoryName) async {
    _selectedCategory = categoryName;
    await _recomputeVisible();
    notifyListeners();
  }

  /// Deletes [book] permanently from the dynamic catalog.
  Future<bool> deleteBook(Book book) async {
    final deleted = await _bookRepository.deleteBook(book.catalogKey);
    if (!deleted) return false;

    _allBooks = await _bookRepository.getAllBooks();
    await _recomputeVisible();
    notifyListeners();

    await activityLogRepository?.record(
      category: ActivityCategory.catalog,
      action: 'Deleted book from catalog',
      details: book.title,
      reason: 'Removed book dynamically via Manage Books',
    );
    return true;
  }

  Future<void> _recomputeVisible() async {
    final reqId = ++_requestId;
    final trimmed = _searchQuery.trim();
    var matches = trimmed.isEmpty
        ? _allBooks
        : await _bookRepository.searchBooks(trimmed);
    if (reqId != _requestId) return;

    final categoryFilter = _selectedCategory;
    if (categoryFilter != null) {
      matches = matches
          .where(
            (b) => b.category.toLowerCase() == categoryFilter.toLowerCase(),
          )
          .toList(growable: false);
    }
    _visibleBooks = matches;
  }
}
