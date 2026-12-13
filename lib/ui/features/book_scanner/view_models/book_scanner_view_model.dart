import 'package:flutter/foundation.dart';

import '../../../../data/repositories/book_repository.dart';
import '../../../../domain/models/book.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// Represents the current lookup state on the main dashboard screen.
enum BookScannerStatus { idle, loading, found, notFound, error }

/// Distinguishes how the current results were triggered.
enum BookLookupSource { none, barcodeScan, manualSearch }

/// ViewModel managing live ISBN scanning, live manual book search,
/// and dashboard scan/search result selection.
class BookScannerViewModel extends ChangeNotifier {
  /// Creates a [BookScannerViewModel] using [bookRepository].
  BookScannerViewModel({required this._bookRepository});

  final BookRepository _bookRepository;

  BookScannerStatus _status = BookScannerStatus.idle;
  BookLookupSource _lookupSource = BookLookupSource.none;
  List<Book> _results = const [];
  List<Book> _stockBooks = const [];
  final Set<String> _selectedKeys = {};
  String? _lastScannedIsbn;
  String? _lastQuery;
  String? _errorMessage;
  bool _isTorchOn = false;
  bool _isScannerPaused = false;
  bool _isSearchActive = false;
  int _searchRequestCounter = 0;

  /// Current lookup status.
  BookScannerStatus get status => _status;

  /// Source of the active lookup result.
  BookLookupSource get lookupSource => _lookupSource;

  /// Immutable list of matched books from the latest scan or manual search.
  List<Book> get results => List.unmodifiable(_results);

  /// Full catalog list kept synced for repository-backed refreshes.
  List<Book> get stockBooks => List.unmodifiable(_stockBooks);

  /// Active book list currently displayed (search/scan results).
  List<Book> get displayedBooks =>
      _status == BookScannerStatus.found ? _results : const [];

  /// Primary matched [Book] when at least one match is found.
  Book? get scannedBook => _results.isNotEmpty ? _results.first : null;

  /// Normalized ISBN of the last barcode scan attempt.
  String? get lastScannedIsbn => _lastScannedIsbn;

  /// Most recent manual search query or scanned ISBN.
  String? get lastQuery => _lastQuery;

  /// Human-readable error or not-found message.
  String? get errorMessage => _errorMessage;

  /// Whether the camera flashlight/torch is active.
  bool get isTorchOn => _isTorchOn;

  /// Whether the live camera scanner is temporarily paused by the user.
  bool get isScannerPaused => _isScannerPaused;

  /// Whether the user is currently typing or focused in manual search.
  bool get isSearchActive => _isSearchActive;

  /// Number of books currently selected via checkboxes.
  int get selectedCount => _selectedKeys.length;

  /// Whether at least one book is currently selected.
  bool get hasSelection => _selectedKeys.isNotEmpty;

  /// Whether [book] is currently selected.
  bool isBookSelected(Book book) => _selectedKeys.contains(book.catalogKey);

  /// Selected [Book] instances resolved from the latest repository state.
  List<Book> get selectedBooks {
    if (_selectedKeys.isEmpty) return const [];
    final byKey = <String, Book>{
      for (final book in _stockBooks) book.catalogKey: book,
      for (final book in _results) book.catalogKey: book,
    };
    return _selectedKeys
        .map((key) => byKey[key])
        .whereType<Book>()
        .toList(growable: false);
  }

  /// Whether at least one selected book is currently in stock.
  bool get hasInStockSelection => selectedBooks.any((b) => b.isInStock);

  /// Formats a numeric price using Indian grouping (`₹1,23,456`).
  static String formatPrice(double amount, {String currencySymbol = '₹'}) {
    return IndianNumberFormatter.formatCurrency(amount, symbol: currencySymbol);
  }

  /// Formats the Original MRP label for any [book] using shared display rules.
  String formatOriginalMrpFor(Book book) {
    final mrp = book.originalMrp;
    if (mrp == null) return 'Not verified';
    return formatPrice(mrp, currencySymbol: book.currencySymbol);
  }

