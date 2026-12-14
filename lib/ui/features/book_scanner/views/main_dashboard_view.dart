import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../data/repositories/activity_log_repository.dart';
import '../../../../data/repositories/book_repository.dart';
import '../../../../data/repositories/category_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../data/services/app_settings_service.dart';
import '../../../../data/services/export_service.dart';
import '../../../../data/services/scan_haptics_service.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/sale_record.dart';
import '../../../core/app_constants.dart';
import '../../../core/app_theme.dart';
import '../../../core/formatters/indian_number_formatter.dart';
import '../../../core/widgets/app_logo.dart';
import '../../activity_logs/view_models/activity_logs_view_model.dart';
import '../../activity_logs/views/activity_logs_view.dart';
import '../../catalog/view_models/book_form_view_model.dart';
import '../../catalog/view_models/catalog_manager_view_model.dart';
import '../../catalog/view_models/category_manager_view_model.dart';
import '../../catalog/views/book_form_view.dart';
import '../../catalog/views/catalog_manager_view.dart';
import '../../catalog/views/category_manager_view.dart';
import '../../sales/view_models/todays_sales_view_model.dart';
import '../../sales/views/todays_sales_view.dart';
import '../../stock/view_models/stock_inventory_view_model.dart';
import '../../stock/views/stock_inventory_view.dart';
import '../view_models/book_detail_view_model.dart';
import '../view_models/book_scanner_view_model.dart';
import 'book_detail_view.dart';
import 'widgets/edit_name_dialog.dart';
import 'widgets/quick_book_card.dart';
import 'widgets/scanner_overlay.dart';

/// Signature for building a custom camera preview widget (useful in widget tests).
typedef CameraPreviewBuilder = Widget Function(
  BuildContext context,
  void Function(String rawBarcode) onBarcodeDetected,
);

