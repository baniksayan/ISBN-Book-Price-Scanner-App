import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/sales_repository.dart';
import 'package:book_store/data/repositories/user_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/data/services/sales_service.dart';
import 'package:book_store/data/services/user_preferences_service.dart';
import 'package:book_store/main.dart';
import 'package:book_store/ui/core/app_theme.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:book_store/ui/features/book_scanner/views/main_dashboard_view.dart';
import 'package:book_store/ui/features/sales/view_models/todays_sales_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ({
    BookRepository bookRepo,
    BookScannerViewModel scannerVm,
    TodaysSalesViewModel salesVm,
  })
  createDependencies() {
    final bookRepo = BookRepository(
      inventoryService: LocalBookInventoryService(),
    );
    final salesRepo = SalesRepository(
      salesService: InMemorySalesService(),
      bookRepository: bookRepo,
    );
    return (
      bookRepo: bookRepo,
      scannerVm: BookScannerViewModel(bookRepository: bookRepo),
      salesVm: TodaysSalesViewModel(salesRepository: salesRepo),
    );
  }

  testWidgets(
    'First launch follows Splash -> Name Login -> Loading -> Main Dashboard, '
    'shows minimal scan card, and omits Catalog section from Book Details',
    (WidgetTester tester) async {
      final deps = createDependencies();
      final userRepository = UserRepository(
        preferencesService: InMemoryUserPreferencesService(),
      );

      await tester.pumpWidget(
        BookStoreApp(
          scannerViewModel: deps.scannerVm,
          todaysSalesViewModel: deps.salesVm,
          userRepository: userRepository,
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
      expect(find.text('Instant ISBN Price Check'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 320));
      await tester.pumpAndSettle();

      // 2. Name login screen
      expect(find.text('Welcome to Book Store'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('name_input_field')),
        'Sayan',
      );
      await tester.tap(find.byKey(const Key('name_continue_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // 3. Loading splash screen
      expect(find.text('Welcome, Sayan'), findsOneWidget);
      expect(await userRepository.getSavedUserName(), 'Sayan');

      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      // 4. Main Dashboard
      expect(find.byKey(const Key('dashboard_search_bar')), findsOneWidget);
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);
      expect(find.byKey(const Key('scanner_target_area')), findsOneWidget);
      expect(find.text('Point ISBN barcode inside frame'), findsOneWidget);

      // Simulate scanning ISBN 9780143461159
      await tester.tap(find.byKey(const Key('simulate_scan_button')));
      await tester.pumpAndSettle();

      // Minimal QuickBookCard shows ONLY Book Name, Author, Original MRP
      expect(find.text('The Housemaid (No. 1)'), findsOneWidget);
      expect(find.text('Freida McFadden'), findsOneWidget);
      expect(find.text('Original MRP'), findsOneWidget);
      expect(find.text('₹499'), findsOneWidget);
      expect(find.text('Discounted Price'), findsNothing);
      expect(find.text('Remaining Available Quantity'), findsNothing);

      // Tap card to open BookDetailView
      await tester.tap(find.byKey(const Key('quick_book_card')));
      await tester.pumpAndSettle();

      expect(find.text('Book Details'), findsOneWidget);
      expect(find.text('The Housemaid (No. 1)'), findsOneWidget);
      expect(find.text('by Freida McFadden'), findsOneWidget);
      expect(find.text('ISBN-13 9780143461159'), findsOneWidget);
      expect(find.text('ISBN-10 014346115X'), findsOneWidget);
      expect(find.text('Pricing & Discounts'), findsOneWidget);
      expect(find.text('Inventory'), findsOneWidget);

      // Catalog section and Catalog # must be removed
      expect(find.text('Catalog Info'), findsNothing);
      expect(find.text('Catalog #2'), findsNothing);
    },
  );

  testWidgets(
    'Live search updates while typing without Find button, shows AppBar scanner icon, '
    'and does not refocus search field on return from Book Details',
    (WidgetTester tester) async {
      final deps = createDependencies();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MainDashboardView(
            viewModel: deps.scannerVm,
            salesViewModel: deps.salesVm,
            userName: 'Sayan',
            cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // No Find button exists
      expect(find.text('Find'), findsNothing);
      expect(find.byKey(const Key('appbar_scanner_button')), findsNothing);

      // Tap search field explicitly and type partial book title
      final searchFieldFinder = find.byKey(const Key('dashboard_search_input'));
      await tester.tap(searchFieldFinder);
      await tester.pump();
      await tester.enterText(searchFieldFinder, 'Alchemist');
      await tester.pumpAndSettle();

      // Live result appears automatically without pressing any Find button
      expect(find.text('The Alchemist'), findsOneWidget);
      expect(find.text('Paulo Coelho'), findsOneWidget);
      expect(find.text('₹425'), findsOneWidget);

      // Top-right AppBar scanner button is visible while searching/viewing results
      expect(find.byKey(const Key('appbar_scanner_button')), findsOneWidget);

      // Open book details while search field was focused
      await tester.tap(find.byKey(const Key('quick_book_card')));
      await tester.pumpAndSettle();
      expect(find.text('Book Details'), findsOneWidget);

      // Navigate back to dashboard
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Search field must NOT regain focus automatically
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: searchFieldFinder,
          matching: find.byType(EditableText),
        ),
      );
      expect(editable.focusNode.hasFocus, isFalse);

      // Tapping top-right AppBar scanner icon clears search and activates scanner
      await tester.tap(find.byKey(const Key('appbar_scanner_button')));
      await tester.pumpAndSettle();

      expect(deps.scannerVm.status.name, 'idle');
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);
      expect(find.byKey(const Key('appbar_scanner_button')), findsNothing);

      // Live search also supports ISBN-10 and Author Name
      await tester.enterText(searchFieldFinder, '014346115x');
      await tester.pumpAndSettle();
      expect(find.text('The Housemaid (No. 1)'), findsOneWidget);

      await tester.enterText(searchFieldFinder, 'Freida McFadden');
      await tester.pumpAndSettle();
      expect(find.text('The Housemaid (No. 1)'), findsOneWidget);
      expect(find.text('The Housemaid Is Watching'), findsOneWidget);
    },
  );

  testWidgets(
    'Multi-select checkboxes show bottom action bar, record Today\'s Sales, '
    'and support horizontal swipe & bottom navigation',
    (WidgetTester tester) async {
      final deps = createDependencies();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MainDashboardView(
            viewModel: deps.scannerVm,
            salesViewModel: deps.salesVm,
            userName: 'Sayan',
            cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Bottom action bar hidden until checkboxes are selected
      expect(find.byKey(const Key('selection_action_bar')), findsNothing);

      // Search to bring two books cleanly into view
      await tester.enterText(
        find.byKey(const Key('dashboard_search_input')),
        'Freida McFadden',
      );
      await tester.pumpAndSettle();

      // Select both books via checkboxes
      await tester.tap(find.byKey(const Key('book_checkbox_9780143461159')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('book_checkbox_9781464230837')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('selection_action_bar')), findsOneWidget);
      expect(find.text('2 selected'), findsOneWidget);

      // Mark selected books sold
      await tester.tap(find.byKey(const Key('action_sell_selected')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('selection_action_bar')), findsNothing);

      // Swipe horizontally to Today's Sales tab
      await tester.fling(
        find.byKey(const Key('dashboard_page_view')),
        const Offset(-450, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('todays_sales_list')), findsOneWidget);
      expect(find.text('₹998'), findsOneWidget);
      expect(find.text('The Housemaid (No. 1)'), findsOneWidget);
      expect(find.text('The Housemaid Is Watching'), findsOneWidget);

      // Swipe back to Main Dashboard, then test bottom navigation bar to Today's Sales
      await tester.fling(
        find.byKey(const Key('dashboard_page_view')),
        const Offset(450, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_search_bar')), findsOneWidget);

      await tester.tap(find.text("Today's Sales"));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('todays_sales_list')), findsOneWidget);

      // Switch back via Bottom Navigation Bar
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_search_bar')), findsOneWidget);
    },
  );
}
