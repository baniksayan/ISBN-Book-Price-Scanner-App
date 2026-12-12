import 'dart:math' as math;

import '../../domain/models/book.dart';
import '../models/book_api_model.dart';
import '../services/book_inventory_service.dart';
import '../services/sales_service.dart';

/// Repository responsible for looking up, searching, validating, caching, and
/// updating [Book] entities.
class BookRepository {
  /// Creates a [BookRepository] backed by [inventoryService].
  BookRepository({required this._inventoryService});

  final BookInventoryService _inventoryService;
  final Map<String, Book> _cache = {};
  final Map<String, StockAdjustment> _appliedAdjustments = {};
  List<Book>? _allBooksCache;

  /// Strips hyphens and whitespace and uppercases check digits (`x` -> `X`).
  static String normalizeIsbn(String rawBarcode) {
    return rawBarcode.replaceAll(RegExp(r'[\s-]+'), '').trim().toUpperCase();
  }

  /// Validates that [normalizedIsbn] looks like an ISBN-10 or ISBN-13 barcode.
  static bool isValidIsbn(String normalizedIsbn) {
    if (normalizedIsbn.length == 13) {
      return RegExp(r'^\d{13}$').hasMatch(normalizedIsbn);
    }
    if (normalizedIsbn.length == 10) {
      return RegExp(r'^\d{9}[\dX]$').hasMatch(normalizedIsbn);
    }
    return false;
  }

  /// Returns `true` if a live-scanned [normalizedCode] represents a book ISBN
  /// (ISBN-10 or Bookland 978/979 ISBN-13), ignoring UPC-A/EAN-8/retail codes.
  static bool isBookBarcode(String normalizedCode) {
    if (!isValidIsbn(normalizedCode)) return false;
    if (normalizedCode.length == 13) {
      return normalizedCode.startsWith('978') ||
          normalizedCode.startsWith('979');
    }
    return true;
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

    final baseBook = _mapToDomain(apiModel);
    final adjustment =
        _appliedAdjustments[baseBook.catalogKey] ?? const StockAdjustment();
    final adjusted = _applyAdjustment(baseBook, adjustment);
    _cacheBook(adjusted);
    return adjusted;
  }

  /// Returns all books in the catalog, applying any persisted stock adjustments.
  Future<List<Book>> getAllBooks() async {
    final cachedAll = _allBooksCache;
    if (cachedAll != null) return cachedAll;

    final apiModels = await _inventoryService.fetchAllBooks();
    final mapped = apiModels
        .map((model) {
          final base = _mapToDomain(model);
          final adjustment =
              _appliedAdjustments[base.catalogKey] ?? const StockAdjustment();
          return _applyAdjustment(base, adjustment);
        })
        .toList(growable: false);

    for (final book in mapped) {
      _cacheBook(book);
    }
    _allBooksCache = mapped;
    return mapped;
  }

  /// Searches books by ISBN-13, ISBN-10, partial ISBN prefix, title, or author.
  ///
  /// Reuses [normalizeIsbn], [isValidIsbn], and [getBookByIsbn] when [rawQuery]
  /// is a valid ISBN-10 or ISBN-13.
  Future<List<Book>> searchBooks(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return const [];

    final normalizedCandidate = normalizeIsbn(trimmed);
    if (isValidIsbn(normalizedCandidate)) {
      final exactBook = await getBookByIsbn(normalizedCandidate);
      return exactBook == null ? const [] : [exactBook];
    }

    final catalog = await getAllBooks();
    final lowerQuery = trimmed.toLowerCase();

    return catalog
        .where((book) {
          if (book.title.toLowerCase().contains(lowerQuery)) return true;
          if (book.author.toLowerCase().contains(lowerQuery)) return true;

          if (normalizedCandidate.isNotEmpty) {
            final isbn10 = book.isbn10;
            if (normalizedCandidate.length >= 3) {
              if (book.isbn.contains(normalizedCandidate)) return true;
              if (isbn10 != null && isbn10.contains(normalizedCandidate)) {
                return true;
              }
            } else {
              if (book.isbn.startsWith(normalizedCandidate)) return true;
              if (isbn10 != null && isbn10.startsWith(normalizedCandidate)) {
                return true;
              }
            }
          }
          return false;
        })
        .toList(growable: false);
  }

