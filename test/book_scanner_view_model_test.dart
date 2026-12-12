import 'package:book_store/data/models/book_api_model.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_detail_view_model.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingInventoryService implements BookInventoryService {
  _CountingInventoryService(this._delegate);

  final BookInventoryService _delegate;
  int calls = 0;

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) {
    calls++;
    return _delegate.fetchBookByIsbn(isbn);
  }
}

void main() {
  group('BookScannerViewModel', () {
    late _CountingInventoryService countingService;
    late BookRepository repository;
    late BookScannerViewModel viewModel;

    setUp(() {
      countingService = _CountingInventoryService(LocalBookInventoryService());
      repository = BookRepository(inventoryService: countingService);
      viewModel = BookScannerViewModel(bookRepository: repository);
    });

    test('starts in idle state with no scanned book', () {
      expect(viewModel.status, BookScannerStatus.idle);
      expect(viewModel.scannedBook, isNull);
      expect(viewModel.isTorchOn, isFalse);
      expect(viewModel.isManualEntryVisible, isFalse);
    });

    test('finds book on barcode detection and formats original MRP', () async {
      await viewModel.onBarcodeDetected('9780143461159');

      expect(viewModel.status, BookScannerStatus.found);
      expect(viewModel.scannedBook, isNotNull);
      expect(viewModel.scannedBook!.title, 'The Housemaid');
      expect(viewModel.scannedBook!.author, 'Freida McFadden');
      expect(viewModel.formattedOriginalMrp, '₹499');
    });

    test('debounces consecutive duplicate barcode detections', () async {
      await viewModel.onBarcodeDetected('9780143461159');
      await viewModel.onBarcodeDetected('9780143461159');

      expect(countingService.calls, 1);
    });

    test('transitions to notFound when ISBN is missing from catalog', () async {
      await viewModel.onBarcodeDetected('9780000000000');

      expect(viewModel.status, BookScannerStatus.notFound);
      expect(viewModel.scannedBook, isNull);
      expect(viewModel.errorMessage, contains('9780000000000'));
    });

    test('transitions to error on malformed ISBN', () async {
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
      expect(viewModel.lastScannedIsbn, isNull);
    });

    test('toggles torch and manual entry visibility', () {
      viewModel.toggleTorch();
      viewModel.toggleManualEntry();

      expect(viewModel.isTorchOn, isTrue);
      expect(viewModel.isManualEntryVisible, isTrue);
    });
  });

  group('BookDetailViewModel', () {
    test('exposes formatted pricing and inventory details', () async {
      final repo = BookRepository(
        inventoryService: LocalBookInventoryService(),
      );
      final book = await repo.getBookByIsbn('9780143461159');
      final detailVm = BookDetailViewModel(book: book!);

      expect(detailVm.title, 'The Housemaid');
      expect(detailVm.author, 'Freida McFadden');
      expect(detailVm.originalMrpLabel, '₹499');
      expect(detailVm.discountedPriceLabel, '₹374');
      expect(detailVm.savingsLabel, '₹125');
      expect(detailVm.maxDiscountLabel, '30%');
      expect(detailVm.initialQuantityLabel, '40');
      expect(detailVm.availableQuantityLabel, '14');
      expect(detailVm.soldQuantityLabel, '26');
      expect(detailVm.isInStock, isTrue);
      expect(detailVm.stockStatusLabel, 'In Stock');
    });
  });
}
