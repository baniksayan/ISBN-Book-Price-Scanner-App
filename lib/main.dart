import 'package:flutter/material.dart';

import 'data/repositories/book_repository.dart';
import 'data/repositories/sales_repository.dart';
import 'data/repositories/user_repository.dart';
import 'data/services/app_settings_service.dart';
import 'data/services/book_inventory_service.dart';
import 'data/services/sales_service.dart';
import 'data/services/user_preferences_service.dart';
import 'ui/core/app_constants.dart';
import 'ui/core/app_theme.dart';
import 'ui/features/book_scanner/view_models/book_scanner_view_model.dart';
import 'ui/features/book_scanner/views/main_dashboard_view.dart';
import 'ui/features/onboarding/view_models/loading_splash_view_model.dart';
import 'ui/features/onboarding/view_models/name_login_view_model.dart';
import 'ui/features/onboarding/view_models/splash_view_model.dart';
import 'ui/features/onboarding/views/loading_splash_view.dart';
import 'ui/features/onboarding/views/name_login_view.dart';
import 'ui/features/onboarding/views/splash_view.dart';
import 'ui/features/sales/view_models/todays_sales_view_model.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final inventoryService = LocalBookInventoryService();
  final bookRepository = BookRepository(inventoryService: inventoryService);
  final scannerViewModel = BookScannerViewModel(bookRepository: bookRepository);

  final salesService = SharedPreferencesSalesService();
  final salesRepository = SalesRepository(
    salesService: salesService,
    bookRepository: bookRepository,
  );
  final todaysSalesViewModel = TodaysSalesViewModel(
    salesRepository: salesRepository,
  );

  final userPreferencesService = SharedPreferencesUserService();
  final userRepository = UserRepository(
    preferencesService: userPreferencesService,
  );

  runApp(
    BookStoreApp(
      scannerViewModel: scannerViewModel,
      todaysSalesViewModel: todaysSalesViewModel,
      userRepository: userRepository,
      appSettingsService: PlatformAppSettingsService(),
    ),
  );
}

/// Root widget coordinating Splash -> (Login) -> Loading -> Main Dashboard.
class BookStoreApp extends StatelessWidget {
  /// Creates a [BookStoreApp].
  const BookStoreApp({
    super.key,
    required this.scannerViewModel,
    required this.todaysSalesViewModel,
    required this.userRepository,
    this.appSettingsService,
    this.splashDuration = AppConstants.defaultSplashDuration,
    this.loadingDuration = AppConstants.defaultLoadingDuration,
    this.cameraPreviewBuilder,
  });

  final BookScannerViewModel scannerViewModel;
  final TodaysSalesViewModel todaysSalesViewModel;
  final UserRepository userRepository;
  final AppSettingsService? appSettingsService;
  final Duration splashDuration;
  final Duration loadingDuration;
  final CameraPreviewBuilder? cameraPreviewBuilder;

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
          viewModel: scannerViewModel,
          salesViewModel: todaysSalesViewModel,
          userName: userName,
          userRepository: userRepository,
          appSettingsService: appSettingsService,
          cameraPreviewBuilder: cameraPreviewBuilder,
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
              loadingDuration: loadingDuration,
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
            viewModel: NameLoginViewModel(userRepository: userRepository),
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
            userRepository: userRepository,
            splashDuration: splashDuration,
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
