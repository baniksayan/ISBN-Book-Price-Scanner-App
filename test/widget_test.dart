import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/sales_repository.dart';
import 'package:book_store/data/repositories/user_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/data/services/sales_service.dart';
import 'package:book_store/data/services/user_preferences_service.dart';
import 'package:book_store/domain/models/book.dart';
import 'package:book_store/main.dart';
import 'package:book_store/ui/core/app_theme.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_detail_view_model.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:book_store/ui/features/book_scanner/views/book_detail_view.dart';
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
    'First launch follows Splash -> Name Login -> Loading -> Main Dashboard, '
    'keeps scanner anchored on scan, and omits Catalog section from Book Details',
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
      await expectAccessibilityGuidelines(tester);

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
      expect(find.text('Align ISBN barcode'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      final scannerTopBefore = tester
          .getTopLeft(find.byKey(const Key('scanner_section')))
          .dy;

      // Simulate scanning ISBN 9780143461159
      await tester.tap(find.byKey(const Key('simulate_scan_button')));
      await tester.pumpAndSettle();

      // BUG-014: Scanner does not jump downward on scan, and no redundant clear icons
      final scannerTopAfter = tester
          .getTopLeft(find.byKey(const Key('scanner_section')))
          .dy;
      expect(scannerTopAfter, scannerTopBefore);
      expect(find.byKey(const Key('clear_search_button')), findsNothing);
      expect(find.byKey(const Key('appbar_scanner_button')), findsNothing);
      expect(
        find.byKey(const Key('dismiss_quick_card_button')),
        findsOneWidget,
      );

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
      await expectAccessibilityGuidelines(tester);

      // Catalog section and Catalog # must be removed
      expect(find.text('Catalog Info'), findsNothing);
      expect(find.text('Catalog #2'), findsNothing);
    },
  );

  testWidgets('Live search updates while typing, does not refocus on return, '
      'and ErrorBanner Clear releases focus (BUG-013)', (
    WidgetTester tester,
  ) async {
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

    expect(find.text('Find'), findsNothing);
    expect(find.byKey(const Key('appbar_scanner_button')), findsNothing);

    final searchFieldFinder = find.byKey(const Key('dashboard_search_input'));
    await tester.tap(searchFieldFinder);
    await tester.pump();
    await tester.enterText(searchFieldFinder, 'Alchemist');
    await tester.pumpAndSettle();

    expect(find.text('The Alchemist'), findsOneWidget);
    expect(find.text('Paulo Coelho'), findsOneWidget);
    expect(find.text('₹425'), findsOneWidget);
    expect(find.byKey(const Key('appbar_scanner_button')), findsOneWidget);

    // Open book details while search field was focused
    await tester.tap(find.byKey(const Key('quick_book_card')));
    await tester.pumpAndSettle();
    expect(find.text('Book Details'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.descendant(
        of: searchFieldFinder,
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isFalse);

    // Tap top-right AppBar scanner icon
    await tester.tap(find.byKey(const Key('appbar_scanner_button')));
    await tester.pumpAndSettle();
    expect(deps.scannerVm.status.name, 'idle');
    expect(find.byKey(const Key('appbar_scanner_button')), findsNothing);

    // Whitespace-only submit clears spaces and displays hint
    await tester.tap(searchFieldFinder);
    await tester.pump();
    await tester.enterText(searchFieldFinder, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
      find.text('Enter an ISBN, book title, or author name to search.'),
      findsOneWidget,
    );

    // Clearing ErrorBanner releases focus and hides AppBar scanner icon
    await tester.tap(find.byKey(const Key('error_banner_clear_button')));
    await tester.pumpAndSettle();
    expect(editable.focusNode.hasFocus, isFalse);
    expect(find.byKey(const Key('appbar_scanner_button')), findsNothing);
  });

  testWidgets(
    'Multi-select at 2.0x font scale has zero overflow (BUG-001), prunes hidden selections (BUG-009), '
    'and meets all accessibility guidelines (BUG-011)',
    (WidgetTester tester) async {
      final deps = createDependencies();

      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.875; // 384dp width
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(384, 853),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: MainDashboardView(
              viewModel: deps.scannerVm,
              salesViewModel: deps.salesVm,
              userName: 'Sayan',
              userRepository: UserRepository(
                preferencesService: InMemoryUserPreferencesService(
                  initialUserName: 'Sayan',
                ),
              ),
              cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify edit name target >= 48x48dp
      final editNameSize = tester.getSize(
        find.byKey(const Key('edit_name_trigger')),
      );
      expect(editNameSize.width, greaterThanOrEqualTo(48));
      expect(editNameSize.height, greaterThanOrEqualTo(48));

      // Verify checkbox has descriptive Semantics label
      final checkboxFinder = find.byKey(
        const Key('book_checkbox_9781398518209'),
      );
      final semanticsNode = tester.getSemantics(checkboxFinder);
      expect(semanticsNode.label, contains('It Starts with Us'));

      // Select book at 2.0x font scale — zero RenderFlex overflow
      await tester.ensureVisible(checkboxFinder);
      await tester.tap(checkboxFinder);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('selection_action_bar')), findsOneWidget);
      expect(find.byKey(const Key('action_sell_selected')), findsOneWidget);
      expect(find.byKey(const Key('action_clear_selection')), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      // BUG-009: Filtering to 'Alchemist' clears off-screen 'It Starts with Us' selection
      await tester.enterText(
        find.byKey(const Key('dashboard_search_input')),
        'Alchemist',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('selection_action_bar')), findsNothing);
    },
  );

  testWidgets(
    'Landscape orientation protects controls with SafeArea and keeps Stock List visible (BUG-002), '
    'Today\'s Sales passes a11y guidelines at 2.0x scale (BUG-008), and BookDetails handles 2.0x scale',
    (WidgetTester tester) async {
      final deps = createDependencies();

      tester.view.physicalSize = const Size(1600, 720);
      tester.view.devicePixelRatio = 1.875;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(853, 384),
            padding: EdgeInsets.only(right: 48), // Android 3-button nav bar
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: MainDashboardView(
              viewModel: deps.scannerVm,
              salesViewModel: deps.salesVm,
              userName: 'Sayan',
              cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In landscape, both Scanner and Stock List are simultaneously visible
      expect(find.byKey(const Key('scanner_section')), findsOneWidget);
      expect(find.text('Stock List (54)'), findsOneWidget);

      // Right-edge MRP card stays left of the 48dp right navigation bar inset
      final cardRight = tester
          .getTopRight(find.byKey(const Key('quick_book_card')))
          .dx;
      expect(cardRight, lessThanOrEqualTo(853 - 48));

      // Search Ikigai (unverified MRP) and Mark Sold
      await tester.enterText(
        find.byKey(const Key('dashboard_search_input')),
        'Ikigai',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('book_checkbox_18:ikigai')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('action_sell_selected')));
      await tester.pumpAndSettle();

      // Swipe horizontally to Today's Sales tab
      await tester.fling(
        find.byKey(const Key('dashboard_page_view')),
        const Offset(-450, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('todays_sales_list')), findsOneWidget);
      expect(
        find.byKey(const Key('todays_sales_unverified_note')),
        findsOneWidget,
      );
      expect(find.text('Excludes 1 unverified MRP item'), findsOneWidget);
      expect(find.text('Qty 1'), findsOneWidget);
      await expectAccessibilityGuidelines(tester);

      // Verify BookDetailView renders cleanly at 2.0x text scale with discounted price
      tester.view.physicalSize = const Size(720, 1600);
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
                  isbn: '9780143461159',
                  isbn10: '014346115X',
                  title: 'The Housemaid (No. 1)',
                  author: 'Freida McFadden',
                  initialQuantity: 40,
                  availableQuantity: 14,
                  originalMrp: 499,
                  discountedPrice: 374,
                  maxDiscountPercent: 30,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectAccessibilityGuidelines(tester);
    },
  );
}
