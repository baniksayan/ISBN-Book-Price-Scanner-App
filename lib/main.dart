import 'package:flutter/material.dart';

import 'data/repositories/book_repository.dart';
import 'data/services/book_inventory_service.dart';
import 'ui/core/app_theme.dart';
import 'ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'ui/features/book_scanner/views/book_scanner_view.dart';

void main() {
  final inventoryService = LocalBookInventoryService();
  final bookRepository = BookRepository(inventoryService: inventoryService);
  final scannerViewModel = BookScannerViewModel(bookRepository: bookRepository);

  runApp(BookStoreApp(scannerViewModel: scannerViewModel));
}

/// Root widget of the Bookstore ISBN Price Check application.
class BookStoreApp extends StatelessWidget {
  /// Creates a [BookStoreApp].
  const BookStoreApp({
    super.key,
    required this.scannerViewModel,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel scannerViewModel;
  final CameraPreviewBuilder? cameraPreviewBuilder;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Book Price Check',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BookScannerView(
        viewModel: scannerViewModel,
        cameraPreviewBuilder: cameraPreviewBuilder,
      ),
    );
  }
}
