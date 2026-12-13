import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/book_api_model.dart';

/// Contract for fetching raw book inventory data by ISBN or listing catalog books.
abstract interface class BookInventoryService {
  /// Fetches a [BookApiModel] matching [isbn] (ISBN-13 or ISBN-10), or `null`.
  Future<BookApiModel?> fetchBookByIsbn(String isbn);

  /// Returns all book records available in the inventory catalog.
  Future<List<BookApiModel>> fetchAllBooks();
}

/// Extended inventory contract supporting offline dynamic catalog mutations.
abstract interface class MutableBookInventoryService
    implements BookInventoryService {
  /// Persists the complete dynamic [books] catalog offline.
  Future<void> saveAllBooks(List<BookApiModel> books);
}

/// Offline persistent catalog service backed by a local JSON file (`book_catalog.json`).
///
/// Starts completely empty until books are added dynamically by the user.
class FileBookInventoryService implements MutableBookInventoryService {
  /// Creates a [FileBookInventoryService].
  FileBookInventoryService({
    Future<Directory> Function()? directoryProvider,
    this.fileName = 'book_catalog_v1.json',
  }) : _directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directoryProvider;
  final String fileName;

  List<BookApiModel>? _cachedBooks;

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  Future<List<BookApiModel>> _load() async {
    if (_cachedBooks != null) return _cachedBooks!;
    final file = await _resolveFile();
    if (!await file.exists()) {
      _cachedBooks = const [];
      return _cachedBooks!;
    }

    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        _cachedBooks = const [];
        return _cachedBooks!;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      _cachedBooks = decoded
          .whereType<Map<String, dynamic>>()
          .map(BookApiModel.fromJson)
          .toList(growable: false);
      return _cachedBooks!;
    } catch (_) {
      _cachedBooks = const [];
      return _cachedBooks!;
    }
  }

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) async {
    final normalized = isbn.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    final books = await _load();
    for (final book in books) {
      if (book.isbn.trim().toUpperCase() == normalized) return book;
      final isbn10 = book.isbn10?.trim().toUpperCase();
      if (isbn10 != null && isbn10 == normalized) return book;
    }
    return null;
  }

  @override
  Future<List<BookApiModel>> fetchAllBooks() async =>
      List.unmodifiable(await _load());

  @override
  Future<void> saveAllBooks(List<BookApiModel> books) async {
    final snapshot = List<BookApiModel>.unmodifiable(books);
    final file = await _resolveFile();
    final encoded = jsonEncode(snapshot.map((b) => b.toJson()).toList());
    await file.writeAsString(encoded, flush: true);
    _cachedBooks = snapshot;
  }
}

/// In-memory mutable bookstore catalog service (defaults empty when no fixtures are supplied).
class LocalBookInventoryService implements MutableBookInventoryService {
  /// Creates a [LocalBookInventoryService].
  LocalBookInventoryService({List<BookApiModel>? seedBooks})
    : _allBooks = List<BookApiModel>.from(seedBooks ?? const []) {
    _rebuildIndex();
  }

  List<BookApiModel> _allBooks;
  Map<String, BookApiModel> _catalog = {};

  void _rebuildIndex() {
    final index = <String, BookApiModel>{};
    for (final book in _allBooks) {
      final isbn13 = book.isbn.trim().toUpperCase();
      if (isbn13.isNotEmpty) {
        index[isbn13] = book;
      }
      final isbn10 = book.isbn10?.trim().toUpperCase();
      if (isbn10 != null && isbn10.isNotEmpty) {
        index[isbn10] = book;
      }
    }
    _catalog = index;
  }

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) async {
    return _catalog[isbn.trim().toUpperCase()];
  }

  @override
  Future<List<BookApiModel>> fetchAllBooks() async {
    return List.unmodifiable(_allBooks);
  }

  @override
  Future<void> saveAllBooks(List<BookApiModel> books) async {
    _allBooks = List<BookApiModel>.from(books);
    _rebuildIndex();
  }
}
