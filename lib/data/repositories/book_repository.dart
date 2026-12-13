import 'dart:math' as math;

import '../../domain/models/book.dart';
import '../models/book_api_model.dart';
import '../services/book_inventory_service.dart';
import '../services/sales_service.dart';

/// Repository responsible for looking up, searching, validating, caching, and
/// dynamically managing [Book] entities.
class BookRepository {
  /// Creates a [BookRepository] backed by [inventoryService].
  BookRepository({required this._inventoryService});

  final BookInventoryService _inventoryService;
  final Map<String, Book> _cache = {};
  final Map<String, StockAdjustment> _appliedAdjustments = {};
  List<Book>? _allBooksCache;

  /// Whether the underlying inventory service persists catalog & stock
  /// mutations directly without needing external delta replay on startup.
  bool get persistsStockDirectly =>
      _inventoryService is MutableBookInventoryService;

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

  /// Converts a normalized `978` ISBN-13 into its corresponding ISBN-10, or `null`.
  static String? isbn13ToIsbn10(String rawIsbn13) {
    final norm = normalizeIsbn(rawIsbn13);
    if (!RegExp(r'^978\d{10}$').hasMatch(norm)) return null;
    final core = norm.substring(3, 12);
    var sum = 0;
    for (var i = 0; i < 9; i++) {
      sum += int.parse(core[i]) * (10 - i);
    }
    final rem = (11 - (sum % 11)) % 11;
    final check = rem == 10 ? 'X' : '$rem';
    return '$core$check';
  }

