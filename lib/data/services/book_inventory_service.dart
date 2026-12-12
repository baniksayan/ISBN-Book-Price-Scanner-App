import '../models/book_api_model.dart';
import 'book_catalog_seed.dart';

/// Contract for fetching raw book inventory data by ISBN or listing catalog books.
abstract interface class BookInventoryService {
  /// Fetches a [BookApiModel] matching [isbn] (ISBN-13 or ISBN-10), or `null`.
  Future<BookApiModel?> fetchBookByIsbn(String isbn);

  /// Returns all book records available in the inventory catalog.
  Future<List<BookApiModel>> fetchAllBooks();
}

/// In-memory bookstore catalog service backed by the imported inventory sheet.
class LocalBookInventoryService implements BookInventoryService {
  LocalBookInventoryService({List<BookApiModel>? seedBooks})
    : _allBooks = List.unmodifiable(seedBooks ?? bookCatalogSeed),
      _catalog = _buildIndex(seedBooks ?? bookCatalogSeed);

  final List<BookApiModel> _allBooks;
  final Map<String, BookApiModel> _catalog;

  static Map<String, BookApiModel> _buildIndex(List<BookApiModel> books) {
    final index = <String, BookApiModel>{};
    for (final book in books) {
      final isbn13 = book.isbn.trim().toUpperCase();
      if (isbn13.isNotEmpty) {
        index[isbn13] = book;
      }
      final isbn10 = book.isbn10?.trim().toUpperCase();
      if (isbn10 != null && isbn10.isNotEmpty) {
        index[isbn10] = book;
      }
    }
    return index;
  }

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) async {
    return _catalog[isbn.trim().toUpperCase()];
  }

  @override
  Future<List<BookApiModel>> fetchAllBooks() async {
    return _allBooks;
  }
}
