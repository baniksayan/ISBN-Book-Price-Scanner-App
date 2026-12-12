import 'dart:math' as math;

import '../../domain/models/book.dart';
import '../models/book_api_model.dart';
import '../services/book_inventory_service.dart';

/// Repository responsible for looking up, searching, validating, caching, and
/// updating [Book] entities.
class BookRepository {
  /// Creates a [BookRepository] backed by [inventoryService].
  BookRepository({required this._inventoryService});

  final BookInventoryService _inventoryService;
  final Map<String, Book> _cache = {};
  final Map<String, int> _appliedDeltas = {};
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
    final delta = _appliedDeltas[baseBook.catalogKey] ?? 0;
    final adjusted = _applyDelta(baseBook, delta);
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
          final delta = _appliedDeltas[base.catalogKey] ?? 0;
          return _applyDelta(base, delta);
        })
        .toList(growable: false);

    for (final book in mapped) {
      _cacheBook(book);
    }
    _allBooksCache = mapped;
    return mapped;
  }

  /// Searches books by ISBN-13, ISBN-10, title, or author name.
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
          if (normalizedCandidate.length >= 4) {
            if (book.isbn.contains(normalizedCandidate)) return true;
            final isbn10 = book.isbn10;
            if (isbn10 != null && isbn10.contains(normalizedCandidate)) {
              return true;
            }
          }
          return false;
        })
        .toList(growable: false);
  }

  /// Applies saved stock deltas once on startup so stock quantities stay synced.
  Future<void> syncStockDeltas(Map<String, int> deltas) async {
    if (deltas.isEmpty) return;

    final catalog = await getAllBooks();
    final updatedList = <Book>[];
    var changed = false;

    for (final book in catalog) {
      final targetDelta = deltas[book.catalogKey] ?? 0;
      final alreadyApplied = _appliedDeltas[book.catalogKey] ?? 0;
      final diff = targetDelta - alreadyApplied;
      if (diff != 0) {
        _appliedDeltas[book.catalogKey] = targetDelta;
        final updated = _applyDelta(book, diff);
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

  /// Adjusts available stock for all [books] matching [catalogKeys] by [delta].
  Future<List<Book>> adjustStockByKeys(
    Iterable<String> catalogKeys, {
    required int delta,
  }) async {
    if (delta == 0) return const [];

    final keySet = catalogKeys.toSet();
    final catalog = await getAllBooks();
    final updatedBooks = <Book>[];
    final newCatalog = <Book>[];

    for (final book in catalog) {
      if (keySet.contains(book.catalogKey)) {
        final updated = _applyDelta(book, delta);
        _appliedDeltas[book.catalogKey] =
            (_appliedDeltas[book.catalogKey] ?? 0) + delta;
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

  Book _applyDelta(Book book, int delta) {
    if (delta == 0) return book;
    final nextAvailable = math.max(0, book.availableQuantity + delta);
    final nextInitial = math.max(book.initialQuantity, nextAvailable);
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