  /// Formats the Discounted Price label for any [book] using shared rules.
  String formatDiscountedPriceFor(Book book) {
    final discounted = book.discountedPrice;
    if (discounted == null) return 'Not set';
    return formatPrice(discounted, currencySymbol: book.currencySymbol);
  }

  /// Formats the current discount percentage label for any [book].
  String formatDiscountPercentFor(Book book) {
    if (book.originalMrp == null || book.originalMrp! <= 0) {
      return book.discountedPrice == null ? 'N/A' : '0%';
    }
    final pct = book.appliedDiscountPercent ?? 0;
    if (pct <= 0) return '0%';
    final formatted = pct == pct.roundToDouble()
        ? pct.toStringAsFixed(0)
        : pct.toStringAsFixed(1);
    return '$formatted% off';
  }

  /// Formatted Original MRP for [scannedBook].
  String get formattedOriginalMrp {
    final book = scannedBook;
    if (book == null) return '';
    return formatOriginalMrpFor(book);
  }

  /// Tracks whether the search bar is focused or holds user input so live
  /// camera scans do not interrupt manual search.
  void setSearchActive(bool active) {
    if (_isSearchActive == active) return;
    _isSearchActive = active;
    notifyListeners();
  }

  /// Synchronizes UI torch state with hardware camera controller state.
  void setTorchState(bool isOn) {
    if (_isTorchOn == isOn) return;
    _isTorchOn = isOn;
    notifyListeners();
  }

  /// Loads all catalog books into [stockBooks].
  Future<void> loadStock() async {
    _stockBooks = await _bookRepository.getAllBooks();
    notifyListeners();
  }

  /// Refreshes [stockBooks] and any active scan/search [results] after stock mutations.
  Future<void> refreshAfterStockChange() async {
    _stockBooks = await _bookRepository.getAllBooks();

    if (_status == BookScannerStatus.found) {
      if (_lookupSource == BookLookupSource.manualSearch &&
          _lastQuery != null) {
        _results = await _bookRepository.searchBooks(_lastQuery!);
      } else if (_lookupSource == BookLookupSource.barcodeScan &&
          _lastScannedIsbn != null) {
        final refreshed = await _bookRepository.getBookByIsbn(
          _lastScannedIsbn!,
        );
        _results = refreshed == null ? const [] : [refreshed];
      }
    }

    _selectedKeys.clear();
    notifyListeners();
  }

  /// Toggles checkbox selection for [book].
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

  /// Handles raw barcode values emitted by the live camera scanner.
  ///
  /// Ignores detections while paused, while manual search is active, or when
  /// the detected code is not a valid book ISBN (e.g. 12-digit UPC-A).
  Future<Book?> onBarcodeDetected(String rawCode) async {
    if (_isScannerPaused ||
        _isSearchActive ||
        _status == BookScannerStatus.loading) {
      return null;
    }
    final normalized = BookRepository.normalizeIsbn(rawCode);
    if (!BookRepository.isBookBarcode(normalized)) {
      return null;
    }

    if (normalized == _lastScannedIsbn &&
        (_status == BookScannerStatus.found ||
            _status == BookScannerStatus.notFound)) {
      return null;
    }

    return lookupIsbn(normalized);
  }

  /// Looks up a single book by ISBN barcode using [BookRepository.getBookByIsbn].
  Future<Book?> lookupIsbn(String rawIsbn) async {
    final normalized = BookRepository.normalizeIsbn(rawIsbn);
    if (normalized.isEmpty) {
      _setError(
        source: BookLookupSource.barcodeScan,
        message: 'Please scan a valid ISBN barcode.',
      );
      return null;
    }

    _beginLoading(
      source: BookLookupSource.barcodeScan,
      query: normalized,
      scannedIsbn: normalized,
    );

    try {
      final book = await _bookRepository.getBookByIsbn(normalized);
      if (book == null) {
        _setNotFound(
          source: BookLookupSource.barcodeScan,
          message: 'No book found for ISBN $normalized.',
        );
        return null;
      } else {
        _setResults([book], source: BookLookupSource.barcodeScan);
        return book;
      }
    } on FormatException {
      _setError(
        source: BookLookupSource.barcodeScan,
        message: 'Invalid ISBN format: $normalized',
      );
      return null;
    } catch (_) {
      _setError(
        source: BookLookupSource.barcodeScan,
        message: 'Unable to look up book right now. Please try again.',
      );
      return null;
    }
  }

