import 'package:flutter/material.dart';

import 'data/repositories/activity_log_repository.dart';
import 'data/repositories/book_repository.dart';
import 'data/repositories/category_repository.dart';
import 'data/repositories/sales_repository.dart';
import 'data/repositories/user_repository.dart';
import 'data/services/activity_log_service.dart';
import 'data/services/app_settings_service.dart';
import 'data/services/book_category_service.dart';
import 'data/services/book_inventory_service.dart';
import 'data/services/export_service.dart';
import 'data/services/sales_service.dart';
import 'data/services/user_preferences_service.dart';
import 'ui/core/app_constants.dart';
import 'ui/core/app_theme.dart';
import 'ui/core/responsive/device_orientation_policy.dart';
import 'ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'ui/features/book_scanner/views/main_dashboard_view.dart';
import 'ui/features/onboarding/view_models/loading_splash_view_model.dart';
import 'ui/features/onboarding/view_models/name_login_view_model.dart';
import 'ui/features/onboarding/view_models/splash_view_model.dart';
import 'ui/features/onboarding/views/loading_splash_view.dart';
import 'ui/features/onboarding/views/name_login_view.dart';
import 'ui/features/onboarding/views/splash_view.dart';
import 'ui/features/sales/view_models/todays_sales_view_model.dart';
import 'ui/features/stock/view_models/stock_inventory_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceOrientationPolicy.applyForCurrentDisplay();

  final inventoryService = FileBookInventoryService();
  final bookRepository = BookRepository(inventoryService: inventoryService);
  final categoryRepository = CategoryRepository(
    categoryService: SharedPreferencesCategoryService(),
  );
  final scannerViewModel = BookScannerViewModel(bookRepository: bookRepository);
  final stockViewModel = StockInventoryViewModel(
    bookRepository: bookRepository,
    categoryRepository: categoryRepository,
  );

  final exportService = LocalExportService();
  final salesService = SharedPreferencesSalesService();
  final salesRepository = SalesRepository(
    salesService: salesService,
    bookRepository: bookRepository,
  );
  final todaysSalesViewModel = TodaysSalesViewModel(
    salesRepository: salesRepository,
    exportService: exportService,
  );

  final activityLogRepository = ActivityLogRepository(
    logService: FileActivityLogService(),
  );

  final userPreferencesService = SharedPreferencesUserService();
  final userRepository = UserRepository(
    preferencesService: userPreferencesService,
  );

  runApp(
    BookStoreApp(
      scannerViewModel: scannerViewModel,
      stockViewModel: stockViewModel,
      todaysSalesViewModel: todaysSalesViewModel,
      bookRepository: bookRepository,
      categoryRepository: categoryRepository,
      activityLogRepository: activityLogRepository,
      exportService: exportService,
      userRepository: userRepository,
      appSettingsService: PlatformAppSettingsService(),
    ),
  );
}

/// Root widget coordinating orientation policy and
/// Splash -> (Login) -> Loading -> 3-Tab Main Dashboard.
class BookStoreApp extends StatefulWidget {
  /// Creates a [BookStoreApp].
  const BookStoreApp({
    super.key,
    required this.scannerViewModel,
    required this.stockViewModel,
    required this.todaysSalesViewModel,
    required this.userRepository,
    this.bookRepository,
    this.categoryRepository,
    this.activityLogRepository,
    this.exportService,
    this.appSettingsService,
    this.enforceOrientationPolicy = true,
    this.splashDuration = AppConstants.defaultSplashDuration,
    this.loadingDuration = AppConstants.defaultLoadingDuration,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel scannerViewModel;
  final StockInventoryViewModel stockViewModel;
  final TodaysSalesViewModel todaysSalesViewModel;
  final UserRepository userRepository;
  final BookRepository? bookRepository;
  final CategoryRepository? categoryRepository;
  final ActivityLogRepository? activityLogRepository;
  final ExportService? exportService;
  final AppSettingsService? appSettingsService;
  final bool enforceOrientationPolicy;
  final Duration splashDuration;
  final Duration loadingDuration;
  final CameraPreviewBuilder? cameraPreviewBuilder;

  @override
  State<BookStoreApp> createState() => _BookStoreAppState();
}

class _BookStoreAppState extends State<BookStoreApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.enforceOrientationPolicy) {
      DeviceOrientationPolicy.applyForCurrentDisplay();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (widget.enforceOrientationPolicy) {
      DeviceOrientationPolicy.applyForCurrentDisplay();
    }
  }

  PageRoute<void> _fadeRoute(Widget child) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => child,
      transitionsBuilder: (_, animation, _, page) {
        return FadeTransition(opacity: animation, child: page);
      },
    );
  }

  void _navigateToDashboard(BuildContext context, String userName) {
    Navigator.of(context).pushReplacement(
      _fadeRoute(
        MainDashboardView(
          viewModel: widget.scannerViewModel,
          stockViewModel: widget.stockViewModel,
          salesViewModel: widget.todaysSalesViewModel,
          bookRepository: widget.bookRepository,
          categoryRepository: widget.categoryRepository,
          activityLogRepository: widget.activityLogRepository,
          exportService: widget.exportService,
          userName: userName,
          userRepository: widget.userRepository,
          appSettingsService: widget.appSettingsService,
          cameraPreviewBuilder: widget.cameraPreviewBuilder,
        ),
      ),
    );
  }

  void _navigateToLoading(
    BuildContext context, {
    required String userName,
    required bool isReturningUser,
  }) {
    Navigator.of(context).pushReplacement(
      _fadeRoute(
        Builder(
          builder: (loadingContext) => LoadingSplashView(
            viewModel: LoadingSplashViewModel(
              userName: userName,
              isReturningUser: isReturningUser,
              loadingDuration: widget.loadingDuration,
            ),
            onReady: (name) => _navigateToDashboard(loadingContext, name),
          ),
        ),
      ),
    );
  }

  void _navigateToLogin(BuildContext context) {
    Navigator.of(context).pushReplacement(
      _fadeRoute(
        Builder(
          builder: (loginContext) => NameLoginView(
            viewModel: NameLoginViewModel(
              userRepository: widget.userRepository,
            ),
            onNameSaved: (savedName) => _navigateToLoading(
              loginContext,
              userName: savedName,
              isReturningUser: false,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Builder(
        builder: (splashContext) => SplashView(
          viewModel: SplashViewModel(
            userRepository: widget.userRepository,
            splashDuration: widget.splashDuration,
          ),
          onRouteToLogin: () => _navigateToLogin(splashContext),
          onRouteToLoading: (userName) => _navigateToLoading(
            splashContext,
            userName: userName,
            isReturningUser: true,
          ),
        ),
      ),
    );
  }
}
