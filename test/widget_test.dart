import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/services/book_inventory_service.dart';
import 'package:book_store/main.dart';
import 'package:book_store/ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BookScannerViewModel createViewModel() {
    final repository = BookRepository(
      inventoryService: LocalBookInventoryService(),
    );
    return BookScannerViewModel(bookRepository: repository);
  }

  testWidgets(
    'Initial scan screen shows only Book Name, Author, and Original MRP; '
    'tapping card opens full details',
    (WidgetTester tester) async {
      final viewModel = createViewModel();

      await tester.pumpWidget(
        BookStoreApp(
          scannerViewModel: viewModel,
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

      // Initial idle prompt
      expect(find.text('Point camera at book ISBN barcode'), findsOneWidget);

      // Simulate scanning ISBN 9780143461159
      await tester.tap(find.byKey(const Key('simulate_scan_button')));
      await tester.pumpAndSettle();

      // Verify ONLY Book Name, Author, and Original MRP are visible at a glance
      expect(find.text('The Housemaid'), findsOneWidget);
      expect(find.text('Freida McFadden'), findsOneWidget);
      expect(find.text('Original MRP'), findsOneWidget);
      expect(find.text('₹499'), findsOneWidget);

      // Verify extra details are NOT displayed on the initial scan screen
      expect(find.text('Discounted Price'), findsNothing);
      expect(find.text('₹374'), findsNothing);
      expect(find.text('Maximum Discount'), findsNothing);
      expect(find.text('30%'), findsNothing);
      expect(find.text('Remaining Available Quantity'), findsNothing);
      expect(find.text('Total Initial Quantity'), findsNothing);
      expect(find.text('14'), findsNothing);
      expect(find.text('40'), findsNothing);

      // Tap the book card to open the detail screen
      await tester.tap(find.byKey(const Key('quick_book_card')));
      await tester.pumpAndSettle();

      // Verify all details are shown on the BookDetailView
      expect(find.text('Book Details'), findsOneWidget);
      expect(find.text('The Housemaid'), findsOneWidget);
      expect(find.text('by Freida McFadden'), findsOneWidget);
      expect(find.text('ISBN 9780143461159'), findsOneWidget);
      expect(find.text('Original MRP'), findsOneWidget);
      expect(find.text('₹499'), findsOneWidget);
      expect(find.text('Discounted Price'), findsOneWidget);
      expect(find.text('₹374'), findsOneWidget);
      expect(find.text('Maximum Discount'), findsOneWidget);
      expect(find.text('30%'), findsOneWidget);
      expect(find.text('Total Initial Quantity'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('Remaining Available Quantity'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
    },
  );

  testWidgets('Manual ISBN entry looks up book and shows minimal card', (
    WidgetTester tester,
  ) async {
    final viewModel = createViewModel();

    await tester.pumpWidget(
      BookStoreApp(
        scannerViewModel: viewModel,
        cameraPreviewBuilder: (context, _) => const SizedBox.expand(),
      ),
    );

    // Open manual ISBN input bar
    await tester.tap(find.byKey(const Key('manual_isbn_toggle_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('manual_isbn_input')),
      '9781847941831',
    );
    await tester.tap(find.byKey(const Key('manual_isbn_search_button')));
    await tester.pumpAndSettle();

    expect(find.text('Atomic Habits'), findsOneWidget);
    expect(find.text('James Clear'), findsOneWidget);
    expect(find.text('₹799'), findsOneWidget);
    expect(find.text('₹559'), findsNothing);
  });
}
