import 'package:book_store/data/models/book_api_model.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/test_book_fixtures.dart';

class _SpyInventoryService implements BookInventoryService {
  _SpyInventoryService(this._delegate);

  final BookInventoryService _delegate;
  int fetchByIsbnCount = 0;
  int fetchAllCount = 0;

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) {
    fetchByIsbnCount++;
    return _delegate.fetchBookByIsbn(isbn);
  }

  @override
  Future<List<BookApiModel>> fetchAllBooks() {
    fetchAllCount++;
    return _delegate.fetchAllBooks();
  }
}

void main() {
  group('BookRepository', () {
    late _SpyInventoryService spyService;
    late BookRepository repository;

    setUp(() {
      spyService = _SpyInventoryService(
        LocalBookInventoryService(seedBooks: bookCatalogSeed),
      );
      repository = BookRepository(inventoryService: spyService);
    });

    test(
      'normalizes hyphenated ISBN-13 and maps imported BookApiModel to Book',
      () async {
        final book = await repository.getBookByIsbn('978-0-14-346115-9');

        expect(book, isNotNull);
        expect(book!.serialNumber, 2);
        expect(book.isbn, '9780143461159');
        expect(book.isbn10, '014346115X');
        expect(book.title, 'The Housemaid (No. 1)');
        expect(book.author, 'Freida McFadden');
        expect(book.originalMrp, 499.0);
        expect(book.initialQuantity, 3);
        expect(book.availableQuantity, 3);
      },
    );

    test('supports ISBN-10 lookup including lowercase check digit x', () async {
      final book = await repository.getBookByIsbn('014346115x');

      expect(book, isNotNull);
      expect(book!.title, 'The Housemaid (No. 1)');
      expect(book.isbn, '9780143461159');
    });

    test('caches book lookups across normalized ISBN-13 and ISBN-10', () async {
      await repository.getBookByIsbn('9780143461159');
      await repository.getBookByIsbn('978-0143461159');
      await repository.getBookByIsbn('014346115X');

      expect(spyService.fetchByIsbnCount, 1);
    });

    test('isBookBarcode accepts 978/979 ISBN-13 and ISBN-10 but rejects UPC-A/EAN-8', () {
      expect(BookRepository.isBookBarcode('9780143461159'), isTrue);
      expect(BookRepository.isBookBarcode('9791234567890'), isTrue);
      expect(BookRepository.isBookBarcode('014346115X'), isTrue);
      expect(BookRepository.isBookBarcode('856347765085'), isFalse);
      expect(BookRepository.isBookBarcode('12345678'), isFalse);
      expect(BookRepository.isBookBarcode('8901234567890'), isFalse);
    });

    test('searchBooks reuses ISBN validation and getBookByIsbn for ISBN-13 and ISBN-10', () async {
      final byIsbn13 = await repository.searchBooks('978-0143461159');
      final byIsbn10 = await repository.searchBooks('014346115x');

      expect(byIsbn13, hasLength(1));
      expect(byIsbn13.first.title, 'The Housemaid (No. 1)');
      expect(byIsbn10, hasLength(1));
      expect(byIsbn10.first.title, 'The Housemaid (No. 1)');
      expect(spyService.fetchByIsbnCount, 1);
      expect(spyService.fetchAllCount, 0);
    });

    test(
      'searchBooks supports 1-3 digit ISBN prefixes like 978 (BUG-010)',
      () async {
        final prefix3 = await repository.searchBooks('978');
        expect(prefix3, isNotEmpty);
        expect(prefix3.length, 49);

        final prefix2 = await repository.searchBooks('97');
        expect(prefix2.length, 49);
      },
    );

    test('searchBooks finds books by title and author name', () async {
      final byTitle = await repository.searchBooks('housemaid');
      expect(byTitle.map((b) => b.title), [
        'The Housemaid (No. 1)',
        'The Housemaid Is Watching',
      ]);

      final byAuthor = await repository.searchBooks('Paulo Coelho');
      expect(byAuthor.map((b) => b.title), [
        'Eleven Minutes',
        'The Alchemist',
        'The Zahir',
      ]);

      final unverifiedIsbnTitle = await repository.searchBooks('Ikigai');
      expect(unverifiedIsbnTitle, hasLength(1));
      expect(unverifiedIsbnTitle.first.originalMrp, isNull);
    });

    test('loads entries with unverified MRP accurately', () async {
      final book = await repository.getBookByIsbn('9781542000178');

      expect(book, isNotNull);
      expect(book!.title, 'Layla');
      expect(book.author, 'Colleen Hoover');
      expect(book.originalMrp, isNull);
    });

    test('returns null when ISBN is valid but not in inventory', () async {
      final book = await repository.getBookByIsbn('9780000000000');

      expect(book, isNull);
    });

    test('throws FormatException for invalid ISBN strings', () async {
      expect(() => repository.getBookByIsbn('12345'), throwsFormatException);
    });
  });
}
