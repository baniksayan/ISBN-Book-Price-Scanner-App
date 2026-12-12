import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../domain/models/book.dart';
import '../../../../domain/models/sale_record.dart';
import '../../../core/app_constants.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../sales/view_models/todays_sales_view_model.dart';
import '../../sales/views/todays_sales_view.dart';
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

/// Main application dashboard combining live ISBN scanning, live manual search,
/// multi-select stock actions, and horizontal navigation to Today's Sales.
class MainDashboardView extends StatefulWidget {
  /// Creates a [MainDashboardView].
  const MainDashboardView({
    super.key,
    required this.viewModel,
    required this.salesViewModel,
    this.userName,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel viewModel;
  final TodaysSalesViewModel salesViewModel;
  final String? userName;
  final CameraPreviewBuilder? cameraPreviewBuilder;

  @override
  State<MainDashboardView> createState() => _MainDashboardViewState();
}

class _MainDashboardViewState extends State<MainDashboardView> {
  MobileScannerController? _scannerController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final PageController _pageController = PageController();
  final ScrollController _dashboardScrollController = ScrollController();

  int _currentPage = 0;
  bool _isSearchFocused = false;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_handleSearchFocusChange);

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

    _initializeDashboardData();
  }

  Future<void> _initializeDashboardData() async {
    await widget.salesViewModel.loadTodaysSales();
    await widget.viewModel.loadStock();
  }

  @override
  void dispose() {
    _searchFocusNode.removeListener(_handleSearchFocusChange);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _pageController.dispose();
    _dashboardScrollController.dispose();
    _scannerController?.dispose();
    super.dispose();
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    setState(() {
      _isSearchFocused = _searchFocusNode.hasFocus;
    });
  }

