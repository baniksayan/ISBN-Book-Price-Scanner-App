import 'package:book_store/data/repositories/activity_log_repository.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/category_repository.dart';
import 'package:book_store/data/repositories/sales_repository.dart';
import 'package:book_store/data/repositories/user_repository.dart';
import 'package:book_store/data/services/activity_log_service.dart';
import 'package:book_store/data/services/book_category_service.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/data/services/export_service.dart';
import 'package:book_store/data/services/sales_service.dart';
import 'package:book_store/data/services/user_preferences_service.dart';
import 'package:book_store/domain/models/book.dart';
import 'package:book_store/domain/models/sale_record.dart';
import 'package:book_store/main.dart';
import 'package:book_store/ui/core/app_theme.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_detail_view_model.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:book_store/ui/features/book_scanner/views/book_detail_view.dart';
import 'package:book_store/ui/features/book_scanner/views/main_dashboard_view.dart';
import 'package:book_store/ui/features/sales/view_models/todays_sales_view_model.dart';
import 'package:book_store/ui/features/stock/view_models/stock_inventory_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/test_book_fixtures.dart';

void main() {
  ({
    BookRepository bookRepo,
    CategoryRepository categoryRepo,
    BookScannerViewModel scannerVm,
    StockInventoryViewModel stockVm,
    TodaysSalesViewModel salesVm,
    ActivityLogRepository logRepo,
    FakeExportService exportService,
    InMemorySalesService salesService,
  })
  createDependencies() {
    final bookRepo = BookRepository(
      inventoryService: LocalBookInventoryService(seedBooks: bookCatalogSeed),
    );
    final categoryRepo = CategoryRepository(
      categoryService: InMemoryCategoryService(),
    );
    final salesService = InMemorySalesService();
    final salesRepo = SalesRepository(
      salesService: salesService,
      bookRepository: bookRepo,
    );
    final exportService = FakeExportService();
    final logRepo = ActivityLogRepository(
      logService: InMemoryActivityLogService(),
    );
    return (
      bookRepo: bookRepo,
      categoryRepo: categoryRepo,
      scannerVm: BookScannerViewModel(bookRepository: bookRepo),
      stockVm: StockInventoryViewModel(
        bookRepository: bookRepo,
        categoryRepository: categoryRepo,
      ),
      salesVm: TodaysSalesViewModel(
        salesRepository: salesRepo,
        exportService: exportService,
      ),
      logRepo: logRepo,
      exportService: exportService,
      salesService: salesService,
    );
  }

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

  testWidgets(
    'First launch follows Splash -> Name Login -> Loading -> 3-tab Dashboard, '
    'Update Name dialog never crashes (BUG-015), and scan card stays anchored (BUG-014)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final deps = createDependencies();
      final userRepository = UserRepository(
        preferencesService: InMemoryUserPreferencesService(),
      );

      await tester.pumpWidget(
        BookStoreApp(
          scannerViewModel: deps.scannerVm,
          stockViewModel: deps.stockVm,
          todaysSalesViewModel: deps.salesVm,
          activityLogRepository: deps.logRepo,
          exportService: deps.exportService,
          userRepository: userRepository,
          enforceOrientationPolicy: false,
          splashDuration: const Duration(milliseconds: 300),
          loadingDuration: const Duration(milliseconds: 400),
          cameraPreviewBuilder: (context, onBarcodeDetected) {
            return Center(
              child: ElevatedButton(
                key: const Key('simulate_scan_button'),
                onPressed: () => onBarcodeDetected('9780143461159'),
                child: const Text('Simulate Scan'),
              ),
            );
          },
        ),
      );

      // 1. Splash screen
      expect(find.text('Book Store'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pumpAndSettle();

      // 2. Name login screen
      await expectAccessibilityGuidelines(tester);
      await tester.enterText(
        find.byKey(const Key('name_input_field')),
        'Sayan',
      );
      await tester.tap(find.byKey(const Key('name_continue_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // 3. Loading splash screen with orbital loader & status badge
      expect(find.text('Welcome, Sayan'), findsOneWidget);
      expect(find.text('Starting ISBN barcode scanner...'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      // 4. Minimal Dashboard: Search + Scanner only (no Stock List dump), 3 tabs
      expect(find.byKey(const Key('dashboard_search_bar')), findsOneWidget);
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);
      expect(find.text('Stock List (54)'), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Stock'), findsOneWidget);
      expect(find.text('Sales'), findsOneWidget);
      expect(find.byIcon(Icons.dashboard_rounded), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      // BUG-015 regression: Open Drawer -> Update Name -> Save, Cancel, and X close cleanly
      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit_name_trigger')));
      await tester.pumpAndSettle();

      expect(find.text('Update Name'), findsOneWidget);
      expect(
        find.text('Change the name associated with your account.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('edit_name_close_button')), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      await tester.enterText(
        find.byKey(const Key('edit_name_dialog_input')),
        'Ananya Sen',
      );
      await tester.tap(find.byKey(const Key('edit_name_save_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await userRepository.getSavedUserName(), 'Ananya Sen');

      // Reopen dialog and Cancel cleanly without controller disposal crash
      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit_name_trigger')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit_name_cancel_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Reopen dialog and dismiss with top-right X button cleanly
      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit_name_trigger')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit_name_close_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final scannerTopBefore = tester
          .getTopLeft(find.byKey(const Key('scanner_section')))
          .dy;

      // Scan ISBN 9780143461159
      await tester.tap(find.byKey(const Key('simulate_scan_button')));
      await tester.pumpAndSettle();

      // BUG-014: Scanner anchored; no search clear X
      final scannerTopAfter = tester
          .getTopLeft(find.byKey(const Key('scanner_section')))
          .dy;
      expect(scannerTopAfter, scannerTopBefore);
      expect(find.byKey(const Key('clear_search_button')), findsNothing);
      expect(
        find.byKey(const Key('dismiss_quick_card_button')),
        findsOneWidget,
      );

      // Minimal QuickBookCard
      expect(find.text('The Housemaid (No. 1)'), findsOneWidget);
      expect(find.text('Freida McFadden'), findsOneWidget);
      expect(find.text('₹499'), findsOneWidget);

      // Verify + Stock +1 is completely removed
      await tester.tap(find.byKey(const Key('book_checkbox_9780143461159')));
      await tester.pumpAndSettle();
      expect(find.text('Stock +1'), findsNothing);
      expect(find.byKey(const Key('action_sell_selected')), findsOneWidget);

      // Mark Sold -> Switch to Sales tab -> Test Revert Confirmation Popup
      await tester.tap(find.byKey(const Key('action_sell_selected')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('todays_sales_list')), findsOneWidget);

      // Tap Revert -> verify redesigned modal copy, Qty pill, a11y, Cancel, and X dismiss
      await tester.tap(find.byIcon(Icons.undo_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Revert Sale?'), findsOneWidget);
      expect(
        find.text('Are you sure you want to revert this sale?'),
        findsOneWidget,
      );
      expect(find.text('Qty: 1'), findsOneWidget);
      expect(find.text('will be restored to stock.'), findsOneWidget);
      expect(find.byKey(const Key('revert_sale_close_button')), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      await tester.tap(find.byKey(const Key('cancel_revert_button')));
      await tester.pumpAndSettle();
      expect(deps.salesVm.sales, hasLength(1));

      // Tap Revert -> top-right X button also cancels safely
      await tester.tap(find.byIcon(Icons.undo_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('revert_sale_close_button')));
      await tester.pumpAndSettle();
      expect(deps.salesVm.sales, hasLength(1));

      // Tap Revert -> Confirm Revert restores stock
      await tester.tap(find.byIcon(Icons.undo_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_revert_button')));
      await tester.pumpAndSettle();
      expect(deps.salesVm.sales, isEmpty);
      expect(
        (await deps.bookRepo.getBookByIsbn('9780143461159'))!.availableQuantity,
        3,
      );
    },
  );

  testWidgets(
    'Out-of-stock books appear in RED text (Req #9), Clear search unfocuses cleanly (BUG-017), '
    'and Stock tab displays full searchable inventory (Req #3)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final deps = createDependencies();

      // Seed The Housemaid (No. 1) as sold out so it's out of stock (0 left)
      final housemaid = await deps.bookRepo.getBookByIsbn('9780143461159');
      await deps.salesVm.recordSalesForBooks([housemaid!]);
      await deps.salesVm.recordSalesForBooks([housemaid]);
      await deps.salesVm.recordSalesForBooks([housemaid]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MainDashboardView(
            viewModel: deps.scannerVm,
            stockViewModel: deps.stockVm,
            salesViewModel: deps.salesVm,
            activityLogRepository: deps.logRepo,
            exportService: deps.exportService,
            userName: 'Sayan',
            cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Search for out-of-stock book on Dashboard
      final searchFieldFinder = find.byKey(const Key('dashboard_search_input'));
      await tester.tap(searchFieldFinder);
      await tester.pump();
      await tester.enterText(searchFieldFinder, 'Housemaid');
      await tester.pumpAndSettle();

      // BUG-017: Scanner collapses during search on mobile portrait
      expect(find.byKey(const Key('scanner_section')), findsNothing);

      // Out-of-stock title renders in RED and shows unavailable banner
      final outOfStockTitle = tester.widget<Text>(
        find.text('The Housemaid (No. 1)'),
      );
      expect(outOfStockTitle.style?.color, AppTheme.dangerRed);
      expect(find.text('Unavailable • Out of stock'), findsOneWidget);

      // BUG-017: Clear search releases focus cleanly and restores scanner
      await tester.tap(find.byKey(const Key('clear_search_button')));
      await tester.pumpAndSettle();

      final editable = tester.widget<EditableText>(
        find.descendant(
          of: searchFieldFinder,
          matching: find.byType(EditableText),
        ),
      );
      expect(editable.focusNode.hasFocus, isFalse);
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);

      // Switch to dedicated Stock tab (Tab 1)
      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('stock_inventory_list')), findsOneWidget);
      expect(find.byKey(const Key('stock_search_input')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('stock_search_input')),
        'Housemaid',
      );
      await tester.pumpAndSettle();

      final stockOutTitle = tester.widget<Text>(
        find.text('The Housemaid (No. 1)'),
      );
      expect(stockOutTitle.style?.color, AppTheme.dangerRed);

      // Fixed Scan icon in header jumps back to Dashboard & activates scanner
      await tester.tap(find.byKey(const Key('appbar_scanner_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);
    },
  );

  testWidgets(
    'Sales Analytics renders Wave Chart, Insights, PDF-only export, and Drawer Activity Logs exports PDF/TXT/Excel',
    (WidgetTester tester) async {
      final deps = createDependencies();
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await deps.salesService.saveSalesForDate(yesterday, [
        SaleRecord(
          id: 'prev_1',
          catalogKey: '9780143461159',
          isbn: '9780143461159',
          title: 'The Housemaid (No. 1)',
          author: 'Freida McFadden',
          unitMrp: 499,
          quantity: 2,
          soldAt: DateTime(yesterday.year, yesterday.month, yesterday.day, 18),
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MainDashboardView(
            viewModel: deps.scannerVm,
            stockViewModel: deps.stockVm,
            salesViewModel: deps.salesVm,
            activityLogRepository: deps.logRepo,
            exportService: deps.exportService,
            userName: 'Sayan',
            cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Sales tab -> select All Time
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sales_scope_all')));
      await tester.pumpAndSettle();
      await expectAccessibilityGuidelines(tester);

      final salesScrollable = find.descendant(
        of: find.byKey(const Key('todays_sales_list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Advanced Sales Insights'),
        180,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();

      expect(find.text('Advanced Sales Insights'), findsOneWidget);
      expect(find.text('Most Frequently Sold'), findsOneWidget);
      expect(find.text('Peak Sales Day'), findsOneWidget);
      expect(find.text('Peak Sales Hour'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('sales_wave_chart')),
        180,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sales_wave_chart')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('export_sales_pdf_button')),
        -220,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();

      // Sales exports PDF only
      expect(find.byKey(const Key('export_sales_pdf_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_sales_pdf_button')));
      await tester.pumpAndSettle();
      expect(deps.exportService.lastFormat, ExportFormat.pdf);

      // Open Hamburger Drawer -> Activity Logs -> export PDF, TXT, Excel
      await tester.tap(find.byKey(const Key('drawer_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drawer_activity_logs_item')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('activity_logs_list')), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      await tester.tap(find.byKey(const Key('quick_export_pdf_button')));
      await tester.pumpAndSettle();
      expect(deps.exportService.lastFormat, ExportFormat.pdf);

      await tester.tap(find.byKey(const Key('quick_export_txt_button')));
      await tester.pumpAndSettle();
      expect(deps.exportService.lastFormat, ExportFormat.txt);

      await tester.tap(find.byKey(const Key('quick_export_excel_button')));
      await tester.pumpAndSettle();
      expect(deps.exportService.lastFormat, ExportFormat.excel);

      // Date/Time filter strip renders cleanly
      expect(find.byKey(const Key('logs_filter_today_chip')), findsOneWidget);
      expect(
        find.byKey(const Key('logs_filter_from_date_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('logs_filter_to_date_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('logs_filter_from_time_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('logs_filter_to_time_button')),
        findsOneWidget,
      );

      // Delete confirmation popup ("Are you sure...") & audit logging of deletion
      await tester.tap(find.byKey(const Key('logs_filter_today_chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('activity_logs_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Delete Logs?'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to permanently delete the selected activity logs?',
        ),
        findsOneWidget,
      );
      expect(
        find.text('This deletion will be recorded in Activity Logs.'),
        findsOneWidget,
      );
      await expectAccessibilityGuidelines(tester);

      // Cancel preserves existing logs
      await tester.ensureVisible(
        find.byKey(const Key('cancel_delete_logs_button')),
      );
      await tester.tap(find.byKey(const Key('cancel_delete_logs_button')));
      await tester.pumpAndSettle();

      // Confirm Delete removes matching logs and logs the deletion action itself
      await tester.tap(find.byKey(const Key('activity_logs_delete_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('confirm_delete_logs_button')),
      );
      await tester.tap(find.byKey(const Key('confirm_delete_logs_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Deleted '), findsWidgets);
    },
  );

  testWidgets(
    'Tablet landscape (>=600dp) renders side-by-side responsive layout and 2.0x text scaling passes a11y',
    (WidgetTester tester) async {
      final deps = createDependencies();

      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 2.0; // 800 x 500 dp tablet
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 500),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: MainDashboardView(
              viewModel: deps.scannerVm,
              stockViewModel: deps.stockVm,
              salesViewModel: deps.salesVm,
              activityLogRepository: deps.logRepo,
              exportService: deps.exportService,
              userName: 'Sayan',
              cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      // Verify BookDetailView out-of-stock red state & 2.0x text scaling
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: BookDetailView(
              viewModel: BookDetailViewModel(
                book: const Book(
                  isbn: '9780857197689',
                  title: 'The Psychology of Money',
                  author: 'Morgan Housel',
                  initialQuantity: 45,
                  availableQuantity: 0,
                  originalMrp: 499,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final detailTitle = tester.widget<Text>(
        find.text('The Psychology of Money'),
      );
      expect(detailTitle.style?.color, AppTheme.dangerRed);
      expect(
        find.text(
          'This book is unavailable because its stock has been exhausted.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'App enforces portrait lock on mobile (<600dp), allows rotation on tablet (>=600dp), '
    'and ignores non-settings AppLifecycleState.resumed for camera retry (BUG-018)',
    (WidgetTester tester) async {
      final recordedOrientations = <List<String>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'SystemChrome.setPreferredOrientations') {
            recordedOrientations.add(
              List<String>.from(methodCall.arguments as List),
            );
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Mobile size (<600dp shortestSide)
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;

      final deps = createDependencies();
      final userRepository = UserRepository(
        preferencesService: InMemoryUserPreferencesService(
          initialUserName: 'Sayan',
        ),
      );

      await tester.pumpWidget(
        BookStoreApp(
          scannerViewModel: deps.scannerVm,
          stockViewModel: deps.stockVm,
          todaysSalesViewModel: deps.salesVm,
          activityLogRepository: deps.logRepo,
          exportService: deps.exportService,
          userRepository: userRepository,
          enforceOrientationPolicy: true,
          splashDuration: const Duration(milliseconds: 50),
          loadingDuration: const Duration(milliseconds: 50),
          cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(recordedOrientations.last, ['DeviceOrientation.portraitUp']);

      // Resize display to Tablet (>=600dp shortestSide) -> portrait + landscape allowed
      tester.view.physicalSize = const Size(800, 1200);
      await tester.pumpAndSettle();

      expect(
        recordedOrientations.last,
        containsAll([
          'DeviceOrientation.portraitUp',
          'DeviceOrientation.portraitDown',
          'DeviceOrientation.landscapeLeft',
          'DeviceOrientation.landscapeRight',
        ]),
      );

      // BUG-018: Normal resume (e.g. dismissing permission dialog) does NOT auto-retry camera
      final initialRetryLogs = (await deps.logRepo.getAllLogs())
          .where((l) => l.action == 'Retried camera access')
          .length;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      final afterRetryLogs = (await deps.logRepo.getAllLogs())
          .where((l) => l.action == 'Retried camera access')
          .length;
      expect(afterRetryLogs, initialRetryLogs);
    },
  );

  testWidgets(
    'Sales & Analytics supports custom date range, non-duplicate breakdown + See More screen, Bill Pad + price editing (249 -> 200), and market chart scrubbing',
    (WidgetTester tester) async {
      final now = DateTime.now();
      final deps = createDependencies();

      // Seed 4 historical sales so >3 entries trigger "See More"
      for (var i = 0; i < 4; i++) {
        final dt = now.subtract(Duration(days: i));
        await deps.salesService.saveSalesForDate(dt, [
          SaleRecord(
            id: 'sale_$i',
            catalogKey: '9780143461159',
            isbn: '9780143461159',
            title: i == 0 ? 'Bargain Title' : 'History Book $i',
            author: 'Author $i',
            unitMrp: 499,
            unitSellingPrice: 249,
            catalogSellingPrice: 249,
            unitBuyingPrice: 85,
            unitMinSellingPrice: 100,
            quantity: 1,
            soldAt: dt,
          ),
        ]);
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MainDashboardView(
            viewModel: deps.scannerVm,
            stockViewModel: deps.stockVm,
            salesViewModel: deps.salesVm,
            activityLogRepository: deps.logRepo,
            exportService: deps.exportService,
            userName: 'Sayan',
            cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sales_scope_all')));
      await tester.pumpAndSettle();

      // Unified non-duplicate breakdown shows preview (3 cards) + "See More" button
      expect(
        find.byKey(const Key('sales_breakdown_mode_toggle')),
        findsOneWidget,
      );
      expect(find.text('Sold Bills (4)'), findsOneWidget);
      expect(find.text('History Book 3'), findsNothing);
      await expectAccessibilityGuidelines(tester);

      final salesScrollable = find.descendant(
        of: find.byKey(const Key('todays_sales_list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('sales_see_more_button')),
        140,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sales_see_more_button')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('bill_pad_sale_0')),
        -140,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();

      // Edit selling price via Bill Pad: ₹249 -> ₹200 updates Bill Pad, Revenue, & logs
      await tester.tap(find.byKey(const Key('bill_pad_sale_0')));
      await tester.pumpAndSettle();
      expect(find.text('₹249'), findsWidgets);
      await expectAccessibilityGuidelines(tester);

      await tester.tap(find.byKey(const Key('bill_pad_edit_price_button')));
      await tester.pumpAndSettle();
      await expectAccessibilityGuidelines(tester);

      await tester.enterText(
        find.byKey(const Key('edit_sale_price_input')),
        '200',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('edit_sale_live_total')), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_edit_sale_price_button')));
      await tester.pumpAndSettle();

      // Open Bill Pad reflects updated ₹200 immediately
      expect(find.text('₹200'), findsWidgets);
      await tester.tap(find.byKey(const Key('close_bill_pad_button')));
      await tester.pumpAndSettle();

      // Total All-Time Revenue reflects 200 + 249*3 = 947
      await tester.scrollUntilVisible(
        find.byKey(const Key('todays_sales_total_revenue')),
        -180,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('todays_sales_total_revenue')))
            .data,
        '₹947',
      );

      // Tapping "See More" pushes dedicated full-screen AllSalesEntriesView
      await tester.scrollUntilVisible(
        find.byKey(const Key('sales_see_more_button')),
        140,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sales_see_more_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('all_sales_full_list')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('all_sales_search_input')),
        'History Book 3',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('all_sales_full_list')),
          matching: find.text('History Book 3'),
        ),
        findsOneWidget,
      );
      await expectAccessibilityGuidelines(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Custom date range filter & Stock-Market Chart interaction
      final rangeStart = now.subtract(const Duration(days: 1));
      deps.salesVm.selectDateRange(rangeStart, now);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('todays_sales_total_revenue')),
        -180,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('todays_sales_total_revenue')))
            .data,
        '₹449',
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('market_chart_metric_toggle')),
        180,
        scrollable: salesScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('market_chart_metric_toggle')),
          matching: find.text('Volume'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sales_wave_chart')));
      await tester.pumpAndSettle();
      await expectAccessibilityGuidelines(tester);
    },
  );
}