/// Root 3-tab shell combining:
/// 0. Minimal Dashboard (Book Search + Barcode Scanner)
/// 1. Stock Management (Complete Inventory + Search + Filters)
/// 2. Sales & Analytics (Daily History, Date Picker, Wave/Charts, PDF Export)
/// plus Drawer access to Offline Activity Logs.
class MainDashboardView extends StatefulWidget {
  /// Creates a [MainDashboardView].
  const MainDashboardView({
    super.key,
    required this.viewModel,
    required this.stockViewModel,
    required this.salesViewModel,
    this.bookRepository,
    this.categoryRepository,
    this.activityLogRepository,
    this.exportService,
    this.userName,
    this.userRepository,
    this.appSettingsService,
    this.scanHapticsService,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel viewModel;
  final StockInventoryViewModel stockViewModel;
  final TodaysSalesViewModel salesViewModel;
  final BookRepository? bookRepository;
  final CategoryRepository? categoryRepository;
  final ActivityLogRepository? activityLogRepository;
  final ExportService? exportService;
  final String? userName;
  final UserRepository? userRepository;
  final AppSettingsService? appSettingsService;
  final ScanHapticsService? scanHapticsService;
  final CameraPreviewBuilder? cameraPreviewBuilder;

  @override
  State<MainDashboardView> createState() => _MainDashboardViewState();
}

class _MainDashboardViewState extends State<MainDashboardView>
    with WidgetsBindingObserver {
  MobileScannerController? _scannerController;
  late final AppSettingsService _appSettingsService;
  late final ScanHapticsService _scanHapticsService;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final PageController _pageController = PageController();
  final ScrollController _dashboardScrollController = ScrollController();
  final GlobalKey _scannerWidgetKey = GlobalKey();

  int _currentPage = 0;
  bool _isSearchFocused = false;
  bool _isRouteObscured = false;
  bool _isCameraResuming = false;
  bool _scannerPulseActive = false;
  bool? _lastTabletLayout;
  late String? _activeUserName = widget.userName;
  MobileScannerException? _cameraError;
  bool _isTorchSupported = true;
  bool _openedAppSettingsForCamera = false;
  Future<void> _cameraOpQueue = Future<void>.value();
  Timer? _searchLogDebounce;
  Timer? _cameraSyncDebounce;
  Timer? _scannerPulseTimer;
  String? _lastLoggedQuery;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appSettingsService =
        widget.appSettingsService ?? PlatformAppSettingsService();
    _scanHapticsService =
        widget.scanHapticsService ?? PlatformScanHapticsService();
    _searchFocusNode.addListener(_handleSearchFocusChange);

    if (widget.cameraPreviewBuilder == null) {
      _scannerController = MobileScannerController(
        autoStart: false,
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 500,
        formats: const [BarcodeFormat.ean13],
      )..addListener(_syncControllerState);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_currentPage == 0 &&
            !widget.viewModel.isScannerPaused &&
            !widget.viewModel.isSearchActive) {
          _startCameraSafely();
        }
      });
    }

    _initializeDashboardData();
  }

  Future<void> _initializeDashboardData() async {
    await widget.salesViewModel.loadTodaysSales();
    await widget.viewModel.loadStock();
    await widget.stockViewModel.loadStock();
    _logActivity(
      category: ActivityCategory.navigation,
      action: 'Opened dashboard',
      details:
          'Loaded ${widget.stockViewModel.totalTitlesCount} catalog titles',
      reason: 'App startup completed',
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchLogDebounce?.cancel();
    _cameraSyncDebounce?.cancel();
    _scannerPulseTimer?.cancel();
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
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (widget.cameraPreviewBuilder == null) {
        widget.viewModel.setTorchState(false);
        _stopCameraSafely();
      }
      return;
    }

    if (state == AppLifecycleState.resumed) {
      if (_openedAppSettingsForCamera) {
        _openedAppSettingsForCamera = false;
        if (_currentPage == 0 &&
            !widget.viewModel.isScannerPaused &&
            _cameraError != null) {
          _retryCamera();
        }
        return;
      }
      // Only auto-resume a previously permitted session; never auto-retry a
      // permission error on resume so we do not burn Android's prompt budget (BUG-018).
      if (_cameraError == null && _shouldCameraBeActiveNow()) {
        _scheduleCameraSync(delay: const Duration(milliseconds: 140));
      }
    }
  }

  void _logActivity({
    required ActivityCategory category,
    required String action,
    required String details,
    required String reason,
  }) {
    widget.activityLogRepository?.record(
      category: category,
      action: action,
      details: details,
      reason: reason,
    );
  }

  void _showSnack(
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          behavior: SnackBarBehavior.floating,
          content: Text(message),
        ),
      );
  }

  bool get _isDashboardSearchActive {
    final vm = widget.viewModel;
    return _currentPage == 0 &&
        (_isSearchFocused ||
            _searchController.text.isNotEmpty ||
            vm.lookupSource == BookLookupSource.manualSearch ||
            vm.status != BookScannerStatus.idle);
  }

  bool _isTabletViewport() {
    if (!mounted) return false;
    return MediaQuery.sizeOf(context).width >= 680;
  }

  bool _shouldCameraBeActiveNow() {
    if (!mounted || widget.cameraPreviewBuilder != null) return false;
    if (_isRouteObscured || _currentPage != 0) return false;
    if (widget.viewModel.isScannerPaused || _cameraError != null) return false;
    // On compact phones, typing/viewing manual search hides the inline scanner card;
    // on tablets, the left-pane scanner stays visible alongside search results.
    if (!_isTabletViewport() && widget.viewModel.isSearchActive) {
      return false;
    }
    return true;
  }

  void _scheduleCameraSync({
    Duration delay = const Duration(milliseconds: 90),
    bool forceRestart = false,
  }) {
    if (widget.cameraPreviewBuilder != null || _scannerController == null) {
      return;
    }
    _cameraSyncDebounce?.cancel();
    _cameraSyncDebounce = Timer(delay, () {
      if (!mounted) return;
      if (_shouldCameraBeActiveNow()) {
        if (forceRestart) {
          _restartCameraSafely();
        } else {
          _startCameraSafely();
        }
      } else {
        widget.viewModel.setTorchState(false);
        _stopCameraSafely();
      }
    });
  }

  Future<void> _enqueueCameraOp(Future<void> Function() op) {
    _cameraOpQueue = _cameraOpQueue
        .then((_) async {
          if (!mounted) return;
          await op();
        })
        .catchError((_) {});
    return _cameraOpQueue;
  }

  Future<void> _startCameraSafely() {
    return _enqueueCameraOp(() async {
      final controller = _scannerController;
      if (!mounted || controller == null || !_shouldCameraBeActiveNow()) {
        return;
      }
      if (controller.value.isRunning || controller.value.isStarting) return;
      if (mounted) setState(() => _isCameraResuming = true);
      try {
        await controller.start();
      } on MobileScannerException catch (e) {
        if (mounted) {
          setState(() => _cameraError = e);
        }
      } catch (_) {
      } finally {
        if (mounted) {
          setState(() => _isCameraResuming = false);
        }
      }
    });
  }

  Future<void> _restartCameraSafely() {
    return _enqueueCameraOp(() async {
      final controller = _scannerController;
      if (!mounted || controller == null || !_shouldCameraBeActiveNow()) {
        return;
      }
      if (mounted) setState(() => _isCameraResuming = true);
      try {
        if (controller.value.isRunning || controller.value.isStarting) {
          await controller.stop();
        }
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || !_shouldCameraBeActiveNow()) return;
        await controller.start();
      } on MobileScannerException catch (e) {
        if (mounted) {
          setState(() => _cameraError = e);
        }
      } catch (_) {
      } finally {
        if (mounted) {
          setState(() => _isCameraResuming = false);
        }
      }
    });
  }

  Future<void> _stopCameraSafely() {
    return _enqueueCameraOp(() async {
      final controller = _scannerController;
      if (controller == null) return;
      if (!controller.value.isRunning && !controller.value.isStarting) return;
      try {
        await controller.stop();
      } catch (_) {}
    });
  }

  void _syncControllerState() {
    final controller = _scannerController;
    if (!mounted || controller == null) return;
    final state = controller.value;

    final hardwareTorchOn =
        state.isRunning && state.torchState == TorchState.on;
    widget.viewModel.setTorchState(hardwareTorchOn);

    final torchSupported = state.torchState != TorchState.unavailable;
    final errorChanged = _cameraError != state.error;
    final torchSupportChanged = _isTorchSupported != torchSupported;
    final resumingFinished = _isCameraResuming && state.isRunning;

    if (errorChanged || torchSupportChanged || resumingFinished) {
      setState(() {
        _cameraError = state.error;
        _isTorchSupported = torchSupported;
        if (resumingFinished) _isCameraResuming = false;
      });
    }
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    final focused = _searchFocusNode.hasFocus;
    final wasSearchActive = widget.viewModel.isSearchActive;
    final active = focused || _searchController.text.isNotEmpty;
    widget.viewModel.setSearchActive(active);
    setState(() {
      _isSearchFocused = focused;
    });

    if (_currentPage == 0 && !widget.viewModel.isScannerPaused) {
      if (!_isTabletViewport()) {
        if (active) {
          _scheduleCameraSync(delay: const Duration(milliseconds: 50));
        } else if (wasSearchActive && _cameraError == null) {
          // Wait until MobileScanner remounts before starting camera surface (BUG-V3-003).
          _scheduleCameraSync(
            delay: const Duration(milliseconds: 140),
            forceRestart: true,
          );
        }
      }
    }
  }

  void _dismissKeyboard() {
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _onToggleTorch() async {
    if (widget.viewModel.isScannerPaused ||
        _cameraError != null ||
        !_isTorchSupported) {
      return;
    }

    if (_scannerController != null) {
      await _enqueueCameraOp(() async {
        await _scannerController?.toggleTorch();
      });
      _syncControllerState();
    } else {
      widget.viewModel.toggleTorch();
    }

    _logActivity(
      category: ActivityCategory.camera,
      action: widget.viewModel.isTorchOn
          ? 'Turned camera flash ON'
          : 'Turned camera flash OFF',
      details: 'Dashboard scanner torch toggled',
      reason: 'Improve barcode visibility',
    );
  }

  Future<void> _onToggleScannerPaused() async {
    if (_cameraError != null && !widget.viewModel.isScannerPaused) return;
    widget.viewModel.toggleScannerPaused();

    if (widget.viewModel.isScannerPaused) {
      widget.viewModel.setTorchState(false);
      await _stopCameraSafely();
      _logActivity(
        category: ActivityCategory.camera,
        action: 'Paused barcode scanner',
        details: 'Camera stream stopped by user',
        reason: 'User tapped Pause camera button',
      );
    } else {
      _scheduleCameraSync(
        delay: const Duration(milliseconds: 100),
        forceRestart: true,
      );
      _logActivity(
        category: ActivityCategory.camera,
        action: 'Resumed barcode scanner',
        details: 'Camera stream restarted',
        reason: 'User tapped Resume camera button',
      );
    }
  }

  Future<void> _retryCamera() async {
    setState(() => _cameraError = null);
    await _startCameraSafely();
    _logActivity(
      category: ActivityCategory.camera,
      action: 'Retried camera access',
      details: 'Attempted to restart barcode camera',
      reason: 'Recover from camera error or permission denial',
    );
  }

  Future<void> _openAppSettings() async {
    _openedAppSettingsForCamera = true;
    await _appSettingsService.openAppSettings();
    _logActivity(
      category: ActivityCategory.camera,
      action: 'Opened Android App Settings',
      details: 'Navigated to system permissions page',
      reason: 'Grant camera permission for barcode scanning',
    );
  }

  Future<void> _activateScanner() async {
    final wasAlreadyLive =
        _currentPage == 0 &&
        !_isDashboardSearchActive &&
        !widget.viewModel.isScannerPaused &&
        _cameraError == null;

    _dismissKeyboard();
    _searchLogDebounce?.cancel();
    _searchController.clear();
    widget.viewModel.setSearchActive(false);
    widget.viewModel.clearScan();

    if (_currentPage != 0) {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
      await _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }

    if (widget.viewModel.isScannerPaused) {
      widget.viewModel.toggleScannerPaused();
    }
    _scheduleCameraSync(
      delay: const Duration(milliseconds: 110),
      forceRestart: !wasAlreadyLive,
    );

    if (_dashboardScrollController.hasClients) {
      await _dashboardScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }

    if (wasAlreadyLive && mounted) {
      unawaited(HapticFeedback.selectionClick());
      _scannerPulseTimer?.cancel();
      setState(() => _scannerPulseActive = true);
      _scannerPulseTimer = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _scannerPulseActive = false);
      });
      _showSnack(
        'Scanner active — point camera at an ISBN barcode.',
        duration: const Duration(seconds: 2),
      );
    }

    _logActivity(
      category: ActivityCategory.camera,
      action: 'Activated barcode scanner',
      details: 'Switched to live Dashboard scanner',
      reason: 'User tapped fixed Scan icon in header',
    );
  }

  Future<void> _handleBarcodeDetected(String rawBarcode) async {
    final previousIsbn = widget.viewModel.lastScannedIsbn;
    final matched = await widget.viewModel.onBarcodeDetected(rawBarcode);
    if (!mounted) return;

    final normalized = widget.viewModel.lastScannedIsbn;
    if (normalized != null && normalized != previousIsbn) {
      if (matched != null) {
        unawaited(_scanHapticsService.playScanSuccess());
        _logActivity(
          category: ActivityCategory.scan,
          action: 'Scanned book barcode',
          details:
              '${matched.title} ($normalized) • MRP ${widget.viewModel.formatOriginalMrpFor(matched)}',
          reason: 'Quick price & stock check via camera',
        );
      } else if (widget.viewModel.status == BookScannerStatus.notFound) {
        unawaited(_scanHapticsService.playScanFailure());
        _logActivity(
          category: ActivityCategory.scan,
          action: 'Scanned unknown ISBN',
          details: 'Barcode $normalized not in catalog',
          reason: 'Looked up scanned ISBN in local inventory',
        );
      } else if (widget.viewModel.status == BookScannerStatus.error) {
        unawaited(_scanHapticsService.playScanFailure());
      }
    }
  }

  Future<Book?> _quickSellBookFromDetails(Book book) async {
    final result = await widget.salesViewModel.recordSalesForBooks([book]);
    await widget.viewModel.refreshAfterStockChange();
    await widget.stockViewModel.refreshAfterStockChange();

    if (result.recordedCount > 0) {
      _logActivity(
        category: ActivityCategory.sale,
        action: 'Marked 1 book(s) sold',
        details: book.title,
        reason: 'Quick sell directly from Book Details',
      );
      for (final b in widget.stockViewModel.allBooks) {
        if (b.catalogKey == book.catalogKey) return b;
      }
      return book.copyWith(
        availableQuantity: book.availableQuantity > 0
            ? book.availableQuantity - 1
            : 0,
      );
    }
    return null;
  }

  Future<void> _openBookDetails(Book book, {required String source}) async {
    ScaffoldMessenger.of(context).clearSnackBars();

    // Prevent Flutter from restoring focus to the search field on pop.
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    _searchFocusNode.canRequestFocus = false;

    _logActivity(
      category: ActivityCategory.navigation,
      action: 'Viewed book details',
      details: book.title,
      reason: 'Opened from $source to inspect pricing & stock',
    );

    try {
      await _pushRouteWhileCameraPaused<void>(
        (_) => BookDetailView(
          viewModel: BookDetailViewModel(book: book),
          onMarkOneSold: _quickSellBookFromDetails,
        ),
      );
    } finally {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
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

    _searchLogDebounce?.cancel();
    if (trimmed.isEmpty) {
      widget.viewModel.clearScan();
    } else {
      widget.viewModel.searchBooks(value);
      _searchLogDebounce = Timer(const Duration(milliseconds: 700), () {
        if (!mounted || trimmed == _lastLoggedQuery) return;
        _lastLoggedQuery = trimmed;
        _logActivity(
          category: ActivityCategory.search,
          action: 'Searched books on Dashboard',
          details:
              'Query "$trimmed" -> ${widget.viewModel.results.length} match(es)',
          reason: 'Manual lookup by ISBN, title, or author',
        );
      });
    }
  }

  void _onSearchSubmitted(String value) {
    _dismissKeyboard();
    _searchLogDebounce?.cancel();
    final trimmed = value.trim();

    if (trimmed.isEmpty) {
      if (value.isNotEmpty) {
        _searchController.clear();
        widget.viewModel.setSearchActive(false);
        widget.viewModel.searchBooks('');
      }
      return;
    }

    widget.viewModel.searchBooks(value);
    if (trimmed != _lastLoggedQuery) {
      _lastLoggedQuery = trimmed;
      _logActivity(
        category: ActivityCategory.search,
        action: 'Submitted book search',
        details: 'Query "$trimmed"',
        reason: 'Manual search submitted from keyboard',
      );
    }
  }

  void _clearSearchAndResults({bool unfocus = true}) {
    final wasSearchBlocked =
        !_isTabletViewport() && widget.viewModel.isSearchActive;
    _searchLogDebounce?.cancel();
    _lastLoggedQuery = null;
    if (unfocus) {
      _dismissKeyboard();
    }
    _searchController.clear();
    final stillActive = !unfocus && _searchFocusNode.hasFocus;
    widget.viewModel.setSearchActive(stillActive);
    widget.viewModel.clearScan();
    setState(() {});
    if (wasSearchBlocked &&
        !stillActive &&
        _currentPage == 0 &&
        !widget.viewModel.isScannerPaused &&
        _cameraError == null) {
      _scheduleCameraSync(
        delay: const Duration(milliseconds: 140),
        forceRestart: true,
      );
    }
    _logActivity(
      category: ActivityCategory.search,
      action: 'Cleared search / scan result',
      details: 'Returned Dashboard to idle scan state',
      reason: 'User tapped Clear button',
    );
  }

  Future<void> _onPageChanged(int index) async {
    _dismissKeyboard();
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    setState(() => _currentPage = index);

    if (index == 0 &&
        !widget.viewModel.isScannerPaused &&
        _shouldCameraBeActiveNow()) {
      _scheduleCameraSync(
        delay: const Duration(milliseconds: 120),
        forceRestart: true,
      );
    } else {
      widget.viewModel.setTorchState(false);
      _scheduleCameraSync(delay: Duration.zero);
    }

    const tabNames = ['Dashboard', 'Stock Inventory', 'Sales & Analytics'];
    _logActivity(
      category: ActivityCategory.navigation,
      action: 'Switched to ${tabNames[index]} tab',
      details: 'Active tab index $index',
      reason: 'User navigated between main sections',
    );
  }

  void _switchTab(int index) {
    if (index == _currentPage) return;
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  void _toggleDashboardSelection(Book book) {
    widget.viewModel.toggleBookSelection(book);
    final selected = widget.viewModel.isBookSelected(book);
    _logActivity(
      category: ActivityCategory.selection,
      action: selected ? 'Selected book checkbox' : 'Deselected book checkbox',
      details: book.title,
      reason: 'Multi-select preparation on Dashboard',
    );
  }

  void _toggleStockSelection(Book book) {
    widget.stockViewModel.toggleBookSelection(book);
    final selected = widget.stockViewModel.isBookSelected(book);
    _logActivity(
      category: ActivityCategory.selection,
      action: selected
          ? 'Selected stock checkbox'
          : 'Deselected stock checkbox',
      details: book.title,
      reason: 'Multi-select preparation in Stock Inventory',
    );
  }

  Future<void> _sellSelectedBooks({required bool fromStockTab}) async {
    final selected = fromStockTab
        ? widget.stockViewModel.selectedBooks
        : widget.viewModel.selectedBooks;
    if (selected.isEmpty) return;

    final result = await widget.salesViewModel.recordSalesForBooks(selected);
    await widget.viewModel.refreshAfterStockChange();
    await widget.stockViewModel.refreshAfterStockChange();

    if (result.recordedCount > 0) {
      final titles = result.recordedBooks.map((b) => b.title).join(', ');
      _logActivity(
        category: ActivityCategory.sale,
        action: 'Marked ${result.recordedCount} book(s) sold',
        details: titles,
        reason: fromStockTab
            ? 'Sale logged from Stock Inventory multi-select'
            : 'Sale logged from Dashboard multi-select',
      );
    }

    if (result.skippedBelowMinPriceCount > 0) {
      final blockedTitles = result.blockedMinPriceBooks
          .map((b) => b.title)
          .join(', ');
      _logActivity(
        category: ActivityCategory.sale,
        action: 'Blocked sale below minimum price floor',
        details: blockedTitles,
        reason: 'Configured selling price is under minimum allowed floor',
      );
    }

    if (!mounted) return;

    final String message;
    if (result.recordedCount == 0 && result.skippedBelowMinPriceCount > 0) {
      final firstBlocked = result.blockedMinPriceBooks.first;
      final floor = IndianNumberFormatter.formatCurrency(
        firstBlocked.minSellingPrice ?? 0,
        symbol: firstBlocked.currencySymbol,
      );
      message =
          'Cannot sell "${firstBlocked.title}": price is below minimum floor ($floor).';
    } else if (result.recordedCount == 0) {
      message = 'Selected book(s) are currently out of stock.';
    } else if (result.skippedBelowMinPriceCount > 0) {
      message =
          'Marked ${IndianNumberFormatter.formatInt(result.recordedCount)} sold (${IndianNumberFormatter.formatInt(result.skippedBelowMinPriceCount)} blocked below min price).';
    } else if (result.skippedOutOfStockCount > 0) {
      message =
          'Marked ${IndianNumberFormatter.formatInt(result.recordedCount)} sold (${IndianNumberFormatter.formatInt(result.skippedOutOfStockCount)} out of stock skipped).';
    } else {
      message =
          'Recorded ${IndianNumberFormatter.formatInt(result.recordedCount)} ${result.recordedCount == 1 ? 'book' : 'books'} in Sales.';
    }

    _showSnack(message);
  }

  Future<void> _handleConfirmUndoSale(SaleRecord record) async {
    await widget.salesViewModel.undoSale(record);
    await widget.viewModel.refreshAfterStockChange();
    await widget.stockViewModel.refreshAfterStockChange();

    _logActivity(
      category: ActivityCategory.reversal,
      action: 'Reverted book sale',
      details: '${record.title} (Qty ${record.quantity})',
      reason: 'User confirmed sale reversal popup',
    );

    if (!mounted) return;
    _showSnack(
      'Reverted sale for ${record.title} (+${IndianNumberFormatter.formatInt(record.quantity)} stock).',
    );
  }

  Future<void> _handleEditSalePrice(
    SaleRecord record,
    double newUnitPrice,
  ) async {
    final prevPrice = record.effectiveUnitPrice;
    final updated = await widget.salesViewModel.updateSalePrice(
      record,
      newUnitPrice,
    );
    if (updated == null) return;

    final prevLabel = prevPrice != null
        ? IndianNumberFormatter.formatCurrency(
            prevPrice,
            symbol: record.currencySymbol,
          )
        : 'Not verified';
    final nextLabel = IndianNumberFormatter.formatCurrency(
      newUnitPrice,
      symbol: record.currencySymbol,
    );

    _logActivity(
      category: ActivityCategory.sale,
      action: 'Edited sale bill price',
      details:
          '${record.title}: $prevLabel -> $nextLabel (Qty ${record.quantity})',
      reason: 'Adjusted customer billing price in Sales & Analytics',
    );

    if (!mounted) return;
    _showSnack('Updated bill price for ${record.title} to $nextLabel.');
  }

  Future<void> _handleExportSalesPdf() async {
    final result = await widget.salesViewModel.exportAnalyticsPdf();
    if (result == null) return;

    _logActivity(
      category: ActivityCategory.export,
      action: 'Exported sales analytics (PDF)',
      details:
          '${widget.salesViewModel.activeScopeLabel} -> ${result.fileName}',
      reason: 'User exported PDF sales analytics report',
    );

    if (!mounted) return;
    _showSnack('Exported ${result.fileName}');
  }

  Future<T?> _pushRouteWhileCameraPaused<T>(WidgetBuilder builder) async {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    _isRouteObscured = true;
    await _stopCameraSafely();
    if (!mounted) {
      _isRouteObscured = false;
      return null;
    }
    try {
      return await Navigator.of(context)
          .push<T>(MaterialPageRoute<T>(builder: builder));
    } finally {
      _isRouteObscured = false;
      if (mounted && _shouldCameraBeActiveNow()) {
        _scheduleCameraSync(
          delay: const Duration(milliseconds: 160),
          forceRestart: true,
        );
      }
    }
  }

  Future<void> _openAddBookForm({
    String? initialIsbn,
    Book? initialBook,
    bool closeDrawer = false,
  }) async {
    if (closeDrawer) Navigator.of(context).pop();
    final bookRepo = widget.bookRepository;
    final catRepo = widget.categoryRepository;
    if (bookRepo == null || catRepo == null) return;

    _logActivity(
      category: ActivityCategory.navigation,
      action: initialBook != null
          ? 'Opened Edit Book form'
          : 'Opened Add New Book form',
      details: initialBook != null
          ? initialBook.title
          : initialIsbn != null
          ? 'Prefilled ISBN $initialIsbn'
          : 'Dynamic catalog entry',
      reason: initialBook != null
          ? 'Edit book details from Stock Inventory'
          : 'User launched dynamic book creator',
    );

    final saved = await _pushRouteWhileCameraPaused<Book>(
      (_) => BookFormView(
        viewModel: BookFormViewModel(
          bookRepository: bookRepo,
          categoryRepository: catRepo,
          activityLogRepository: widget.activityLogRepository,
          initialBook: initialBook,
          initialIsbn: initialIsbn,
        ),
      ),
    );

    if (saved != null && mounted) {
      await widget.viewModel.refreshAfterStockChange();
      await widget.stockViewModel.refreshAfterStockChange();
      if (!mounted) return;
      _showSnack(
        initialBook != null
            ? 'Updated "${saved.title}".'
            : 'Added "${saved.title}" to catalog.',
      );
    }
  }

  Future<void> _openManageCatalog() async {
    Navigator.of(context).pop();
    final bookRepo = widget.bookRepository;
    final catRepo = widget.categoryRepository;
    if (bookRepo == null || catRepo == null) return;

    _logActivity(
      category: ActivityCategory.navigation,
      action: 'Opened Manage Books',
      details: 'Accessed from hamburger Catalog menu',
      reason: 'Manage dynamic catalog entries, pricing, and quantities',
    );

    await _pushRouteWhileCameraPaused<void>(
      (_) => CatalogManagerView(
        viewModel: CatalogManagerViewModel(
          bookRepository: bookRepo,
          categoryRepository: catRepo,
          activityLogRepository: widget.activityLogRepository,
        ),
        bookRepository: bookRepo,
        categoryRepository: catRepo,
        activityLogRepository: widget.activityLogRepository,
      ),
    );

    if (mounted) {
      await widget.viewModel.refreshAfterStockChange();
      await widget.stockViewModel.refreshAfterStockChange();
    }
  }

  Future<void> _openManageCategories() async {
    Navigator.of(context).pop();
    final bookRepo = widget.bookRepository;
    final catRepo = widget.categoryRepository;
    if (bookRepo == null || catRepo == null) return;

    _logActivity(
      category: ActivityCategory.navigation,
      action: 'Opened Book Categories',
      details: 'Accessed from hamburger Catalog menu',
      reason: 'Manage dynamic book & investment categories',
    );

    await _pushRouteWhileCameraPaused<void>(
      (_) => CategoryManagerView(
        viewModel: CategoryManagerViewModel(
          categoryRepository: catRepo,
          bookRepository: bookRepo,
          activityLogRepository: widget.activityLogRepository,
        ),
      ),
    );

    if (mounted) {
      await widget.viewModel.refreshAfterStockChange();
      await widget.stockViewModel.refreshAfterStockChange();
    }
  }

  Future<void> _openActivityLogs() async {
    Navigator.of(context).pop(); // Close Drawer
    final repo = widget.activityLogRepository;
    if (repo == null) return;

    _logActivity(
      category: ActivityCategory.navigation,
      action: 'Opened Activity Logs',
      details: 'Accessed from top-left hamburger menu',
      reason: 'Inspect offline user activity history',
    );

    await _pushRouteWhileCameraPaused<void>(
      (_) => ActivityLogsView(
        viewModel: ActivityLogsViewModel(
          repository: repo,
          exportService: widget.exportService,
        ),
      ),
    );
  }

  Future<void> _showEditNameDialog() async {
    final userRepo = widget.userRepository;
    if (userRepo == null) return;
    _dismissKeyboard();

    final previousName = _activeUserName ?? '';
    final updatedName = await showDialog<String>(
      context: context,
      builder: (_) => EditNameDialog(
        initialName: previousName,
        onSave: userRepo.saveUserName,
      ),
    );

    if (updatedName != null && mounted) {
      setState(() => _activeUserName = updatedName);
      _logActivity(
        category: ActivityCategory.profile,
        action: 'Updated staff name',
        details: '"$previousName" -> "$updatedName"',
        reason: 'User saved updated name in profile dialog',
      );
      _showSnack('Staff name updated to "$updatedName".');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTabletViewport = MediaQuery.sizeOf(context).width >= 680;
    if (_lastTabletLayout != null && _lastTabletLayout != isTabletViewport) {
      _lastTabletLayout = isTabletViewport;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _shouldCameraBeActiveNow()) {
          _scheduleCameraSync(
            delay: const Duration(milliseconds: 120),
            forceRestart: true,
          );
        }
      });
    } else {
      _lastTabletLayout = isTabletViewport;
    }

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.viewModel,
        widget.stockViewModel,
        widget.salesViewModel,
      ]),
      builder: (context, _) {
        final vm = widget.viewModel;
        final stockVm = widget.stockViewModel;
        final salesVm = widget.salesViewModel;

        final isDashboardSearchActive = _isDashboardSearchActive;

        return PopScope(
          canPop: !isDashboardSearchActive,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && isDashboardSearchActive) {
              _clearSearchAndResults(unfocus: true);
            }
          },
          child: GestureDetector(
            onTap: _dismissKeyboard,
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            child: Scaffold(
              key: _scaffoldKey,
              backgroundColor: AppTheme.surfaceWarm,
              appBar: _buildAppBar(),
              drawer: _buildNavigationDrawer(),
              body: SafeArea(
                top: false,
                bottom: false,
                child: PageView(
                  key: const Key('dashboard_page_view'),
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: _onPageChanged,
                  children: [
                    _KeepAlivePage(child: _buildDashboardTab(context, vm)),
                    _KeepAlivePage(
                      child: StockInventoryView(
                        viewModel: stockVm,
                        onOpenBookDetails: (book) =>
                            _openBookDetails(book, source: 'Stock Inventory'),
                        onToggleSelection: _toggleStockSelection,
                        onAddBook:
                            widget.bookRepository != null &&
                                widget.categoryRepository != null
                            ? () => _openAddBookForm()
                            : null,
                        onEditBook:
                            widget.bookRepository != null &&
                                widget.categoryRepository != null
                            ? (book) => _openAddBookForm(initialBook: book)
                            : null,
                      ),
                    ),
                    _KeepAlivePage(
                      child: TodaysSalesView(
                        viewModel: salesVm,
                        staffName: _activeUserName,
                        onConfirmUndoSale: _handleConfirmUndoSale,
                        onEditSalePrice: _handleEditSalePrice,
                        onExportPdf: _handleExportSalesPdf,
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: _buildBottomBar(vm, stockVm, salesVm),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final textTheme = Theme.of(context).textTheme;
    final title = switch (_currentPage) {
      1 => 'Stock Inventory',
      2 => 'Sales & Analytics',
      _ => AppConstants.appName,
    };

    return AppBar(
      backgroundColor: AppTheme.cardWhite,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: Colors.black.withValues(alpha: 0.07)),
      ),
      leading: IconButton(
        key: const Key('drawer_menu_button'),
        tooltip: 'Open navigation menu',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: const Icon(Icons.menu_rounded),
        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      titleSpacing: 4,
      title: Row(
        children: [
          const AppLogo(size: 30, showShadow: false),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: IconButton.filledTonal(
            key: const Key('appbar_scanner_button'),
            onPressed: _activateScanner,
            tooltip: 'Scan ISBN barcode',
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

  Widget _buildNavigationDrawer() {
    final hasName =
        _activeUserName != null && _activeUserName!.trim().isNotEmpty;

    return Drawer(
      backgroundColor: AppTheme.surfaceWarm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(color: AppTheme.accentTeal),
            child: SafeArea(
              bottom: false,
              left: true,
              right: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AppLogo(size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppConstants.appName,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              Text(
                                AppConstants.appTagline,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (hasName) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Staff: $_activeUserName',
                              maxLines: 2,
                              softWrap: true,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          if (widget.userRepository != null)
                            TextButton.icon(
                              key: const Key('edit_name_trigger'),
                              onPressed: () {
                                Navigator.of(context).pop();
                                _showEditNameDialog();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                minimumSize: const Size(48, 48),
                              ),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Edit',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              left: true,
              right: true,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 6),
                children: [
                  ListTile(
                    visualDensity: VisualDensity.compact,
                    leading: const Icon(Icons.dashboard_rounded),
                    title: const Text('Dashboard'),
                    selected: _currentPage == 0,
                    selectedColor: AppTheme.accentTeal,
                    onTap: () {
                      Navigator.of(context).pop();
                      _switchTab(0);
                    },
                  ),
                  ListTile(
                    visualDensity: VisualDensity.compact,
                    leading: const Icon(Icons.inventory_2_rounded),
                    title: const Text('Stock Inventory'),
                    selected: _currentPage == 1,
                    selectedColor: AppTheme.accentTeal,
                    onTap: () {
                      Navigator.of(context).pop();
                      _switchTab(1);
                    },
                  ),
                  const Divider(indent: 16, endIndent: 16, height: 14),
                  const _DrawerSectionHeader(
                    key: Key('drawer_reports_group'),
                    icon: Icons.analytics_outlined,
                    title: 'Reports & Audit',
                  ),
                  ListTile(
                    key: const Key('drawer_sales_item'),
                    visualDensity: VisualDensity.compact,
                    contentPadding: const EdgeInsets.only(left: 24, right: 16),
                    leading: const Icon(Icons.insights_rounded),
                    title: const Text('Sales & Analytics'),
                    selected: _currentPage == 2,
                    selectedColor: AppTheme.accentTeal,
                    onTap: () {
                      Navigator.of(context).pop();
                      _switchTab(2);
                    },
                  ),
                  ListTile(
                    key: const Key('drawer_activity_logs_item'),
                    visualDensity: VisualDensity.compact,
                    contentPadding: const EdgeInsets.only(left: 24, right: 16),
                    leading: const Icon(Icons.history_rounded),
                    title: const Text('Activity Logs'),
                    subtitle: const Text('Offline action audit & exports'),
                    onTap: _openActivityLogs,
                  ),
                  if (widget.bookRepository != null &&
                      widget.categoryRepository != null) ...[
                    const Divider(indent: 16, endIndent: 16, height: 14),
                    const _DrawerSectionHeader(
                      key: Key('drawer_catalog_group'),
                      icon: Icons.menu_book_rounded,
                      title: 'Catalog & Categories',
                    ),
                    ListTile(
                      key: const Key('drawer_add_book_item'),
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.only(
                        left: 24,
                        right: 16,
                      ),
                      leading: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppTheme.accentTeal,
                      ),
                      title: const Text('Add New Book'),
                      subtitle: const Text('Title, ISBN-10/13, floor & qty'),
                      onTap: () => _openAddBookForm(closeDrawer: true),
                    ),
                    ListTile(
                      key: const Key('drawer_manage_books_item'),
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.only(
                        left: 24,
                        right: 16,
                      ),
                      leading: const Icon(Icons.library_books_outlined),
                      title: const Text('Manage Books'),
                      subtitle: const Text('Edit, delete & inspect costs'),
                      onTap: _openManageCatalog,
                    ),
                    ListTile(
                      key: const Key('drawer_manage_categories_item'),
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.only(
                        left: 24,
                        right: 16,
                      ),
                      leading: const Icon(Icons.category_outlined),
                      title: const Text('Book Categories'),
                      subtitle: const Text('Custom investment & book types'),
                      onTap: _openManageCategories,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab(BuildContext context, BookScannerViewModel vm) {
    final isSearchMode =
        _isSearchFocused ||
        _searchController.text.isNotEmpty ||
        vm.lookupSource == BookLookupSource.manualSearch;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 680) {
          return _buildTabletDashboardLayout(
            context,
            vm,
            constraints,
            isSearchMode: isSearchMode,
          );
        }
        return _buildMobileDashboardLayout(
          context,
          vm,
          isSearchMode: isSearchMode,
        );
      },
    );
  }

  Widget _buildMobileDashboardLayout(
    BuildContext context,
    BookScannerViewModel vm, {
    required bool isSearchMode,
  }) {
    final booksToDisplay = vm.displayedBooks;
    final isBarcodeScan = vm.lookupSource == BookLookupSource.barcodeScan;
    final showScanner = !isSearchMode;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
                      height: 270,
                      isTorchOn: vm.isTorchOn,
                      isTorchSupported: _isTorchSupported,
                      isScannerPaused: vm.isScannerPaused,
                      hasCameraError: _cameraError != null,
                      highlightPulse: _scannerPulseActive,
                      onToggleTorch: _onToggleTorch,
                      onTogglePaused: _onToggleScannerPaused,
                      preview: _buildCameraPreview(vm),
                    ),
                  ),
                ),
              if (vm.status == BookScannerStatus.idle && showScanner)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                    child: Text(
                      'Point your camera at a book’s ISBN barcode or search above to check Original MRP.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppTheme.inkSecondary),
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
                      onAddMissing:
                          vm.status == BookScannerStatus.notFound &&
                              widget.bookRepository != null &&
                              widget.categoryRepository != null
                          ? () => _openAddBookForm(
                              initialIsbn: vm.lastScannedIsbn,
                            )
                          : null,
                    ),
                  ),
                ),
              if (vm.status == BookScannerStatus.found &&
                  booksToDisplay.isNotEmpty) ...[
                _buildResultLiveRegion(booksToDisplay, vm),
                _buildBookSliverList(
                  booksToDisplay,
                  vm,
                  allowDismissSingle: isBarcodeScan,
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabletDashboardLayout(
    BuildContext context,
    BookScannerViewModel vm,
    BoxConstraints constraints, {
    required bool isSearchMode,
  }) {
    final leftPaneWidth = (constraints.maxWidth * 0.44).clamp(280.0, 420.0);
    final booksToDisplay = vm.displayedBooks;
    final isBarcodeScan = vm.lookupSource == BookLookupSource.barcodeScan;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: leftPaneWidth,
            child: Column(
              children: [
                _buildSearchBar(vm),
                const SizedBox(height: 12),
                Expanded(
                  child: _ScannerCard(
                    key: const Key('scanner_section'),
                    isTorchOn: vm.isTorchOn,
                    isTorchSupported: _isTorchSupported,
                    isScannerPaused: vm.isScannerPaused,
                    hasCameraError: _cameraError != null,
                    highlightPulse: _scannerPulseActive,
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
                        onAddMissing:
                            vm.status == BookScannerStatus.notFound &&
                                widget.bookRepository != null &&
                                widget.categoryRepository != null
                            ? () => _openAddBookForm(
                                initialIsbn: vm.lastScannedIsbn,
                              )
                            : null,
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
                    allowDismissSingle: isBarcodeScan,
                  ),
                ] else if (vm.status == BookScannerStatus.idle)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isSearchMode
                              ? 'Type ISBN, title, or author to see matching books.'
                              : 'Scan a barcode on the left or search to check Original MRP.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(color: AppTheme.inkSecondary),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultLiveRegion(List<Book> books, BookScannerViewModel vm) {
    final summary = books.length == 1
        ? '${books.first.title} by ${books.first.author}, Original MRP ${vm.formatOriginalMrpFor(books.first)}, Current Discount ${vm.formatDiscountPercentFor(books.first)}, Discounted Price ${vm.formatDiscountedPriceFor(books.first)}'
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
      onClear: () => _clearSearchAndResults(unfocus: true),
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
            discountPercent: vm.formatDiscountPercentFor(book),
            discountedPrice: vm.formatDiscountedPriceFor(book),
            hasDiscount:
                (book.appliedDiscountPercent ?? 0) > 0 &&
                book.discountedPrice != null,
            isInStock: book.isInStock,
            isSelected: vm.isBookSelected(book),
            onSelectionChanged: (_) => _toggleDashboardSelection(book),
            onTap: () => _openBookDetails(book, source: 'Dashboard'),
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
      return customBuilder(context, _handleBarcodeDetected);
    }

    if (_cameraError != null) {
      return _CameraErrorPanel(
        error: _cameraError!,
        onOpenSettings: _openAppSettings,
        onRetry: _retryCamera,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          key: _scannerWidgetKey,
          controller: _scannerController,
          placeholderBuilder: (_) => const _CameraWarmupPlaceholder(),
          onDetect: (capture) {
            for (final barcode in capture.barcodes) {
              final rawValue = barcode.rawValue;
              if (rawValue != null && rawValue.isNotEmpty) {
                _handleBarcodeDetected(rawValue);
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
        ),
        if (_isCameraResuming) const _CameraWarmupPlaceholder(),
      ],
    );
  }

  Widget _buildBottomBar(
    BookScannerViewModel vm,
    StockInventoryViewModel stockVm,
    TodaysSalesViewModel salesVm,
  ) {
    final isDashboardSelection = _currentPage == 0 && vm.hasSelection;
    final isStockSelection = _currentPage == 1 && stockVm.hasSelection;
    final showSelectionActions = isDashboardSelection || isStockSelection;

    final selectedCount = isStockSelection
        ? stockVm.selectedCount
        : vm.selectedCount;
    final canSellSelected = isStockSelection
        ? stockVm.hasInStockSelection
        : vm.hasInStockSelection;

    final todayCount = salesVm.todaysUnitsSold;
    final isKeyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (isKeyboardVisible && !showSelectionActions) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSelectionActions)
          SafeArea(
            top: false,
            bottom: false,
            child: _SelectionActionBar(
              selectedCount: selectedCount,
              canSell: canSellSelected,
              onSellSelected: () =>
                  _sellSelectedBooks(fromStockTab: isStockSelection),
              onClearSelection: isStockSelection
                  ? stockVm.clearSelection
                  : vm.clearSelection,
            ),
          ),
        if (!isKeyboardVisible)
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
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(
                      Icons.dashboard_rounded,
                      color: AppTheme.accentTeal,
                    ),
                    label: 'Dashboard',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.inventory_2_outlined),
                    selectedIcon: Icon(
                      Icons.inventory_2_rounded,
                      color: AppTheme.accentTeal,
                    ),
                    label: 'Stock',
                  ),
                  NavigationDestination(
                    tooltip: todayCount > 0
                        ? '${IndianNumberFormatter.formatInt(todayCount)} items sold today'
                        : 'Sales & Analytics',
                    icon: Badge(
                      isLabelVisible: todayCount > 0,
                      label: Semantics(
                        label:
                            '${IndianNumberFormatter.formatInt(todayCount)} items sold today',
                        child: Text(
                          IndianNumberFormatter.formatInt(todayCount),
                        ),
                      ),
                      child: const Icon(Icons.insights_outlined),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: todayCount > 0,
                      label: Semantics(
                        label:
                            '${IndianNumberFormatter.formatInt(todayCount)} items sold today',
                        child: Text(
                          IndianNumberFormatter.formatInt(todayCount),
                        ),
                      ),
                      child: const Icon(
                        Icons.insights_rounded,
                        color: AppTheme.accentTeal,
                      ),
                    ),
                    label: 'Sales',
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _DrawerSectionHeader extends StatelessWidget {
  const _DrawerSectionHeader({
    super.key,
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
        child: Row(
          children: [
            Icon(icon, size: 17, color: AppTheme.accentTeal),
            const SizedBox(width: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppTheme.accentTeal,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraWarmupPlaceholder extends StatelessWidget {
  const _CameraWarmupPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF141618),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Starting camera…',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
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
            if (showClear)
              Semantics(
                label: 'Clear search',
                button: true,
                child: IconButton(
                  key: const Key('clear_search_button'),
                  onPressed: onClear,
                  tooltip: 'Clear search',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppTheme.inkSecondary,
                  ),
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
    required this.canSell,
    required this.onSellSelected,
    required this.onClearSelection,
  });

  final int selectedCount;
  final bool canSell;
  final VoidCallback onSellSelected;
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
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${IndianNumberFormatter.formatInt(selectedCount)} selected',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppTheme.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                key: const Key('action_sell_selected'),
                onPressed: canSell ? onSellSelected : null,
                icon: const Icon(Icons.point_of_sale_rounded, size: 18),
                label: Text(canSell ? 'Mark Sold' : 'Out of Stock'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
              IconButton(
                key: const Key('action_clear_selection'),
                onPressed: onClearSelection,
                tooltip: 'Clear selection',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        ],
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
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.accentTeal.withValues(alpha: 0.1),
                ),
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  strokeCap: StrokeCap.round,
                  color: AppTheme.accentTeal,
                  backgroundColor: AppTheme.accentTeal.withValues(alpha: 0.18),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Looking up book...',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.inkPrimary,
                  fontWeight: FontWeight.w700,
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
  const _ErrorBanner({
    required this.message,
    required this.onClear,
    this.onAddMissing,
  });

  final String message;
  final VoidCallback onClear;
  final VoidCallback? onAddMissing;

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
              if (onAddMissing != null)
                TextButton(
                  key: const Key('error_banner_add_book_button'),
                  onPressed: onAddMissing,
                  child: const Text('Add Book'),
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
    required this.isTorchSupported,
    required this.isScannerPaused,
    required this.hasCameraError,
    this.highlightPulse = false,
    required this.onToggleTorch,
    required this.onTogglePaused,
    required this.preview,
  });

  final double? height;
  final bool isTorchOn;
  final bool isTorchSupported;
  final bool isScannerPaused;
  final bool hasCameraError;
  final bool highlightPulse;
  final VoidCallback onToggleTorch;
  final VoidCallback onTogglePaused;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final torchEnabled = !isScannerPaused && isTorchSupported;
    final torchTooltip = isScannerPaused
        ? 'Flash unavailable while paused'
        : !isTorchSupported
        ? 'Flash unavailable on this camera'
        : (isTorchOn ? 'Turn off flash' : 'Turn on flash');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: height,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(24),
        border: highlightPulse
            ? Border.all(color: AppTheme.highlightAmber, width: 3)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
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
                    tooltip: isScannerPaused ? 'Resume camera' : 'Pause camera',
                    onPressed: onTogglePaused,
                  ),
                  const SizedBox(width: 6),
                  _OverlayCircleButton(
                    key: const Key('torch_toggle_button'),
                    icon: isTorchOn
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                    tooltip: torchTooltip,
                    onPressed: torchEnabled ? onToggleTorch : null,
                  ),
                ],
              ),
            ),
        ],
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
