import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/sales_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/data/services/sales_service.dart';
import 'package:book_store/ui/features/sales/view_models/todays_sales_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SalesRepository & TodaysSalesViewModel', () {
    late BookRepository bookRepository;
    late InMemorySalesService salesService;
    late SalesRepository salesRepository;
    late TodaysSalesViewModel salesViewModel;

    setUp(() {
      bookRepository = BookRepository(
        inventoryService: LocalBookInventoryService(),
      );
      salesService = InMemorySalesService();
      salesRepository = SalesRepository(
        salesService: salesService,
        bookRepository: bookRepository,
      );
      salesViewModel = TodaysSalesViewModel(salesRepository: salesRepository);
    });

    test(
      'records sales for selected in-stock books and updates stock counts',
      () async {
        final book1 = await bookRepository.getBookByIsbn('9780143461159');
        final book2 = await bookRepository.getBookByIsbn('9781398518209');

        final result = await salesViewModel.recordSalesForBooks([
          book1!,
          book2!,
        ]);

        expect(result.recordedCount, 2);
        expect(result.skippedOutOfStockCount, 0);
        expect(salesViewModel.totalUnitsSold, 2);
        expect(salesViewModel.totalRevenue, 998.0);
        expect(salesViewModel.formattedTotalRevenue, '₹998');

        final updated1 = await bookRepository.getBookByIsbn('9780143461159');
        final updated2 = await bookRepository.getBookByIsbn('9781398518209');
        expect(updated1!.availableQuantity, 2);
        expect(updated2!.availableQuantity, 1);
      },
    );

    test('restockBooks increments available quantity', () async {
      final book = await bookRepository.getBookByIsbn('9780143461159');
      final count = await salesViewModel.restockBooks([book!]);

      expect(count, 1);
      final updated = await bookRepository.getBookByIsbn('9780143461159');
      expect(updated!.availableQuantity, 4);
      expect(updated.initialQuantity, 4);
    });

    test('undoSale removes record and restores book stock quantity', () async {
      final book = await bookRepository.getBookByIsbn('9780143461159');
      await salesViewModel.recordSalesForBooks([book!]);

      expect(salesViewModel.sales, hasLength(1));
      expect(
        (await bookRepository.getBookByIsbn('9780143461159'))!
            .availableQuantity,
        2,
      );

      await salesViewModel.undoSale(salesViewModel.sales.first);

      expect(salesViewModel.sales, isEmpty);
      expect(salesViewModel.totalUnitsSold, 0);
      expect(
        (await bookRepository.getBookByIsbn('9780143461159'))!
            .availableQuantity,
        3,
      );
    });
  });
}
