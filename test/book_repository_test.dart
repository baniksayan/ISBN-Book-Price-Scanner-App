import 'package:book_store/data/models/book_api_model.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyInventoryService implements BookInventoryService {
  _SpyInventoryService(this._delegate);

  final BookInventoryService _delegate;
  int fetchCount = 0;

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) {
    fetchCount++;
    return _delegate.fetchBookByIsbn(isbn);
  }
}

void main() {
  group('BookRepository', () {
    late _SpyInventoryService spyService;
    late BookRepository repository;

    setUp(() {
      spyService = _SpyInventoryService(LocalBookInventoryService());
      repository = BookRepository(inventoryService: spyService);
    });

    test('normalizes hyphenated ISBN and maps BookApiModel to Book', () async {
      final book = await repository.getBookByIsbn('978-0-14-346115-9');

      expect(book, isNotNull);
      expect(book!.isbn, '9780143461159');
      expect(book.title, 'The Housemaid');
      expect(book.author, 'Freida McFadden');
      expect(book.originalMrp, 499.0);
      expect(book.discountedPrice, 374.0);
      expect(book.initialQuantity, 40);
      expect(book.availableQuantity, 14);
      expect(book.maxDiscountPercent, 30.0);
    });

    test('caches book lookups by normalized ISBN', () async {
      await repository.getBookByIsbn('9780143461159');
      await repository.getBookByIsbn('978-0143461159');

      expect(spyService.fetchCount, 1);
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