  /// Converts a normalized ISBN-10 into its corresponding `978` ISBN-13, or `null`.
  static String? isbn10ToIsbn13(String rawIsbn10) {
    final norm = normalizeIsbn(rawIsbn10);
    if (!RegExp(r'^\d{9}[\dX]$').hasMatch(norm)) return null;
    final prefix = '978${norm.substring(0, 9)}';
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      sum += int.parse(prefix[i]) * (i.isEven ? 1 : 3);
    }
    final check = (10 - (sum % 10)) % 10;
    return '$prefix$check';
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
    final adjustment = persistsStockDirectly
        ? const StockAdjustment()
        : (_appliedAdjustments[baseBook.catalogKey] ?? const StockAdjustment());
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
          final adjustment = persistsStockDirectly
              ? const StockAdjustment()
              : (_appliedAdjustments[base.catalogKey] ??
                    const StockAdjustment());
          return _applyAdjustment(base, adjustment);
        })
        .toList(growable: false);

    _rebuildCaches(mapped);
    return mapped;
  }

  /// Searches books by ISBN-13, ISBN-10, partial ISBN prefix, title, author, or category.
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
          if (book.category.toLowerCase().contains(lowerQuery)) return true;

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

  /// Creates or updates a [Book] dynamically and persists the catalog offline.
  Future<Book> saveBook(Book book, {String? replacingCatalogKey}) async {
    final catalog = List<Book>.from(await getAllBooks());

    var norm13 = normalizeIsbn(book.isbn);
    var norm10 = book.isbn10 != null ? normalizeIsbn(book.isbn10!) : null;
    if (norm10 != null && norm10.isEmpty) norm10 = null;

    if (norm13.isEmpty && norm10 != null) {
      norm13 = isbn10ToIsbn13(norm10) ?? norm10;
    } else if (norm10 == null && norm13.isNotEmpty) {
      norm10 = isbn13ToIsbn10(norm13);
    }

    final existingIdx = replacingCatalogKey != null
        ? catalog.indexWhere((b) => b.catalogKey == replacingCatalogKey)
        : catalog.indexWhere((b) => b.catalogKey == book.catalogKey);

    var serial = book.serialNumber;
    if (serial == null) {
      if (existingIdx != -1 && catalog[existingIdx].serialNumber != null) {
        serial = catalog[existingIdx].serialNumber;
      } else {
        var maxSerial = 0;
        for (final item in catalog) {
          if ((item.serialNumber ?? 0) > maxSerial) {
            maxSerial = item.serialNumber!;
          }
        }
        serial = maxSerial + 1;
      }
    }

    final saved = book.copyWith(
      serialNumber: serial,
      isbn: norm13,
      isbn10: norm10,
      title: book.title.trim(),
      author: book.author.trim(),
      category: book.category.trim(),
      publisher: book.publisher.trim(),
      shelfLocation: book.shelfLocation.trim(),
    );

    // Prevent accidental duplicate ISBN when adding a new book or changing ISBN.
    final conflict = catalog.indexWhere(
      (b) =>
          b.catalogKey != (replacingCatalogKey ?? '') &&
          ((saved.isbn.isNotEmpty && b.isbn == saved.isbn) ||
              (saved.isbn10 != null &&
                  saved.isbn10!.isNotEmpty &&
                  b.isbn10 == saved.isbn10)),
    );
    if (conflict != -1) {
      throw ArgumentError(
        'Another book ("${catalog[conflict].title}") already uses this ISBN.',
      );
    }

    if (existingIdx != -1) {
      catalog[existingIdx] = saved;
    } else {
      catalog.insert(0, saved);
    }

    await _persistCatalog(catalog);
    return saved;
  }

  /// Deletes a dynamically added/managed book matching [catalogKey].
  Future<bool> deleteBook(String catalogKey) async {
    final catalog = List<Book>.from(await getAllBooks());
    final initialLength = catalog.length;
    catalog.removeWhere((b) => b.catalogKey == catalogKey);
    if (catalog.length == initialLength) return false;

    _appliedAdjustments.remove(catalogKey);
    await _persistCatalog(catalog);
    return true;
  }

  /// Updates the category field across all catalog books matching [oldName].
  Future<int> renameCategoryInBooks({
    required String oldName,
    required String newName,
  }) async {
    final trimmedOld = oldName.trim().toLowerCase();
    final trimmedNew = newName.trim();
    if (trimmedOld.isEmpty) return 0;

    final catalog = List<Book>.from(await getAllBooks());
    var updatedCount = 0;

    for (var i = 0; i < catalog.length; i++) {
      if (catalog[i].category.trim().toLowerCase() == trimmedOld) {
        catalog[i] = catalog[i].copyWith(category: trimmedNew);
        updatedCount++;
      }
    }

    if (updatedCount > 0) {
      await _persistCatalog(catalog);
    }
    return updatedCount;
  }

  /// Applies saved stock adjustments once on startup when backing store is read-only.
  Future<void> syncStockAdjustments(
    Map<String, StockAdjustment> adjustments,
  ) async {
    if (adjustments.isEmpty || persistsStockDirectly) return;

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
        updatedList.add(updated);
        changed = true;
      } else {
        updatedList.add(book);
      }
    }

    if (changed) {
      _rebuildCaches(updatedList);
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
        if (!persistsStockDirectly) {
          final prev =
              _appliedAdjustments[book.catalogKey] ?? const StockAdjustment();
          _appliedAdjustments[book.catalogKey] = StockAdjustment(
            soldDelta: math.max(0, prev.soldDelta + soldDelta),
            restockedDelta: math.max(0, prev.restockedDelta + restockedDelta),
          );
        }
        final updated = _applyAdjustment(book, step);
        updatedBooks.add(updated);
        newCatalog.add(updated);
      } else {
        newCatalog.add(book);
      }
    }

    await _persistCatalog(newCatalog);
    return updatedBooks;
  }

  Future<void> _persistCatalog(List<Book> catalog) async {
    final service = _inventoryService;
    if (service is MutableBookInventoryService) {
      await service.saveAllBooks(catalog.map(_mapToDto).toList());
    }
    _rebuildCaches(catalog);
  }

  void _rebuildCaches(List<Book> catalog) {
    _cache.clear();
    for (final book in catalog) {
      _cacheBook(book);
    }
    _allBooksCache = List.unmodifiable(catalog);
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
      buyingPrice: model.buyingPrice,
      minSellingPrice: model.minSellingPrice,
      maxDiscountPercent: model.maxDiscountPercent,
      currencySymbol: model.currencySymbol,
      publisher: model.publisher,
      category: model.category,
      shelfLocation: model.shelfLocation,
    );
  }

  BookApiModel _mapToDto(Book book) {
    return BookApiModel(
      serialNumber: book.serialNumber,
      isbn: book.isbn,
      isbn10: book.isbn10,
      title: book.title,
      author: book.author,
      totalInitialQty: book.initialQuantity,
      remainingAvailableQty: book.availableQuantity,
      originalMrp: book.originalMrp,
      discountedPrice: book.discountedPrice,
      buyingPrice: book.buyingPrice,
      minSellingPrice: book.minSellingPrice,
      maxDiscountPercent: book.maxDiscountPercent,
      currencySymbol: book.currencySymbol,
      publisher: book.publisher,
      category: book.category,
      shelfLocation: book.shelfLocation,
    );
  }
}
