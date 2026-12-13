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

    test('selectDateRange filters sales inclusively (From Date - To Date) and builds continuous chart series', () async {
      final nov30 = DateTime(2026, 11, 30, 12);
      final dec1 = DateTime(2026, 12, 1, 10);
      final dec3 = DateTime(2026, 12, 3, 15);
      final dec6 = DateTime(2026, 12, 6, 18);
      final dec8 = DateTime(2026, 12, 8, 9);

      for (final dt in [nov30, dec1, dec3, dec6, dec8]) {
        await salesService.saveSalesForDate(dt, [
          SaleRecord(
            id: 's_${dt.month}_${dt.day}',
            catalogKey: '9780143461159',
            isbn: '9780143461159',
            title: 'The Housemaid (No. 1)',
            author: 'Freida McFadden',
            unitMrp: 499,
            unitSellingPrice: 300,
            quantity: 1,
            soldAt: dt,
          ),
        ]);
      }

      await salesViewModel.loadTodaysSales();
      salesViewModel.selectDateRange(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 6),
      );

      expect(salesViewModel.scope, SalesDateScope.dateRange);
      expect(salesViewModel.sales, hasLength(3));
      expect(salesViewModel.totalRevenue, 900.0);
      expect(salesViewModel.activeScopeLabel, '01 Dec – 06 Dec 2026');

      // Market chart plots all 6 days between 1 Dec and 6 Dec including zero-sale gaps
      final series = salesViewModel.marketChartSeries;
      expect(series, hasLength(6));
      expect(series[0].verifiedRevenue, 300.0); // Dec 1
      expect(series[1].verifiedRevenue, 0.0); // Dec 2 silent day
      expect(series[2].verifiedRevenue, 300.0); // Dec 3
      expect(series[5].verifiedRevenue, 300.0); // Dec 6
    });

    test('updateSalePrice updates selling price (249 -> 200 -> 215), revenue, and persists offline', () async {
      final negotiatedBook =
          (await bookRepository.getBookByIsbn('9780143461159'))!.copyWith(
            originalMrp: 499,
            discountedPrice: 249,
            buyingPrice: 85,
            minSellingPrice: 100,
          );
      await salesViewModel.recordSalesForBooks([negotiatedBook]);

      expect(salesViewModel.totalRevenue, 249.0);
      final recorded = salesViewModel.sales.first;
      expect(recorded.effectiveUnitPrice, 249.0);
      expect(recorded.unitBuyingPrice, 85.0);
      expect(recorded.unitMinSellingPrice, 100.0);

      // Customer negotiates ₹200 instead of ₹249
      final updated = await salesViewModel.updateSalePrice(recorded, 200);
      expect(updated, isNotNull);
      expect(updated!.effectiveUnitPrice, 200.0);
      expect(updated.catalogSellingPrice, 249.0);
      expect(updated.hasManualPriceAdjustment, isTrue);
      expect(salesViewModel.totalRevenue, 200.0);
      expect(salesViewModel.formattedTotalRevenue, '₹200');

      // Reload via fresh ViewModel confirms offline persistence
      final freshVm = TodaysSalesViewModel(
        salesRepository: salesRepository,
        exportService: fakeExportService,
      );
      await freshVm.loadTodaysSales();
      expect(freshVm.totalRevenue, 200.0);

      // Can re-edit selling price again later
      await freshVm.updateSalePrice(freshVm.sales.first, 215);
      expect(freshVm.totalRevenue, 215.0);
      expect(freshVm.formattedTotalRevenue, '₹215');
    });

    test('updateSalePrice on unverified-MRP bill sets isPriceEdited=true & hasManualPriceAdjustment (BUG-V3-001)', () async {
      final unverifiedBook = (await bookRepository.searchBooks('Twisted Games'))
          .first;
      expect(unverifiedBook.originalMrp, isNull);
      await salesViewModel.recordSalesForBooks([unverifiedBook]);

      final recorded = salesViewModel.sales.first;
      expect(recorded.effectiveUnitPrice, isNull);
      expect(recorded.hasManualPriceAdjustment, isFalse);

      final updated = await salesViewModel.updateSalePrice(recorded, 180);
      expect(updated, isNotNull);
      expect(updated!.effectiveUnitPrice, 180.0);
      expect(updated.isPriceEdited, isTrue);
      expect(updated.hasManualPriceAdjustment, isTrue);
      expect(salesViewModel.totalRevenue, 180.0);

      final freshVm = TodaysSalesViewModel(
        salesRepository: salesRepository,
        exportService: fakeExportService,
      );
      await freshVm.loadTodaysSales();
      expect(freshVm.sales.first.isPriceEdited, isTrue);
      expect(freshVm.sales.first.hasManualPriceAdjustment, isTrue);
      expect(freshVm.totalRevenue, 180.0);
    });
  });
}
