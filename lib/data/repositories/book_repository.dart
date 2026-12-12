import '../../domain/models/book.dart';
import '../models/book_api_model.dart';
import '../services/book_inventory_service.dart';

/// Repository responsible for looking up, validating, and caching [Book] entities.
class BookRepository {
  /// Creates a [BookRepository] backed by [_inventoryService].
  BookRepository({required this._inventoryService});

  final BookInventoryService _inventoryService;
  final Map<String, Book> _cache = {};

  /// Strips hyphens and whitespace from a scanned barcode string.
  static String normalizeIsbn(String rawBarcode) {
    return rawBarcode.replaceAll(RegExp(r'[\s-]+'), '').trim();
  }

  /// Validates that [normalizedIsbn] looks like an ISBN-10 or ISBN-13 barcode.
  static bool isValidIsbn(String normalizedIsbn) {
    if (normalizedIsbn.length == 13) {
      return RegExp(r'^\d{13}$').hasMatch(normalizedIsbn);
    }
    if (normalizedIsbn.length == 10) {
      return RegExp(r'^\d{9}[\dXx]$').hasMatch(normalizedIsbn);
    }
    return false;
  }

  /// Fetches a [Book] for [rawIsbn], returning `null` if no match exists.
  ///
  /// Throws a [FormatException] if [rawIsbn] is empty or not a valid ISBN format.
  Future<Book?> getBookByIsbn(String rawIsbn) async {
    final isbn = normalizeIsbn(rawIsbn);
    if (!isValidIsbn(isbn)) {
      throw FormatException('Invalid ISBN barcode: "$rawIsbn"');
    }

    final cached = _cache[isbn];
    if (cached != null) return cached;

    final apiModel = await _inventoryService.fetchBookByIsbn(isbn);
    if (apiModel == null) return null;

    final book = _mapToDomain(apiModel);
    _cache[isbn] = book;
    return book;
  }

  Book _mapToDomain(BookApiModel model) {
    return Book(
      isbn: model.isbn,
      title: model.title,
      author: model.author,
      initialQuantity: model.totalInitialQty,
      availableQuantity: model.remainingAvailableQty,
      originalMrp: model.originalMrp,
      discountedPrice: model.discountedPrice,
      maxDiscountPercent: model.maxDiscountPercent,
      currencySymbol: model.currencySymbol,
      publisher: model.publisher,
      category: model.category,
      shelfLocation: model.shelfLocation,
    );
  }
}
