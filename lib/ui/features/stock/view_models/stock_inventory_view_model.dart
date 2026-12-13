import 'package:flutter/foundation.dart';

import '../../../../data/repositories/book_repository.dart';
import '../../../../data/repositories/category_repository.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/book_category.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// Filter options for the dedicated Stock Management tab.
enum StockFilter { all, inStock, outOfStock }

/// ViewModel managing the dedicated Stock Inventory tab, search, filtering,
/// and multi-select sales actions.
class StockInventoryViewModel extends ChangeNotifier {
  /// Creates a [StockInventoryViewModel].
  StockInventoryViewModel({
    required this._bookRepository,
    this._categoryRepository,
  });

  final BookRepository _bookRepository;
  final CategoryRepository? _categoryRepository;

  List<Book> _allBooks = const [];
  List<Book> _visibleBooks = const [];
  List<BookCategory> _categories = const [];
  final Set<String> _selectedKeys = {};
  StockFilter _filter = StockFilter.all;
  String? _selectedCategory;
  String _searchQuery = '';
  bool _isLoading = false;
  int _searchRequestId = 0;

  /// Complete unfiltered stock catalog.
  List<Book> get allBooks => List.unmodifiable(_allBooks);

  /// Books matching the active search query, category, and stock availability filter.
  List<Book> get visibleBooks => List.unmodifiable(_visibleBooks);

  /// Dynamic categories available for filtering.
  List<BookCategory> get categories => List.unmodifiable(_categories);

  /// Active availability filter.
  StockFilter get filter => _filter;

  /// Active dynamic category filter (`null` = all categories).
  String? get selectedCategory => _selectedCategory;

  /// Active search text.
  String get searchQuery => _searchQuery;

  /// Whether initial stock is loading.
  bool get isLoading => _isLoading;

  int get totalTitlesCount => _allBooks.length;

  int get totalAvailableCopies =>
      _allBooks.fold<int>(0, (sum, b) => sum + b.availableQuantity);

  int get outOfStockCount => _allBooks.where((b) => !b.isInStock).length;

  String get formattedTotalTitles =>
      IndianNumberFormatter.formatInt(totalTitlesCount);

  String get formattedTotalCopies =>
      IndianNumberFormatter.formatInt(totalAvailableCopies);

  String get formattedOutOfStockCount =>
      IndianNumberFormatter.formatInt(outOfStockCount);

  /// Number of selected books in the Stock tab.
  int get selectedCount => _selectedKeys.length;

  /// Whether at least one book is selected.
  bool get hasSelection => _selectedKeys.isNotEmpty;

  /// Whether [book] is currently selected.
  bool isBookSelected(Book book) => _selectedKeys.contains(book.catalogKey);

  /// Selected [Book] instances resolved from [_allBooks].
  List<Book> get selectedBooks {
    if (_selectedKeys.isEmpty) return const [];
    final byKey = {for (final b in _allBooks) b.catalogKey: b};
    return _selectedKeys
        .map((k) => byKey[k])
        .whereType<Book>()
        .toList(growable: false);
  }

  /// Whether at least one selected book has stock available to sell.
  bool get hasInStockSelection => selectedBooks.any((b) => b.isInStock);

  /// Formats MRP using Indian numbering rules.
  String formatOriginalMrpFor(Book book) {
    final mrp = book.originalMrp;
    if (mrp == null) return 'Not verified';
    return IndianNumberFormatter.formatCurrency(
      mrp,
      symbol: book.currencySymbol,
    );
  }

  /// Formats discounted selling price using Indian numbering rules if available.
  String? formatDiscountedPriceFor(Book book) {
    final sell = book.discountedPrice;
    if (sell == null) return null;
    if (book.originalMrp != null && (sell - book.originalMrp!).abs() < 0.01) {
      return null;
    }
    return IndianNumberFormatter.formatCurrency(
      sell,
      symbol: book.currencySymbol,
    );
  }

  /// Formats remaining copies cleanly in Indian format.
  String formatStockLabel(Book book) {
    if (!book.isInStock) return 'Out of stock';
    return '${IndianNumberFormatter.formatInt(book.availableQuantity)} left';
  }

  /// Loads or reloads all books from [BookRepository] and dynamic categories.
  Future<void> loadStock() async {
    _isLoading = _allBooks.isEmpty;
    if (_isLoading) notifyListeners();

    try {
      await _refreshCategories();
      _allBooks = await _bookRepository.getAllBooks();
      await _recomputeVisibleBooks();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refreshes stock after sales, reversals, or catalog edits and clears selections.
  Future<void> refreshAfterStockChange() async {
    _selectedKeys.clear();
    await _refreshCategories();
    _allBooks = await _bookRepository.getAllBooks();
    await _recomputeVisibleBooks();
    notifyListeners();
  }

  Future<void> _refreshCategories() async {
    final catRepo = _categoryRepository;
    if (catRepo == null) return;
    _categories = await catRepo.getCategories(forceRefresh: true);
    if (_selectedCategory != null &&
        !_categories.any(
          (c) => c.name.toLowerCase() == _selectedCategory!.toLowerCase(),
        )) {
      _selectedCategory = null;
    }
  }

  /// Updates the search query and filters via shared [BookRepository.searchBooks].
  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    await _recomputeVisibleBooks();
    notifyListeners();
  }

  /// Updates the availability filter chip.
  Future<void> setFilter(StockFilter newFilter) async {
    if (_filter == newFilter) return;
    _filter = newFilter;
    await _recomputeVisibleBooks();
    notifyListeners();
  }

  /// Updates the dynamic category filter (`null` shows all categories).
  Future<void> setCategoryFilter(String? categoryName) async {
    if (_selectedCategory == categoryName) return;
    _selectedCategory = categoryName;
    await _recomputeVisibleBooks();
    notifyListeners();
  }

  /// Toggles selection for [book].
  void toggleBookSelection(Book book) {
    final key = book.catalogKey;
    if (!_selectedKeys.add(key)) {
      _selectedKeys.remove(key);
    }
    notifyListeners();
  }

  /// Clears all selected checkboxes.
  void clearSelection() {
    if (_selectedKeys.isEmpty) return;
    _selectedKeys.clear();
    notifyListeners();
  }

  Future<void> _recomputeVisibleBooks() async {
    final requestId = ++_searchRequestId;
    final trimmed = _searchQuery.trim();
    final List<Book> baseList = trimmed.isEmpty
        ? _allBooks
        : await _bookRepository.searchBooks(trimmed);

    if (requestId != _searchRequestId) return;

    _visibleBooks = baseList
        .where((book) {
          final matchesStock = switch (_filter) {
            StockFilter.all => true,
            StockFilter.inStock => book.isInStock,
            StockFilter.outOfStock => !book.isInStock,
          };
          if (!matchesStock) return false;
          final catFilter = _selectedCategory;
          if (catFilter != null) {
            return book.category.toLowerCase() == catFilter.toLowerCase();
          }
          return true;
        })
        .toList(growable: false);

    final visibleKeys = _visibleBooks.map((b) => b.catalogKey).toSet();
    _selectedKeys.retainWhere(visibleKeys.contains);
  }
}