  /// Applies saved stock adjustments once on startup so stock and sold counts
  /// match persisted records.
  Future<void> syncStockAdjustments(
    Map<String, StockAdjustment> adjustments,
  ) async {
    if (adjustments.isEmpty) return;

    final catalog = await getAllBooks();
    final updatedList = <Book>[];
    var changed = false;

    for (final book in catalog) {
      final target = adjustments[book.catalogKey] ?? const StockAdjustment();
      final current =
          _appliedAdjustments[book.catalogKey] ?? const StockAdjustment();
      final diffSold = target.soldDelta - current.soldDelta;
      final diffRestocked = target.restockedDelta - current.restockedDelta;

      if (diffSold != 0 || diffRestocked != 0) {
        _appliedAdjustments[book.catalogKey] = target;
        final updated = _applyAdjustment(
          book,
          StockAdjustment(soldDelta: diffSold, restockedDelta: diffRestocked),
        );
        _cacheBook(updated);
        updatedList.add(updated);
        changed = true;
      } else {
        updatedList.add(book);
      }
    }

    if (changed) {
      _allBooksCache = List.unmodifiable(updatedList);
    }
  }

  /// Applies incremental [soldDelta] and [restockedDelta] to matching books.
  Future<List<Book>> adjustStockByKeys(
    Iterable<String> catalogKeys, {
    int soldDelta = 0,
    int restockedDelta = 0,
  }) async {
    if (soldDelta == 0 && restockedDelta == 0) return const [];

    final keySet = catalogKeys.toSet();
    final catalog = await getAllBooks();
    final updatedBooks = <Book>[];
    final newCatalog = <Book>[];
    final step = StockAdjustment(
      soldDelta: soldDelta,
      restockedDelta: restockedDelta,
    );

    for (final book in catalog) {
      if (keySet.contains(book.catalogKey)) {
        final prev =
            _appliedAdjustments[book.catalogKey] ?? const StockAdjustment();
        _appliedAdjustments[book.catalogKey] = StockAdjustment(
          soldDelta: math.max(0, prev.soldDelta + soldDelta),
          restockedDelta: math.max(0, prev.restockedDelta + restockedDelta),
        );
        final updated = _applyAdjustment(book, step);
        _cacheBook(updated);
        updatedBooks.add(updated);
        newCatalog.add(updated);
      } else {
        newCatalog.add(book);
      }
    }

    _allBooksCache = List.unmodifiable(newCatalog);
    return updatedBooks;
  }

  Book _applyAdjustment(Book book, StockAdjustment adjustment) {
    if (adjustment.isZero) return book;
    final nextInitial = math.max(
      0,
      book.initialQuantity + adjustment.restockedDelta,
    );
    final nextAvailable =
        (book.availableQuantity +
                adjustment.restockedDelta -
                adjustment.soldDelta)
            .clamp(0, nextInitial);
    return book.copyWith(
      initialQuantity: nextInitial,
      availableQuantity: nextAvailable,
    );
  }

  void _cacheBook(Book book) {
    _cache[book.catalogKey] = book;
    if (book.isbn.isNotEmpty) {
      _cache[book.isbn] = book;
    }
    final isbn10 = book.isbn10;
    if (isbn10 != null && isbn10.isNotEmpty) {
      _cache[isbn10] = book;
    }
  }

  Book _mapToDomain(BookApiModel model) {
    return Book(
      serialNumber: model.serialNumber,
      isbn: model.isbn,
      isbn10: model.isbn10,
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
