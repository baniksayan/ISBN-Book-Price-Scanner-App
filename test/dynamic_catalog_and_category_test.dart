import 'dart:io';

import 'package:book_store/data/repositories/activity_log_repository.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/category_repository.dart';
import 'package:book_store/data/repositories/sales_repository.dart';
import 'package:book_store/data/services/activity_log_service.dart';
import 'package:book_store/data/services/book_category_service.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/data/services/export_service.dart';
import 'package:book_store/data/services/sales_service.dart';
import 'package:book_store/domain/models/book.dart';
import 'package:book_store/ui/core/app_theme.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:book_store/ui/features/book_scanner/views/main_dashboard_view.dart';
import 'package:book_store/ui/features/catalog/view_models/book_form_view_model.dart';
import 'package:book_store/ui/features/sales/view_models/todays_sales_view_model.dart';
import 'package:book_store/ui/features/stock/view_models/stock_inventory_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> expectAccessibilityGuidelines(WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    } finally {
      handle.dispose();
    }
  }

  group('Dynamic Offline Book Catalog & Category Repository', () {
    test('FileBookInventoryService starts empty and persists dynamic books offline across restarts', () async {
      final tempDir = await Directory.systemTemp.createTemp('book_cat_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final service1 = FileBookInventoryService(
        directoryProvider: () async => tempDir,
      );
      final repo1 = BookRepository(inventoryService: service1);

      expect(await repo1.getAllBooks(), isEmpty);

      final saved = await repo1.saveBook(
        const Book(
          isbn: '9780143461159',
          title: 'The Housemaid (No. 1)',
          author: 'Freida McFadden',
          initialQuantity: 5,
          availableQuantity: 4,
          originalMrp: 499,
          discountedPrice: 399,
          buyingPrice: 220,
          minSellingPrice: 250,
          category: 'This Year Personal Invested Books',
        ),
      );

      expect(saved.isbn10, '014346115X');
      expect(saved.serialNumber, 1);

      // Fresh service & repo simulating cold app restart
      final service2 = FileBookInventoryService(
        directoryProvider: () async => tempDir,
      );
      final repo2 = BookRepository(inventoryService: service2);
      final reloaded = await repo2.getAllBooks();

      expect(reloaded, hasLength(1));
      expect(reloaded.first.title, 'The Housemaid (No. 1)');
      expect(reloaded.first.buyingPrice, 220);
      expect(reloaded.first.minSellingPrice, 250);
      expect(reloaded.first.category, 'This Year Personal Invested Books');

      final byIsbn10 = await repo2.getBookByIsbn('014346115x');
      expect(byIsbn10?.title, 'The Housemaid (No. 1)');
    });

    test('SharedPreferencesCategoryService initializes starter investment categories and supports full CRUD', () async {
      SharedPreferences.setMockInitialValues({});
      final service = SharedPreferencesCategoryService();
      final catRepo = CategoryRepository(categoryService: service);

      final initial = await catRepo.getCategories();
      expect(initial.map((c) => c.name), [
        'Old Combined Invested Books',
        'Old Personal Invested Books',
        'This Year Personal Invested Books',
        'This Year Combined Invested Books',
      ]);

      final custom = await catRepo.addCategory(
        rawName: 'Collector Editions',
        description: 'Signed hardcovers',
      );
      expect((await catRepo.getCategories()), hasLength(5));

      await catRepo.updateCategory(custom, newName: 'Limited Editions');
      expect(
        (await catRepo.getCategories()).any(
          (c) => c.name == 'Limited Editions',
        ),
        isTrue,
      );

      await catRepo.deleteCategory(custom.id);
      expect((await catRepo.getCategories()), hasLength(4));
    });

    test('BookFormViewModel auto-calculates discount %, syncs quantities, converts ISBNs, and enforces min selling floor', () async {
      final bookRepo = BookRepository(
        inventoryService: LocalBookInventoryService(),
      );
      final catRepo = CategoryRepository(
        categoryService: InMemoryCategoryService(),
      );
      final vm = BookFormViewModel(
        bookRepository: bookRepo,
        categoryRepository: catRepo,
      );
      await vm.loadCategories();

      vm.setTitle('Atomic Habits');
      vm.setAuthor('James Clear');
      final derived10 = vm.setIsbn13('9781847941831');
      expect(derived10, '1847941834');

      vm.setOriginalMrp('500');
      vm.setDiscountedPrice('400');
      expect(vm.calculatedCurrentDiscountPercent, closeTo(20.0, 0.01));
      expect(vm.calculatedSavingsAmount, 100);
      expect(vm.currentDiscountSummary, contains('20% off'));

      vm.setBuyingPrice('200');
      vm.setMinSellingPrice('50');
      expect(vm.isSellingBelowMinimumFloor, isFalse);
      expect(vm.estimatedUnitMargin, 200);
      expect(vm.derivedMaxDiscountPercent, closeTo(90.0, 0.01));

      // Attempt to drop selling price under ₹50 floor -> blocked by validation
      vm.setDiscountedPrice('40');
      expect(vm.isSellingBelowMinimumFloor, isTrue);
      expect(await vm.save(), isNull);
      expect(vm.formError, contains('under minimum allowed floor'));

      // Restore valid selling price & test quantity sync
      vm.setDiscountedPrice('399');
      vm.updateTotalQty('10');
      vm.updateSoldQty('3');
      expect(vm.remainingQtyText, '7');

      vm.updateRemainingQty('6');
      expect(vm.soldQtyText, '4');

      final saved = await vm.save();
      expect(saved, isNotNull);
      expect(saved!.initialQuantity, 10);
      expect(saved.availableQuantity, 6);
      expect(saved.soldQuantity, 4);
    });

    test('BookFormViewModel negative margin omits double minus and populates per-field errors (BUG-V3-005)', () async {
      final bookRepo = BookRepository(
        inventoryService: LocalBookInventoryService(),
      );
      final catRepo = CategoryRepository(
        categoryService: InMemoryCategoryService(),
      );
      final vm = BookFormViewModel(
        bookRepository: bookRepo,
        categoryRepository: catRepo,
      );
      await vm.loadCategories();

      // Empty submit sets per-field title & author errors
      expect(await vm.save(), isNull);
      expect(vm.titleError, 'Book title is required.');
      expect(vm.authorError, 'Author name is required.');

      // Selling below buying cost uses "Loss of ₹100" without double negative
      vm.setTitle('Test Book');
      vm.setAuthor('Test Author');
      vm.setOriginalMrp('400');
      vm.setDiscountedPrice('150');
      vm.setBuyingPrice('250');
      expect(vm.marginSummary, 'Loss of ₹100 per copy vs buying cost');
    });

    test('SalesRepository blocks selling books priced below their minimum selling floor', () async {
      final bookRepo = BookRepository(
        inventoryService: LocalBookInventoryService(),
      );
      await bookRepo.saveBook(
        const Book(
          isbn: '9780143461159',
          title: 'Protected Book',
          author: 'Author A',
          initialQuantity: 3,
          availableQuantity: 3,
          originalMrp: 45,
          buyingPrice: 40,
          minSellingPrice: 50,
        ),
      );
      final book = (await bookRepo.getBookByIsbn('9780143461159'))!;
      final salesRepo = SalesRepository(
        salesService: InMemorySalesService(),
        bookRepository: bookRepo,
      );

      final result = await salesRepo.recordSales([book]);
      expect(result.recordedCount, 0);
      expect(result.skippedBelowMinPriceCount, 1);
      expect(result.blockedMinPriceBooks.single.title, 'Protected Book');
      expect(
        (await bookRepo.getBookByIsbn('9780143461159'))!.availableQuantity,
        3,
      );
    });
  });

  testWidgets(
    'Empty dynamic catalog -> Hamburger sub-options -> Add New Book -> Manage Categories -> Search & Floor Protection',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bookRepo = BookRepository(
        inventoryService: LocalBookInventoryService(),
      );
      final catRepo = CategoryRepository(
        categoryService: InMemoryCategoryService(),
      );
      final salesRepo = SalesRepository(
        salesService: InMemorySalesService(),
        bookRepository: bookRepo,
      );
      final logRepo = ActivityLogRepository(
        logService: InMemoryActivityLogService(),
      );

      final scannerVm = BookScannerViewModel(bookRepository: bookRepo);
      final stockVm = StockInventoryViewModel(
        bookRepository: bookRepo,
        categoryRepository: catRepo,
      );
      final salesVm = TodaysSalesViewModel(
        salesRepository: salesRepo,
        exportService: FakeExportService(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MainDashboardView(
            viewModel: scannerVm,
            stockViewModel: stockVm,
            salesViewModel: salesVm,
            bookRepository: bookRepo,
            categoryRepository: catRepo,
            activityLogRepository: logRepo,
            exportService: FakeExportService(),
            userName: 'Sayan',
            cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to empty Stock tab -> confirms dynamic empty state & Add Book button
      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();
      expect(find.text('Your dynamic catalog is empty'), findsOneWidget);
      expect(
        find.byKey(const Key('empty_stock_add_book_button')),
        findsOneWidget,
      );

      // Open Hamburger Drawer -> verify expandable parent groups and sub-options
      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('drawer_catalog_group')), findsOneWidget);
      expect(find.byKey(const Key('drawer_add_book_item')), findsOneWidget);
      expect(find.byKey(const Key('drawer_manage_books_item')), findsOneWidget);
      expect(
        find.byKey(const Key('drawer_manage_categories_item')),
        findsOneWidget,
      );

      // Verify full form accessibility before scrolling
      await expectAccessibilityGuidelines(tester);

      // Open Add New Book screen
      await tester.tap(find.byKey(const Key('drawer_add_book_item')));
      await tester.pumpAndSettle();
      await expectAccessibilityGuidelines(tester);

      // Add a dynamic category inline from BookFormView via shared CategoryFormDialog
      await tester.tap(find.byKey(const Key('book_form_add_category_button')));
      await tester.pumpAndSettle();
      expect(find.text('Add Category'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);
      await tester.enterText(
        find.byKey(const Key('category_dialog_name_input')),
        'Book Fair 2026 Pool',
      );
      await tester.tap(find.byKey(const Key('category_dialog_save_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('book_form_title_input')),
        'Deep Work',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_author_input')),
        'Cal Newport',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_isbn13_input')),
        '9780349413686',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_mrp_input')),
        '500',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_discount_price_input')),
        '375',
      );
      await tester.pumpAndSettle();

      // Auto-calculated discount % updates live
      expect(find.textContaining('25% off'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('book_form_buying_price_input')),
        '200',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_min_price_input')),
        '220',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_total_qty_input')),
        '8',
      );
      await tester.enterText(
        find.byKey(const Key('book_form_sold_qty_input')),
        '2',
      );
      await tester.pumpAndSettle();

      final remField = tester.widget<TextField>(
        find.byKey(const Key('book_form_remaining_qty_input')),
      );
      expect(remField.controller?.text, '6');

      await tester.scrollUntilVisible(
        find.byKey(const Key('book_form_save_button')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('book_form_scroll_view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('book_form_save_button')));
      await tester.pumpAndSettle();

      // Immediately visible on Stock tab under the dynamic category
      expect(find.text('Deep Work'), findsOneWidget);
      expect(find.text('6 left'), findsOneWidget);
      expect(find.text('Book Fair 2026 Pool'), findsWidgets);

      // Navigate back to Dashboard -> search works cleanly & inspect BookDetailView
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('dashboard_search_input')),
        '9780349413686',
      );
      await tester.pumpAndSettle();
      expect(find.text('Deep Work'), findsOneWidget);
      expect(find.text('₹500'), findsOneWidget);

      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      expect(find.text('Our Buying Price'), findsOneWidget);
      expect(find.text('₹200'), findsOneWidget);
      expect(find.text('Minimum Selling Price'), findsOneWidget);
      expect(find.text('₹220'), findsOneWidget);
      expect(find.text('Book Fair 2026 Pool'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Manage Books & Book Categories from Drawer
      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drawer_manage_books_item')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalog_manager_list')), findsOneWidget);
      expect(find.text('Deep Work'), findsOneWidget);

      // Remove Book modal shows redesigned Remove Book? copy, SVG, and actions
      await tester.tap(find.byKey(const Key('delete_book_9780349413686')));
      await tester.pumpAndSettle();
      expect(find.text('Remove Book?'), findsOneWidget);
      expect(
        find.text('Delete "Deep Work" from your dynamic catalog?'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('remove_book_close_button')), findsOneWidget);
      await expectAccessibilityGuidelines(tester);
      await tester.tap(find.byKey(const Key('cancel_delete_book_button')));
      await tester.pumpAndSettle();
      expect(find.text('Deep Work'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drawer_manage_categories_item')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('category_manager_list')), findsOneWidget);
      expect(find.text('Old Combined Invested Books'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      // + New Category modal shows redesigned Add Category copy, SVG, and + Save action
      await tester.tap(find.byKey(const Key('category_manager_add_button')));
      await tester.pumpAndSettle();
      expect(find.text('Add Category'), findsOneWidget);
      expect(
        find.text('Create a new book category to organize your collection.'),
        findsOneWidget,
      );
      expect(find.text('Add a short description or note...'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);
      await tester.tap(find.byKey(const Key('category_dialog_close_button')));
      await tester.pumpAndSettle();

      // Edit Category modal shows redesigned Edit Category copy, SVG, and actions
      await tester.tap(
        find.byKey(const Key('edit_category_old_combine_invested')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit Category'), findsOneWidget);
      expect(find.text('Update the category name and notes.'), findsOneWidget);
      expect(
        find.byKey(const Key('category_dialog_close_button')),
        findsOneWidget,
      );
      await expectAccessibilityGuidelines(tester);
      await tester.tap(find.byKey(const Key('category_dialog_cancel_button')));
      await tester.pumpAndSettle();

      // Delete Category modal shows redesigned Delete Category? copy, notice, and actions
      await tester.tap(
        find.byKey(const Key('delete_category_old_combine_invested')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete Category?'), findsOneWidget);
      expect(
        find.text('Remove "Old Combined Invested Books"?'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'assigned book(s) will remain in your catalog as Uncategorized.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('delete_category_close_button')),
        findsOneWidget,
      );
      await expectAccessibilityGuidelines(tester);

      await tester.tap(find.byKey(const Key('delete_category_close_button')));
      await tester.pumpAndSettle();
      expect(find.text('Old Combined Invested Books'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('delete_category_old_combine_invested')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_category_button')));
      await tester.pumpAndSettle();
      expect(find.text('Old Combined Invested Books'), findsNothing);

      // BUG-V3-006: Duplicate category validates inline without discarding Name & Notes
      await tester.tap(find.byKey(const Key('category_manager_add_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('category_dialog_name_input')),
        'Old Personal Invested Books',
      );
      await tester.enterText(
        find.byKey(const Key('category_dialog_desc_input')),
        'Preserved note text',
      );
      await tester.tap(find.byKey(const Key('category_dialog_save_button')));
      await tester.pumpAndSettle();

      // Modal stays open with inline error AND preserved inputs
      expect(find.text('Add Category'), findsOneWidget);
      expect(
        find.text('Category "Old Personal Invested Books" already exists.'),
        findsOneWidget,
      );
      expect(find.text('Preserved note text'), findsOneWidget);
      await tester.tap(find.byKey(const Key('category_dialog_cancel_button')));
      await tester.pumpAndSettle();
    },
  );
}