  void _dismissKeyboard() {
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _onToggleTorch() async {
    widget.viewModel.toggleTorch();
    await _scannerController?.toggleTorch();
  }

  Future<void> _onToggleScannerPaused() async {
    widget.viewModel.toggleScannerPaused();
    if (widget.viewModel.isScannerPaused) {
      await _scannerController?.stop();
    } else {
      await _scannerController?.start();
    }
  }

  Future<void> _activateScanner() async {
    _dismissKeyboard();
    _searchController.clear();
    widget.viewModel.clearScan();

    if (_currentPage != 0) {
      await _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }

    if (widget.viewModel.isScannerPaused) {
      await _onToggleScannerPaused();
    }

    if (_dashboardScrollController.hasClients) {
      await _dashboardScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _openBookDetails(Book book) async {
    // Prevent Flutter from restoring focus to the search field on pop.
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    _searchFocusNode.canRequestFocus = false;

    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              BookDetailView(viewModel: BookDetailViewModel(book: book)),
        ),
      );
    } finally {
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _searchFocusNode.unfocus();
          FocusManager.instance.primaryFocus?.unfocus();
          _searchFocusNode.canRequestFocus = true;
        });
      }
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    if (value.trim().isEmpty) {
      widget.viewModel.clearScan();
    } else {
      widget.viewModel.searchBooks(value);
    }
  }

  void _clearSearchAndResults() {
    _searchController.clear();
    widget.viewModel.clearScan();
    setState(() {});
  }

  Future<void> _onPageChanged(int index) async {
    _dismissKeyboard();
    setState(() => _currentPage = index);

    if (index == 1) {
      await _scannerController?.stop();
    } else if (!widget.viewModel.isScannerPaused) {
      await _scannerController?.start();
    }
  }

  void _switchTab(int index) {
    if (index == _currentPage) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _sellSelectedBooks() async {
    final selected = widget.viewModel.selectedBooks;
    if (selected.isEmpty) return;

    final result = await widget.salesViewModel.recordSalesForBooks(selected);
    await widget.viewModel.refreshAfterStockChange();

    if (!mounted) return;

    final message = result.recordedCount == 0
        ? 'Selected book(s) are currently out of stock.'
        : result.skippedOutOfStockCount > 0
        ? 'Marked ${result.recordedCount} sold (${result.skippedOutOfStockCount} out of stock skipped).'
        : 'Added ${result.recordedCount} book(s) to Today\'s Sales.';

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _restockSelectedBooks() async {
    final selected = widget.viewModel.selectedBooks;
    if (selected.isEmpty) return;

    final count = await widget.salesViewModel.restockBooks(selected);
    await widget.viewModel.refreshAfterStockChange();

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Added +1 stock to $count book(s).')),
      );
  }

  Future<void> _handleUndoSale(SaleRecord record) async {
    await widget.salesViewModel.undoSale(record);
    await widget.viewModel.refreshAfterStockChange();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, widget.salesViewModel]),
      builder: (context, _) {
        final vm = widget.viewModel;
        final salesVm = widget.salesViewModel;
        final showAppBarScannerAction =
            _currentPage == 0 &&
            (_isSearchFocused ||
                _searchController.text.isNotEmpty ||
                vm.status != BookScannerStatus.idle);

        return GestureDetector(
          onTap: _dismissKeyboard,
          behavior: HitTestBehavior.translucent,
          child: Scaffold(
            backgroundColor: AppTheme.surfaceWarm,
            appBar: _buildAppBar(showAppBarScannerAction),
            body: PageView(
              key: const Key('dashboard_page_view'),
              controller: _pageController,
              onPageChanged: _onPageChanged,
              children: [
                _buildDashboardTab(context, vm),
                TodaysSalesView(
                  viewModel: salesVm,
                  onUndoSale: _handleUndoSale,
                ),
              ],
            ),
            bottomNavigationBar: _buildBottomBar(vm, salesVm),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(bool showScannerAction) {
    final textTheme = Theme.of(context).textTheme;
    final hasName =
        widget.userName != null && widget.userName!.trim().isNotEmpty;

    return AppBar(
      titleSpacing: 16,
      title: Row(
        children: [
          const AppLogo(size: 34, showShadow: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _currentPage == 1 ? "Today's Sales" : AppConstants.appName,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppTheme.inkPrimary,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                if (hasName)
                  Text(
                    'Hi, ${widget.userName}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.inkSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (showScannerAction)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              key: const Key('appbar_scanner_button'),
              onPressed: _activateScanner,
              tooltip: 'Open barcode scanner',
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.accentTeal.withValues(alpha: 0.12),
                foregroundColor: AppTheme.accentTeal,
              ),
              icon: const Icon(Icons.qr_code_scanner_rounded),
            ),
          ),
      ],
    );
  }

  Widget _buildDashboardTab(BuildContext context, BookScannerViewModel vm) {
    final booksToDisplay = vm.displayedBooks;
    final showIdleStockList = vm.status == BookScannerStatus.idle;
    final showScannerInScroll =
        showIdleStockList || vm.lookupSource == BookLookupSource.barcodeScan;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: _LiveSearchBar(
            controller: _searchController,
            focusNode: _searchFocusNode,
            showClear:
                _searchController.text.isNotEmpty ||
                vm.status != BookScannerStatus.idle,
            onChanged: _onSearchChanged,
            onClear: _clearSearchAndResults,
            onSubmitted: (value) {
              _dismissKeyboard();
              if (value.trim().isNotEmpty) {
                vm.searchBooks(value);
              }
            },
          ),
        ),
        Expanded(
          child: CustomScrollView(
            controller: _dashboardScrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (vm.status == BookScannerStatus.loading)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: _LoadingBanner(),
                  ),
                ),
              if (vm.status == BookScannerStatus.notFound ||
                  vm.status == BookScannerStatus.error)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: _ErrorBanner(
                      message: vm.errorMessage ?? 'No matching books found.',
                      onClear: _clearSearchAndResults,
                    ),
                  ),
                ),
              if (vm.status == BookScannerStatus.found &&
                  booksToDisplay.isNotEmpty) ...[
                _buildBookSliverList(
                  booksToDisplay,
                  vm,
                  allowDismissSingle: true,
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
              if (showScannerInScroll)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _ScannerCard(
                      key: const Key('scanner_section'),
                      isTorchOn: vm.isTorchOn,
                      isScannerPaused: vm.isScannerPaused,
                      onToggleTorch: _onToggleTorch,
                      onTogglePaused: _onToggleScannerPaused,
                      preview: _buildCameraPreview(vm),
                    ),
                  ),
                ),
              if (showIdleStockList && vm.stockBooks.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
                    child: Text(
                      'Stock List (${vm.stockBooks.length})',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppTheme.inkSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                _buildBookSliverList(
                  vm.stockBooks,
                  vm,
                  allowDismissSingle: false,
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBookSliverList(
    List<Book> books,
    BookScannerViewModel vm, {
    required bool allowDismissSingle,
  }) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.separated(
        itemCount: books.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final book = books[index];
          return QuickBookCard(
            cardKey: index == 0
                ? const Key('quick_book_card')
                : Key('quick_book_card_${book.catalogKey}'),
            checkboxKey: Key('book_checkbox_${book.catalogKey}'),
            title: book.title,
            author: book.author,
            originalMrp: vm.formatOriginalMrpFor(book),
            isSelected: vm.isBookSelected(book),
            onSelectionChanged: (_) => vm.toggleBookSelection(book),
            onTap: () => _openBookDetails(book),
            onDismiss: allowDismissSingle && books.length == 1
                ? _clearSearchAndResults
                : null,
          );
        },
      ),
    );
  }

  Widget _buildCameraPreview(BookScannerViewModel vm) {
    if (vm.isScannerPaused) {
      return ColoredBox(
        color: const Color(0xFF141618),
        child: Center(
          child: TextButton.icon(
            onPressed: _onToggleScannerPaused,
            icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
            label: const Text(
              'Camera paused — Tap to resume',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      );
    }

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
                'Camera unavailable (${error.errorCode.name}).\nUse the search bar above to look up by ISBN, title, or author.',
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

  Widget _buildBottomBar(
    BookScannerViewModel vm,
    TodaysSalesViewModel salesVm,
  ) {
    final showSelectionActions = _currentPage == 0 && vm.hasSelection;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSelectionActions)
          _SelectionActionBar(
            selectedCount: vm.selectedCount,
            onSellSelected: _sellSelectedBooks,
            onRestockSelected: _restockSelectedBooks,
            onClearSelection: vm.clearSelection,
          ),
        NavigationBar(
          key: const Key('dashboard_bottom_nav'),
          selectedIndex: _currentPage,
          onDestinationSelected: _switchTab,
          backgroundColor: AppTheme.cardWhite,
          indicatorColor: AppTheme.accentTeal.withValues(alpha: 0.14),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.qr_code_scanner_rounded),
              selectedIcon: Icon(
                Icons.qr_code_scanner_rounded,
                color: AppTheme.accentTeal,
              ),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: salesVm.totalUnitsSold > 0,
                label: Text('${salesVm.totalUnitsSold}'),
                child: const Icon(Icons.receipt_long_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: salesVm.totalUnitsSold > 0,
                label: Text('${salesVm.totalUnitsSold}'),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppTheme.accentTeal,
                ),
              ),
              label: "Today's Sales",
            ),
          ],
        ),
      ],
    );
  }
}

