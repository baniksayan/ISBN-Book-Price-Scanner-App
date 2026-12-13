import 'package:book_store/data/models/book_api_model.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/domain/models/book.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_detail_view_model.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/test_book_fixtures.dart';

class _CountingInventoryService implements BookInventoryService {
  _CountingInventoryService(this._delegate);

  final BookInventoryService _delegate;
  int calls = 0;

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) {
    calls++;
    return _delegate.fetchBookByIsbn(isbn);
  }

  @override
  Future<List<BookApiModel>> fetchAllBooks() {
    return _delegate.fetchAllBooks();
  }
}

void main() {
  group('BookScannerViewModel', () {
    late _CountingInventoryService countingService;
    late BookRepository repository;
    late BookScannerViewModel viewModel;

    setUp(() {
      countingService = _CountingInventoryService(
        LocalBookInventoryService(seedBooks: bookCatalogSeed),
      );
      repository = BookRepository(inventoryService: countingService);
      viewModel = BookScannerViewModel(bookRepository: repository);
    });

    test('starts in idle state with no scanned book', () {
      expect(viewModel.status, BookScannerStatus.idle);
      expect(viewModel.scannedBook, isNull);
      expect(viewModel.results, isEmpty);
      expect(viewModel.isTorchOn, isFalse);
      expect(viewModel.isScannerPaused, isFalse);
    });

    test('finds book on barcode detection and formats original MRP', () async {
      await viewModel.onBarcodeDetected('9780143461159');

      expect(viewModel.status, BookScannerStatus.found);
      expect(viewModel.lookupSource, BookLookupSource.barcodeScan);
      expect(viewModel.scannedBook, isNotNull);
      expect(viewModel.scannedBook!.title, 'The Housemaid (No. 1)');
      expect(viewModel.scannedBook!.author, 'Freida McFadden');
      expect(viewModel.formattedOriginalMrp, '₹499');
    });

    test('returns Not verified when originalMrp is null', () async {
      await viewModel.onBarcodeDetected('9781542000178');

      expect(viewModel.status, BookScannerStatus.found);
      expect(viewModel.scannedBook!.title, 'Layla');
      expect(viewModel.formattedOriginalMrp, 'Not verified');
    });

    test('debounces consecutive duplicate barcode detections', () async {
      await viewModel.onBarcodeDetected('9780143461159');
      await viewModel.onBarcodeDetected('9780143461159');

      expect(countingService.calls, 1);
    });

    test('ignores non-ISBN 12-digit barcodes and detections while search is active (BUG-004)', () async {
      await viewModel.onBarcodeDetected('856347765085');
      expect(viewModel.status, BookScannerStatus.idle);
      expect(countingService.calls, 0);

      viewModel.setSearchActive(true);
      await viewModel.onBarcodeDetected('9780143461159');
      expect(viewModel.status, BookScannerStatus.idle);
      expect(countingService.calls, 0);
    });

    test('ignores barcode detections while camera scanner is paused', () async {
      viewModel.toggleScannerPaused();
      await viewModel.onBarcodeDetected('9780143461159');

      expect(viewModel.status, BookScannerStatus.idle);
      expect(countingService.calls, 0);
    });

    test(
      'resets torch when paused and ignores toggleTorch while paused (BUG-003)',
      () {
        viewModel.toggleTorch();
        expect(viewModel.isTorchOn, isTrue);

        viewModel.toggleScannerPaused();
        expect(viewModel.isScannerPaused, isTrue);
        expect(viewModel.isTorchOn, isFalse);

        viewModel.toggleTorch();
        expect(viewModel.isTorchOn, isFalse);
      },
    );

    test(
      'prunes off-screen selections when search hides selected books (BUG-009)',
      () async {
        await viewModel.loadStock();
        final firstBook = viewModel.stockBooks.first;
        final housemaid = viewModel.stockBooks.firstWhere(
          (b) => b.isbn == '9780143461159',
        );

        viewModel.toggleBookSelection(firstBook);
        viewModel.toggleBookSelection(housemaid);
        expect(viewModel.selectedCount, 2);

        // Filtering to 'Housemaid' keeps housemaid visible and prunes firstBook
        await viewModel.searchBooks('Housemaid');
        expect(viewModel.selectedCount, 1);
        expect(viewModel.isBookSelected(housemaid), isTrue);
        expect(viewModel.isBookSelected(firstBook), isFalse);

        // Filtering to 'Alchemist' hides housemaid and clears selection
        await viewModel.searchBooks('Alchemist');
        expect(viewModel.selectedCount, 0);
      },
    );

    test('searchBooks supports ISBN-13, ISBN-10, title, and author', () async {
      await viewModel.searchBooks('014346115x');
      expect(viewModel.status, BookScannerStatus.found);
      expect(viewModel.lookupSource, BookLookupSource.manualSearch);
      expect(viewModel.results, hasLength(1));
      expect(viewModel.results.first.title, 'The Housemaid (No. 1)');

      await viewModel.searchBooks('Freida McFadden');
      expect(viewModel.status, BookScannerStatus.found);
      expect(viewModel.results, hasLength(2));

      await viewModel.searchBooks('Alchemist');
      expect(viewModel.results, hasLength(1));
      expect(viewModel.results.first.title, 'The Alchemist');
    });

    test(
      'searchBooks reports error on empty input and notFound on missing query',
      () async {
        await viewModel.searchBooks('   ');
        expect(viewModel.status, BookScannerStatus.error);

        await viewModel.searchBooks('Nonexistent Book Title XYZ');
        expect(viewModel.status, BookScannerStatus.notFound);
        expect(viewModel.results, isEmpty);
      },
    );

    test('transitions to notFound when ISBN is missing from catalog', () async {
      await viewModel.onBarcodeDetected('9780000000000');

      expect(viewModel.status, BookScannerStatus.notFound);
      expect(viewModel.scannedBook, isNull);
      expect(viewModel.errorMessage, contains('9780000000000'));
    });

    test('transitions to error on malformed manual lookupIsbn', () async {
      await viewModel.lookupIsbn('bad-code');

      expect(viewModel.status, BookScannerStatus.error);
      expect(viewModel.scannedBook, isNull);
      expect(viewModel.errorMessage, contains('Invalid ISBN'));
    });

    test('clearScan resets state back to idle', () async {
      await viewModel.onBarcodeDetected('9780143461159');
      viewModel.clearScan();

      expect(viewModel.status, BookScannerStatus.idle);
      expect(viewModel.scannedBook, isNull);
      expect(viewModel.results, isEmpty);
      expect(viewModel.lastScannedIsbn, isNull);
    });
  });

  group('BookDetailViewModel', () {
    test('exposes spreadsheet inventory and falls back cleanly for unset discounts', () async {
      final repo = BookRepository(
        inventoryService: LocalBookInventoryService(seedBooks: bookCatalogSeed),
      );
      final book = await repo.getBookByIsbn('9780143461159');
      final detailVm = BookDetailViewModel(book: book!);

      expect(detailVm.title, 'The Housemaid (No. 1)');
      expect(detailVm.author, 'Freida McFadden');
      expect(detailVm.originalMrpLabel, '₹499');
      expect(detailVm.discountedPriceLabel, 'Not set');
      expect(detailVm.appliedDiscountLabel, 'Not set');
      expect(detailVm.maxDiscountLabel, 'Not set');
      expect(detailVm.initialQuantityLabel, '3');
      expect(detailVm.availableQuantityLabel, '3');
      expect(detailVm.soldQuantityLabel, '0');
      expect(detailVm.isInStock, isTrue);
      expect(detailVm.stockStatusLabel, 'In Stock');
    });

    test(
      'formats discounted price, savings, and max discount when present',
      () {
        const book = Book(
          isbn: '9780143461159',
          title: 'The Housemaid (No. 1)',
          author: 'Freida McFadden',
          initialQuantity: 40,
          availableQuantity: 14,
          originalMrp: 499,
          discountedPrice: 374,
          maxDiscountPercent: 30,
        );
        final detailVm = BookDetailViewModel(book: book);

        expect(detailVm.originalMrpLabel, '₹499');
        expect(detailVm.discountedPriceLabel, '₹374');
        expect(detailVm.savingsLabel, '₹125');
        expect(detailVm.maxDiscountLabel, '30%');
        expect(detailVm.initialQuantityLabel, '40');
        expect(detailVm.availableQuantityLabel, '14');
        expect(detailVm.soldQuantityLabel, '26');
      },
    );
  });
}