  /// Searches for books manually by ISBN-13, ISBN-10, title, or author name.
  ///
  /// When [showLoading] is `false` (default for live typing), updates results
  /// smoothly without flashing a loading indicator.
  Future<void> searchBooks(String rawQuery, {bool showLoading = false}) async {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      _setError(
        source: BookLookupSource.manualSearch,
        message: 'Enter an ISBN, book title, or author name to search.',
      );
      return;
    }

    final requestId = ++_searchRequestCounter;
    _lastQuery = trimmed;
    _lastScannedIsbn = null;
    _lookupSource = BookLookupSource.manualSearch;

    if (showLoading) {
      _status = BookScannerStatus.loading;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final matches = await _bookRepository.searchBooks(trimmed);
      if (requestId != _searchRequestCounter) return;

      if (matches.isEmpty) {
        _setNotFound(
          source: BookLookupSource.manualSearch,
          message: 'No books found matching "$trimmed".',
        );
      } else {
        _setResults(matches, source: BookLookupSource.manualSearch);
      }
    } catch (_) {
      if (requestId != _searchRequestCounter) return;
      _setError(
        source: BookLookupSource.manualSearch,
        message: 'Unable to search books right now. Please try again.',
      );
    }
  }

  /// Clears active scan/search results and returns to the idle dashboard state.
  void clearScan() {
    _searchRequestCounter++;
    _status = BookScannerStatus.idle;
    _lookupSource = BookLookupSource.none;
    _results = const [];
    _lastScannedIsbn = null;
    _lastQuery = null;
    _errorMessage = null;
    _pruneHiddenSelections();
    notifyListeners();
  }

  /// Toggles torch state when camera is active.
  void toggleTorch() {
    if (_isScannerPaused) return;
    _isTorchOn = !_isTorchOn;
    notifyListeners();
  }

  /// Toggles whether the camera scanner actively processes barcode frames.
  void toggleScannerPaused() {
    _isScannerPaused = !_isScannerPaused;
    if (_isScannerPaused) {
      _isTorchOn = false;
    }
    notifyListeners();
  }

  void _pruneHiddenSelections() {
    if (_selectedKeys.isEmpty) return;
    if (_status != BookScannerStatus.found) {
      _selectedKeys.clear();
      return;
    }
    final visibleKeys = _results.map((b) => b.catalogKey).toSet();
    _selectedKeys.retainWhere(visibleKeys.contains);
  }

  void _beginLoading({
    required BookLookupSource source,
    required String query,
    required String? scannedIsbn,
  }) {
    _searchRequestCounter++;
    _status = BookScannerStatus.loading;
    _lookupSource = source;
    _lastQuery = query;
    _lastScannedIsbn = scannedIsbn;
    _errorMessage = null;
    notifyListeners();
  }

  void _setResults(List<Book> books, {required BookLookupSource source}) {
    _status = BookScannerStatus.found;
    _lookupSource = source;
    _results = List.unmodifiable(books);
    _errorMessage = null;
    _pruneHiddenSelections();
    notifyListeners();
  }

  void _setNotFound({
    required BookLookupSource source,
    required String message,
  }) {
    _status = BookScannerStatus.notFound;
    _lookupSource = source;
    _results = const [];
    _errorMessage = message;
    _pruneHiddenSelections();
    notifyListeners();
  }

  void _setError({required BookLookupSource source, required String message}) {
    _status = BookScannerStatus.error;
    _lookupSource = source;
    _results = const [];
    _errorMessage = message;
    _pruneHiddenSelections();
    notifyListeners();
  }
}