class _LiveSearchBar extends StatelessWidget {
  const _LiveSearchBar({
    required this.controller,
    required this.focusNode,
    required this.showClear,
    required this.onChanged,
    required this.onClear,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool showClear;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardWhite,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        key: const Key('dashboard_search_bar'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: focusNode.hasFocus
                ? AppTheme.accentTeal
                : Colors.black.withValues(alpha: 0.1),
            width: focusNode.hasFocus ? 1.5 : 1.0,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: AppTheme.inkSecondary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('dashboard_search_input'),
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                onSubmitted: onSubmitted,
                decoration: const InputDecoration(
                  hintText: 'Search ISBN-13, ISBN-10, title, or author',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            if (showClear)
              IconButton(
                key: const Key('clear_search_button'),
                onPressed: onClear,
                tooltip: 'Clear search',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: AppTheme.inkSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectionActionBar extends StatelessWidget {
  const _SelectionActionBar({
    required this.selectedCount,
    required this.onSellSelected,
    required this.onRestockSelected,
    required this.onClearSelection,
  });

  final int selectedCount;
  final VoidCallback onSellSelected;
  final VoidCallback onRestockSelected;
  final VoidCallback onClearSelection;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('selection_action_bar'),
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        border: Border(
          top: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(
            '$selectedCount selected',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppTheme.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          OutlinedButton.icon(
            key: const Key('action_restock_selected'),
            onPressed: onRestockSelected,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Stock +1'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.accentTeal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            key: const Key('action_sell_selected'),
            onPressed: onSellSelected,
            icon: const Icon(Icons.point_of_sale_rounded, size: 18),
            label: const Text('Mark Sold'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accentTeal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: const Key('action_clear_selection'),
            onPressed: onClearSelection,
            tooltip: 'Clear selection',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _LoadingBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 12),
            Text(
              'Looking up book...',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onClear});

  final String message;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: AppTheme.dangerRed),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.inkPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(onPressed: onClear, child: const Text('Clear')),
          ],
        ),
      ),
    );
  }
}

class _ScannerCard extends StatelessWidget {
  const _ScannerCard({
    super.key,
    required this.isTorchOn,
    required this.isScannerPaused,
    required this.onToggleTorch,
    required this.onTogglePaused,
    required this.preview,
  });

  final bool isTorchOn;
  final bool isScannerPaused;
  final VoidCallback onToggleTorch;
  final VoidCallback onTogglePaused;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 270,
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            preview,
            if (!isScannerPaused) const ScannerOverlay(),
            Positioned(
              top: 10,
              right: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _OverlayCircleButton(
                    key: const Key('scanner_pause_button'),
                    icon: isScannerPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    tooltip: isScannerPaused ? 'Resume camera' : 'Pause camera',
                    onPressed: onTogglePaused,
                  ),
                  const SizedBox(width: 8),
                  _OverlayCircleButton(
                    key: const Key('torch_toggle_button'),
                    icon: isTorchOn
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                    tooltip: 'Toggle flash',
                    onPressed: onToggleTorch,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayCircleButton extends StatelessWidget {
  const _OverlayCircleButton({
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
      color: Colors.black.withValues(alpha: 0.58),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
