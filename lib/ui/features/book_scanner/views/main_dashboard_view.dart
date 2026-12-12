import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../data/repositories/user_repository.dart';
import '../../../../data/services/app_settings_service.dart';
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
    this.userRepository,
    this.appSettingsService,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel viewModel;
  final TodaysSalesViewModel salesViewModel;
  final String? userName;
  final UserRepository? userRepository;
  final AppSettingsService? appSettingsService;
  final CameraPreviewBuilder? cameraPreviewBuilder;

  @override
  State<MainDashboardView> createState() => _MainDashboardViewState();
}

class _MainDashboardViewState extends State<MainDashboardView>
    with WidgetsBindingObserver {
  MobileScannerController? _scannerController;
  late final AppSettingsService _appSettingsService;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final PageController _pageController = PageController();
  final ScrollController _dashboardScrollController = ScrollController();

  int _currentPage = 0;
  bool _isSearchFocused = false;
  late String? _activeUserName = widget.userName;
  MobileScannerException? _cameraError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appSettingsService =
        widget.appSettingsService ?? PlatformAppSettingsService();
    _searchFocusNode.addListener(_handleSearchFocusChange);

    if (widget.cameraPreviewBuilder == null) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 500,
        formats: const [BarcodeFormat.ean13],
      )..addListener(_syncControllerState);
    }

    _initializeDashboardData();
  }

  Future<void> _initializeDashboardData() async {
    await widget.salesViewModel.loadTodaysSales();
    await widget.viewModel.loadStock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchFocusNode.removeListener(_handleSearchFocusChange);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _pageController.dispose();
    _dashboardScrollController.dispose();
    _scannerController?.removeListener(_syncControllerState);
    _scannerController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _currentPage == 0 &&
        !widget.viewModel.isScannerPaused &&
        _cameraError != null) {
      _retryCamera();
    }
  }

  void _syncControllerState() {
    final controller = _scannerController;
    if (!mounted || controller == null) return;
    final state = controller.value;

    final hardwareTorchOn =
        state.isRunning && state.torchState == TorchState.on;
    widget.viewModel.setTorchState(hardwareTorchOn);

    if (_cameraError != state.error) {
      setState(() {
        _cameraError = state.error;
      });
    }
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    final focused = _searchFocusNode.hasFocus;
    widget.viewModel.setSearchActive(
      focused || _searchController.text.isNotEmpty,
    );
    setState(() {
      _isSearchFocused = focused;
    });
  }

  void _dismissKeyboard() {
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _onToggleTorch() async {
    if (widget.viewModel.isScannerPaused || _cameraError != null) return;

    if (_scannerController != null) {
      await _scannerController!.toggleTorch();
      _syncControllerState();
    } else {
      widget.viewModel.toggleTorch();
    }
  }

  Future<void> _onToggleScannerPaused() async {
    if (_cameraError != null && !widget.viewModel.isScannerPaused) return;
    widget.viewModel.toggleScannerPaused();

    if (widget.viewModel.isScannerPaused) {
      widget.viewModel.setTorchState(false);
      await _scannerController?.stop();
    } else {
      await _scannerController?.start();
    }
  }

  Future<void> _retryCamera() async {
    setState(() => _cameraError = null);
    await _scannerController?.start();
  }

  Future<void> _openAppSettings() async {
    await _appSettingsService.openAppSettings();
  }

  Future<void> _activateScanner() async {
    _dismissKeyboard();
    _searchController.clear();
    widget.viewModel.setSearchActive(false);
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
    ScaffoldMessenger.of(context).clearSnackBars();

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
    final trimmed = value.trim();
    widget.viewModel.setSearchActive(
      _searchFocusNode.hasFocus || value.isNotEmpty,
    );
    setState(() {});

    if (trimmed.isEmpty) {
      widget.viewModel.clearScan();
    } else {
      widget.viewModel.searchBooks(value);
    }
  }

  void _onSearchSubmitted(String value) {
    _dismissKeyboard();
    if (value.trim().isEmpty) {
      if (value.isNotEmpty) {
        _searchController.clear();
        widget.viewModel.setSearchActive(false);
        widget.viewModel.searchBooks('');
      }
      return;
    }
    widget.viewModel.searchBooks(value);
  }

  void _clearSearchAndResults({bool unfocus = false}) {
    if (unfocus) {
      _dismissKeyboard();
    }
    _searchController.clear();
    widget.viewModel.setSearchActive(!unfocus && _searchFocusNode.hasFocus);
    widget.viewModel.clearScan();
    setState(() {});
  }

  Future<void> _onPageChanged(int index) async {
    _dismissKeyboard();
    setState(() => _currentPage = index);

    if (index == 1) {
      widget.viewModel.setTorchState(false);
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
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Reverted sale for ${record.title} (+${record.quantity} stock).',
          ),
        ),
      );
  }

  Future<void> _showEditNameDialog() async {
    final userRepo = widget.userRepository;
    if (userRepo == null) return;
    _dismissKeyboard();

    final controller = TextEditingController(text: _activeUserName ?? '');
    String? errorText;

    final updatedName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Update Name'),
              content: TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Your Name',
                  hintText: 'Enter your name',
                  errorText: errorText,
                ),
                onChanged: (_) {
                  if (errorText != null) {
                    setDialogState(() => errorText = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final trimmed = controller.text.trim();
                    if (trimmed.isEmpty) {
                      setDialogState(() => errorText = 'Name cannot be empty.');
                      return;
                    }
                    final saved = await userRepo.saveUserName(trimmed);
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop(saved);
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (updatedName != null && mounted) {
      setState(() => _activeUserName = updatedName);
    }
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
                vm.lookupSource == BookLookupSource.manualSearch);

        return GestureDetector(
          onTap: _dismissKeyboard,
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          child: Scaffold(
            backgroundColor: AppTheme.surfaceWarm,
            appBar: _buildAppBar(showAppBarScannerAction),
            body: SafeArea(
              top: false,
              bottom: false,
              child: PageView(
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
        _activeUserName != null && _activeUserName!.trim().isNotEmpty;

    return AppBar(
      toolbarHeight: hasName ? 76 : null,
      titleSpacing: 16,
      title: Row(
        children: [
          const AppLogo(size: 34, showShadow: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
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
                  Semantics(
                    button: widget.userRepository != null,
                    label: widget.userRepository != null
                        ? 'Edit user name, currently $_activeUserName'
                        : 'Signed in as $_activeUserName',
                    excludeSemantics: true,
                    child: InkWell(
                      key: const Key('edit_name_trigger'),
                      onTap: widget.userRepository != null
                          ? _showEditNameDialog
                          : null,
                      borderRadius: BorderRadius.circular(8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Hi, $_activeUserName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppTheme.inkSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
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
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 600) {
          return _buildLandscapeLayout(context, vm, constraints);
        }
        return _buildPortraitLayout(context, vm);
      },
    );
  }

  Widget _buildPortraitLayout(BuildContext context, BookScannerViewModel vm) {
    final booksToDisplay = vm.displayedBooks;
    final showIdleStockList = vm.status == BookScannerStatus.idle;
    final isBarcodeScan = vm.lookupSource == BookLookupSource.barcodeScan;
    final isManualSearch = vm.lookupSource == BookLookupSource.manualSearch;
    final showScanner = showIdleStockList || isBarcodeScan;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: _buildSearchBar(vm),
        ),
        Expanded(
          child: CustomScrollView(
            controller: _dashboardScrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (showScanner)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _ScannerCard(
                      key: const Key('scanner_section'),
                      height: 260,
                      isTorchOn: vm.isTorchOn,
                      isScannerPaused: vm.isScannerPaused,
                      hasCameraError: _cameraError != null,
                      onToggleTorch: _onToggleTorch,
                      onTogglePaused: _onToggleScannerPaused,
                      preview: _buildCameraPreview(vm),
                    ),
                  ),
                ),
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
                      onClear: () => _clearSearchAndResults(unfocus: true),
                    ),
                  ),
                ),
              if (vm.status == BookScannerStatus.found &&
                  booksToDisplay.isNotEmpty) ...[
                _buildResultLiveRegion(booksToDisplay, vm),
                _buildBookSliverList(
                  booksToDisplay,
                  vm,
                  allowDismissSingle:
                      isBarcodeScan ||
                      (isManualSearch && booksToDisplay.length == 1),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
              if (showIdleStockList && vm.stockBooks.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Stock List (${vm.stockBooks.length})',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: AppTheme.inkSecondary,
                          fontWeight: FontWeight.w700,
                        ),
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

  Widget _buildLandscapeLayout(
    BuildContext context,
    BookScannerViewModel vm,
    BoxConstraints constraints,
  ) {
    final leftPaneWidth = (constraints.maxWidth * 0.42).clamp(260.0, 380.0);
    final booksToDisplay = vm.displayedBooks;
    final showIdleStockList = vm.status == BookScannerStatus.idle;
    final isTightHeight = constraints.maxHeight < 220;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: leftPaneWidth,
            child: isTightHeight
                ? SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildSearchBar(vm),
                        const SizedBox(height: 10),
                        _ScannerCard(
                          key: const Key('scanner_section'),
                          height: 180,
                          isTorchOn: vm.isTorchOn,
                          isScannerPaused: vm.isScannerPaused,
                          hasCameraError: _cameraError != null,
                          onToggleTorch: _onToggleTorch,
                          onTogglePaused: _onToggleScannerPaused,
                          preview: _buildCameraPreview(vm),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      _buildSearchBar(vm),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _ScannerCard(
                          key: const Key('scanner_section'),
                          isTorchOn: vm.isTorchOn,
                          isScannerPaused: vm.isScannerPaused,
                          hasCameraError: _cameraError != null,
                          onToggleTorch: _onToggleTorch,
                          onTogglePaused: _onToggleScannerPaused,
                          preview: _buildCameraPreview(vm),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: CustomScrollView(
              controller: _dashboardScrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (vm.status == BookScannerStatus.loading)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _LoadingBanner(),
                    ),
                  ),
                if (vm.status == BookScannerStatus.notFound ||
                    vm.status == BookScannerStatus.error)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ErrorBanner(
                        message: vm.errorMessage ?? 'No matching books found.',
                        onClear: () => _clearSearchAndResults(unfocus: true),
                      ),
                    ),
                  ),
                if (vm.status == BookScannerStatus.found &&
                    booksToDisplay.isNotEmpty) ...[
                  _buildResultLiveRegion(booksToDisplay, vm),
                  _buildBookSliverList(
                    booksToDisplay,
                    vm,
                    horizontalPadding: 0,
                    allowDismissSingle: booksToDisplay.length == 1,
                  ),
                ],
                if (showIdleStockList && vm.stockBooks.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 10),
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Stock List (${vm.stockBooks.length})',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: AppTheme.inkSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                  ),
                  _buildBookSliverList(
                    vm.stockBooks,
                    vm,
                    horizontalPadding: 0,
                    allowDismissSingle: false,
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultLiveRegion(List<Book> books, BookScannerViewModel vm) {
    final summary = books.length == 1
        ? '${books.first.title} by ${books.first.author}, Original MRP ${vm.formatOriginalMrpFor(books.first)}'
        : '${books.length} matching books found';

    return SliverToBoxAdapter(
      child: Semantics(
        container: true,
        liveRegion: true,
        label: summary,
        child: const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildSearchBar(BookScannerViewModel vm) {
    return _LiveSearchBar(
      controller: _searchController,
      focusNode: _searchFocusNode,
      showClear: _searchController.text.isNotEmpty,
      onChanged: _onSearchChanged,
      onClear: () => _clearSearchAndResults(unfocus: false),
      onSubmitted: _onSearchSubmitted,
    );
  }

  Widget _buildBookSliverList(
    List<Book> books,
    BookScannerViewModel vm, {
    required bool allowDismissSingle,
    double horizontalPadding = 16,
  }) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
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
                ? () => _clearSearchAndResults(unfocus: true)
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.pause_circle_outline_rounded,
                color: Colors.white70,
                size: 36,
              ),
              const SizedBox(height: 8),
              Text(
                'Camera paused — Tap Play to resume',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }

    final customBuilder = widget.cameraPreviewBuilder;
    if (customBuilder != null) {
      return customBuilder(context, vm.onBarcodeDetected);
    }

    if (_cameraError != null) {
      return _CameraErrorPanel(
        error: _cameraError!,
        onOpenSettings: _openAppSettings,
        onRetry: _retryCamera,
      );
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
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _cameraError != error) {
            setState(() => _cameraError = error);
          }
        });
        return _CameraErrorPanel(
          error: error,
          onOpenSettings: _openAppSettings,
          onRetry: _retryCamera,
        );
      },
    );
  }

  Widget _buildBottomBar(
    BookScannerViewModel vm,
    TodaysSalesViewModel salesVm,
  ) {
    final showSelectionActions = _currentPage == 0 && vm.hasSelection;
    final soldCount = salesVm.totalUnitsSold;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSelectionActions)
          SafeArea(
            top: false,
            bottom: false,
            child: _SelectionActionBar(
              selectedCount: vm.selectedCount,
              onSellSelected: _sellSelectedBooks,
              onRestockSelected: _restockSelectedBooks,
              onClearSelection: vm.clearSelection,
            ),
          ),
        Container(
          color: AppTheme.cardWhite,
          child: SafeArea(
            top: false,
            bottom: false,
            child: NavigationBar(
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
                  tooltip: soldCount > 0
                      ? '$soldCount items sold today'
                      : "Today's Sales",
                  icon: Badge(
                    isLabelVisible: soldCount > 0,
                    label: Semantics(
                      label: '$soldCount items sold today',
                      child: Text('$soldCount'),
                    ),
                    child: const Icon(Icons.receipt_long_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: soldCount > 0,
                    label: Semantics(
                      label: '$soldCount items sold today',
                      child: Text('$soldCount'),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: AppTheme.accentTeal,
                    ),
                  ),
                  label: "Today's Sales",
                ),
              ],
            ),
          ),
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
        padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: AppTheme.inkSecondary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                label: 'Search books by ISBN, title, or author',
                child: TextField(
                  key: const Key('dashboard_search_input'),
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: onChanged,
                  textInputAction: TextInputAction.search,
                  onSubmitted: onSubmitted,
                  decoration: const InputDecoration(
                    hintText: 'Search ISBN, title, or author',
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            if (showClear)
              IconButton(
                key: const Key('clear_search_button'),
                onPressed: onClear,
                tooltip: 'Clear search',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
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
      width: double.infinity,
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaledFont = MediaQuery.textScalerOf(context).scale(14);
          final useCompactStacked =
              (constraints.maxWidth < 520 && scaledFont > 17) ||
              scaledFont >= 22;

          final countText = Text(
            '$selectedCount selected',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppTheme.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          );

          final clearButton = IconButton(
            key: const Key('action_clear_selection'),
            onPressed: onClearSelection,
            tooltip: 'Clear selection',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.close_rounded, size: 20),
          );

          final restockButton = OutlinedButton.icon(
            key: const Key('action_restock_selected'),
            onPressed: onRestockSelected,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Stock +1'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.accentTeal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          );

          final sellButton = FilledButton.icon(
            key: const Key('action_sell_selected'),
            onPressed: onSellSelected,
            icon: const Icon(Icons.point_of_sale_rounded, size: 18),
            label: const Text('Mark Sold'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accentTeal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          );

          if (useCompactStacked) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: countText),
                    clearButton,
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [restockButton, sellButton],
                ),
              ],
            );
          }

          return Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              countText,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [restockButton, sellButton, clearButton],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CameraErrorPanel extends StatelessWidget {
  const _CameraErrorPanel({
    required this.error,
    required this.onOpenSettings,
    required this.onRetry,
  });

  final MobileScannerException error;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isPermissionDenied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;

    return ColoredBox(
      color: const Color(0xFF141618),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_rounded,
                size: 36,
                color: Colors.white70,
              ),
              const SizedBox(height: 10),
              Text(
                isPermissionDenied
                    ? 'Camera permission is required to scan ISBN barcodes.'
                    : 'Camera unavailable (${error.errorCode.name}).',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (isPermissionDenied)
                    FilledButton.icon(
                      key: const Key('open_camera_settings_button'),
                      onPressed: onOpenSettings,
                      icon: const Icon(Icons.settings_rounded, size: 18),
                      label: const Text('Open Settings'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.highlightAmber,
                        foregroundColor: AppTheme.inkPrimary,
                      ),
                    ),
                  OutlinedButton.icon(
                    key: const Key('retry_camera_button'),
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Retry'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Card(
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
    return Semantics(
      container: true,
      liveRegion: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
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
              TextButton(
                key: const Key('error_banner_clear_button'),
                onPressed: onClear,
                child: const Text('Clear'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerCard extends StatelessWidget {
  const _ScannerCard({
    super.key,
    this.height,
    required this.isTorchOn,
    required this.isScannerPaused,
    required this.hasCameraError,
    required this.onToggleTorch,
    required this.onTogglePaused,
    required this.preview,
  });

  final double? height;
  final bool isTorchOn;
  final bool isScannerPaused;
  final bool hasCameraError;
  final VoidCallback onToggleTorch;
  final VoidCallback onTogglePaused;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: height,
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            preview,
            if (!isScannerPaused && !hasCameraError) const ScannerOverlay(),
            if (!hasCameraError)
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _OverlayCircleButton(
                      key: const Key('scanner_pause_button'),
                      icon: isScannerPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      tooltip: isScannerPaused
                          ? 'Resume camera'
                          : 'Pause camera',
                      onPressed: onTogglePaused,
                    ),
                    const SizedBox(width: 6),
                    Semantics(
                      toggled: isTorchOn,
                      child: _OverlayCircleButton(
                        key: const Key('torch_toggle_button'),
                        icon: isTorchOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        tooltip: isScannerPaused
                            ? 'Flash unavailable while paused'
                            : (isTorchOn ? 'Turn off flash' : 'Turn on flash'),
                        onPressed: isScannerPaused ? null : onToggleTorch,
                      ),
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
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: onPressed == null ? 0.32 : 0.62),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(
          icon,
          color: onPressed == null ? Colors.white38 : Colors.white,
          size: 20,
        ),
      ),
    );
  }
}
