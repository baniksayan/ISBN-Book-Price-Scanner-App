import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/app_theme.dart';
import '../../../../domain/models/book.dart';
import '../view_models/book_detail_view_model.dart';
import '../view_models/book_scanner_view_model.dart';
import 'book_detail_view.dart';
import 'widgets/quick_book_card.dart';
import 'widgets/scanner_overlay.dart';

/// Signature for building a custom camera preview widget (useful in widget tests).
typedef CameraPreviewBuilder = Widget Function(
  BuildContext context,
  void Function(String rawBarcode) onBarcodeDetected,
);

/// Minimal initial screen for scanning a book's ISBN barcode and seeing its
/// name, author, and original MRP at a glance.
class BookScannerView extends StatefulWidget {
  /// Creates a [BookScannerView] bound to [viewModel].
  const BookScannerView({
    super.key,
    required this.viewModel,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel viewModel;
  final CameraPreviewBuilder? cameraPreviewBuilder;

  @override
  State<BookScannerView> createState() => _BookScannerViewState();
}

class _BookScannerViewState extends State<BookScannerView> {
  MobileScannerController? _scannerController;
  final TextEditingController _isbnController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.cameraPreviewBuilder == null) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 500,
        formats: const [
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
        ],
      );
    }
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _isbnController.dispose();
    super.dispose();
  }

  Future<void> _onToggleTorch() async {
    widget.viewModel.toggleTorch();
    await _scannerController?.toggleTorch();
  }

  void _openBookDetails(Book book) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            BookDetailView(viewModel: BookDetailViewModel(book: book)),
      ),
    );
  }

  void _submitManualIsbn() {
    FocusScope.of(context).unfocus();
    widget.viewModel.lookupIsbn(_isbnController.text);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              _buildCameraPreview(vm),
              const ScannerOverlay(),
              SafeArea(
                child: Column(
                  children: [
                    _TopControlsBar(
                      isTorchOn: vm.isTorchOn,
                      isManualEntryVisible: vm.isManualEntryVisible,
                      onToggleTorch: _onToggleTorch,
                      onToggleManualEntry: vm.toggleManualEntry,
                    ),
                    if (vm.isManualEntryVisible)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _ManualIsbnBar(
                          controller: _isbnController,
                          onSubmit: _submitManualIsbn,
                        ),
                      ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      child: _buildBottomPanel(context, vm),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCameraPreview(BookScannerViewModel vm) {
    final customBuilder = widget.cameraPreviewBuilder;
    if (customBuilder != null) {
      return customBuilder(context, vm.onBarcodeDetected);
    }

    return MobileScanner(
      controller: _scannerController,
      onDetect: (capture) {
        for (final barcode in capture.barcodes) {
          final rawValue = barcode.rawValue;
          if (rawValue != null && rawValue.isNotEmpty) {
            vm.onBarcodeDetected(rawValue);
            break;
          }
        }
      },
      errorBuilder: (context, error) {
        return ColoredBox(
          color: const Color(0xFF141618),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Camera unavailable (${error.errorCode.name}).\nUse the keypad icon above to enter an ISBN.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Colors.white70),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomPanel(BuildContext context, BookScannerViewModel vm) {
    switch (vm.status) {
      case BookScannerStatus.idle:
        return Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Point camera at book ISBN barcode',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w500),
            ),
          ),
        );

      case BookScannerStatus.loading:
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 14),
                Text(
                  'Looking up book...',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );

      case BookScannerStatus.found:
        final book = vm.scannedBook;
        if (book == null) return const SizedBox.shrink();
        return QuickBookCard(
          title: book.title,
          author: book.author,
          originalMrp: vm.formattedOriginalMrp,
          onTap: () => _openBookDetails(book),
          onDismiss: vm.clearScan,
        );

      case BookScannerStatus.notFound:
      case BookScannerStatus.error:
        return Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppTheme.dangerRed,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    vm.errorMessage ?? 'Book not found.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTheme.inkPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: vm.clearScan,
                  child: const Text('Scan Again'),
                ),
              ],
            ),
          ),
        );
    }
  }
}

class _TopControlsBar extends StatelessWidget {
  const _TopControlsBar({
    required this.isTorchOn,
    required this.isManualEntryVisible,
    required this.onToggleTorch,
    required this.onToggleManualEntry,
  });

  final bool isTorchOn;
  final bool isManualEntryVisible;
  final VoidCallback onToggleTorch;
  final VoidCallback onToggleManualEntry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Book Price Check',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          const Spacer(),
          _CircleIconButton(
            key: const Key('manual_isbn_toggle_button'),
            icon: isManualEntryVisible
                ? Icons.keyboard_hide_rounded
                : Icons.dialpad_rounded,
            tooltip: 'Enter ISBN manually',
            onPressed: onToggleManualEntry,
          ),
          const SizedBox(width: 10),
          _CircleIconButton(
            key: const Key('torch_toggle_button'),
            icon: isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            tooltip: 'Toggle flash',
            onPressed: onToggleTorch,
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class _ManualIsbnBar extends StatelessWidget {
  const _ManualIsbnBar({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardWhite,
      borderRadius: BorderRadius.circular(16),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('manual_isbn_input'),
                controller: controller,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => onSubmit(),
                decoration: const InputDecoration(
                  hintText: 'Enter ISBN (e.g. 9780143461159)',
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            FilledButton(
              key: const Key('manual_isbn_search_button'),
              onPressed: onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accentTeal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text('Find'),
            ),
          ],
        ),
      ),
    );
  }
}
