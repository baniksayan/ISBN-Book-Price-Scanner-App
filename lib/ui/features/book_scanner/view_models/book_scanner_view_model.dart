import 'package:flutter/foundation.dart';

import '../../../../data/repositories/book_repository.dart';
import '../../../../domain/models/book.dart';

/// Represents the current state of the ISBN barcode scanner screen.
enum BookScannerStatus { idle, loading, found, notFound, error }

/// ViewModel managing barcode scan events, ISBN lookups, and scanner controls.
class BookScannerViewModel extends ChangeNotifier {
  /// Creates a [BookScannerViewModel] using [_bookRepository].
  BookScannerViewModel({required this._bookRepository});

  final BookRepository _bookRepository;

  BookScannerStatus _status = BookScannerStatus.idle;
  Book? _scannedBook;
  String? _lastScannedIsbn;
  String? _errorMessage;
  bool _isTorchOn = false;
  bool _isManualEntryVisible = false;

  /// Current lookup status.
  BookScannerStatus get status => _status;

  /// Most recently matched [Book], if [status] is [BookScannerStatus.found].
  Book? get scannedBook => _scannedBook;

  /// Normalized ISBN of the last scan or lookup attempt.
  String? get lastScannedIsbn => _lastScannedIsbn;

  /// Human-readable error or not-found message.
  String? get errorMessage => _errorMessage;

  /// Whether the camera flashlight/torch is active.
  bool get isTorchOn => _isTorchOn;

  /// Whether the manual ISBN entry bar is expanded.
  bool get isManualEntryVisible => _isManualEntryVisible;

  /// Formats a numeric price using [currencySymbol], omitting `.00` for whole numbers.
  static String formatPrice(double amount, {String currencySymbol = '₹'}) {
    final isWhole = amount == amount.roundToDouble();
    final formatted = isWhole
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return '$currencySymbol$formatted';
  }

  /// Formatted Original MRP for the currently scanned book.
  String get formattedOriginalMrp {
    final book = _scannedBook;
    if (book == null) return '';
    return formatPrice(book.originalMrp, currencySymbol: book.currencySymbol);
  }

  /// Handles raw barcode values emitted by the live camera scanner.
  ///
  /// Debounces duplicate consecutive frames for the same ISBN.
  Future<void> onBarcodeDetected(String rawCode) async {
    final normalized = BookRepository.normalizeIsbn(rawCode);
    if (normalized.isEmpty || _status == BookScannerStatus.loading) {
      return;
    }
    if (normalized == _lastScannedIsbn &&
        (_status == BookScannerStatus.found ||
            _status == BookScannerStatus.notFound)) {
      return;
    }

    await lookupIsbn(normalized);
  }

  /// Looks up a book by [rawIsbn] via the repository.
  Future<void> lookupIsbn(String rawIsbn) async {
    final normalized = BookRepository.normalizeIsbn(rawIsbn);
    if (normalized.isEmpty) {
      _status = BookScannerStatus.error;
      _scannedBook = null;
      _errorMessage = 'Please enter or scan a valid ISBN barcode.';
      notifyListeners();
      return;
    }

    _status = BookScannerStatus.loading;
    _lastScannedIsbn = normalized;
    _errorMessage = null;
    notifyListeners();

    try {
      final book = await _bookRepository.getBookByIsbn(normalized);
      if (book == null) {
        _status = BookScannerStatus.notFound;
        _scannedBook = null;
        _errorMessage = 'No book found for ISBN $normalized.';
      } else {
        _status = BookScannerStatus.found;
        _scannedBook = book;
        _errorMessage = null;
        _isManualEntryVisible = false;
      }
    } on FormatException {
      _status = BookScannerStatus.error;
      _scannedBook = null;
      _errorMessage = 'Invalid ISBN format: $normalized';
    } catch (_) {
      _status = BookScannerStatus.error;
      _scannedBook = null;
      _errorMessage = 'Unable to look up book right now. Please try again.';
    }

    notifyListeners();
  }

  /// Clears the current scan result so the user can scan another book.
  void clearScan() {
    _status = BookScannerStatus.idle;
    _scannedBook = null;
    _lastScannedIsbn = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Toggles torch state.
  void toggleTorch() {
    _isTorchOn = !_isTorchOn;
    notifyListeners();
  }

  /// Toggles visibility of the manual ISBN input field.
  void toggleManualEntry() {
    _isManualEntryVisible = !_isManualEntryVisible;
    notifyListeners();
  }
}
