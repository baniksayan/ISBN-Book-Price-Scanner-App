import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/sales_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/data/services/export_service.dart';
import 'package:book_store/data/services/sales_service.dart';
import 'package:book_store/domain/models/sale_record.dart';
import 'package:book_store/ui/features/sales/view_models/todays_sales_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/test_book_fixtures.dart';

void main() {
  group('SalesRepository & TodaysSalesViewModel', () {
    late BookRepository bookRepository;
    late InMemorySalesService salesService;
    late SalesRepository salesRepository;
    late FakeExportService fakeExportService;
    late TodaysSalesViewModel salesViewModel;

    setUp(() {
      bookRepository = BookRepository(
        inventoryService: LocalBookInventoryService(seedBooks: bookCatalogSeed),
      );
      salesService = InMemorySalesService();
      salesRepository = SalesRepository(
        salesService: salesService,
        bookRepository: bookRepository,
      );
      fakeExportService = FakeExportService();
      salesViewModel = TodaysSalesViewModel(
        salesRepository: salesRepository,
        exportService: fakeExportService,
      );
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

    test('supports multi-day history filtering and PDF-only export', () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await salesService.saveSalesForDate(yesterday, [
        SaleRecord(
          id: 'hist_1',
          catalogKey: '9780143461159',
          isbn: '9780143461159',
          title: 'The Housemaid (No. 1)',
          author: 'Freida McFadden',
          unitMrp: 499,
          quantity: 1,
          soldAt: yesterday,
        ),
      ]);

      final alchemist = await bookRepository.getBookByIsbn('9788172234980');
      await salesViewModel.recordSalesForBooks([alchemist!]);

      expect(salesViewModel.scope, SalesDateScope.today);
      expect(salesViewModel.sales, hasLength(1));
      expect(salesViewModel.sales.first.title, 'The Alchemist');

      salesViewModel.selectDate(yesterday);
      expect(salesViewModel.sales, hasLength(1));
      expect(salesViewModel.sales.first.title, 'The Housemaid (No. 1)');

      salesViewModel.selectAllHistory();
      expect(salesViewModel.sales, hasLength(2));
      expect(salesViewModel.overallAnalytics.activeSellingDays, 2);

      final exported = await salesViewModel.exportAnalyticsPdf();
      expect(exported!.format, ExportFormat.pdf);
      expect(fakeExportService.lastFormat, ExportFormat.pdf);
    });

    test(
      'restocking after a sale preserves Sold / Dispatched count (BUG-005)',
      () async {
        final alchemist = await bookRepository.getBookByIsbn('9788172234980');
        expect(alchemist!.initialQuantity, 1);
        expect(alchemist.availableQuantity, 1);
        expect(alchemist.soldQuantity, 0);

        await salesViewModel.recordSalesForBooks([alchemist]);
        final afterSale = await bookRepository.getBookByIsbn('9788172234980');
        expect(afterSale!.initialQuantity, 1);
        expect(afterSale.availableQuantity, 0);
        expect(afterSale.soldQuantity, 1);

        await salesViewModel.restockBooks([afterSale]);
        final afterRestock = await bookRepository.getBookByIsbn(
          '9788172234980',
        );
        expect(afterRestock!.initialQuantity, 2);
        expect(afterRestock.availableQuantity, 1);
        expect(afterRestock.soldQuantity, 1);
      },
    );

    test('flags unverified-MRP sales in Sales summary (BUG-008)', () async {
      final alchemist = await bookRepository.getBookByIsbn('9788172234980');
      final ikigai = (await bookRepository.searchBooks('Ikigai')).first;

      await salesViewModel.recordSalesForBooks([alchemist!, ikigai]);

      expect(salesViewModel.totalUnitsSold, 2);
      expect(salesViewModel.totalRevenue, 425.0);
      expect(salesViewModel.unverifiedUnitsCount, 1);
      expect(salesViewModel.hasUnverifiedItems, isTrue);
      expect(
        salesViewModel.unverifiedSummaryNote,
        'Excludes 1 unverified MRP item',
      );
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
