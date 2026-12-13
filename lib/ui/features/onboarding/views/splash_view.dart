import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_constants.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/splash_view_model.dart';

/// Initial splash screen displaying the app logo and branding before routing
/// to either the name login screen or the returning-user loading screen.
class SplashView extends StatefulWidget {
  /// Creates a [SplashView].
  const SplashView({
    super.key,
    required this.viewModel,
    required this.onRouteToLogin,
    required this.onRouteToLoading,
  });

  final SplashViewModel viewModel;
  final VoidCallback onRouteToLogin;
  final void Function(String userName) onRouteToLoading;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  bool _navigated = false;
  late final AnimationController _introController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOut,
    );
    _scaleAnimation = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _introController, curve: Curves.easeOutCubic),
    );
    _introController.forward();

    widget.viewModel.addListener(_handleViewModelUpdate);
    widget.viewModel.initialize();
  }

  @override
  void dispose() {
    _introController.dispose();
    widget.viewModel.removeListener(_handleViewModelUpdate);
    super.dispose();
  }

  void _handleViewModelUpdate() {
    if (_navigated || !mounted) return;
    final destination = widget.viewModel.destination;
    if (destination == null) return;

    _navigated = true;
    switch (destination) {
      case SplashDestination.login:
        widget.onRouteToLogin();
      case SplashDestination.loading:
        final userName = widget.viewModel.savedUserName;
        if (userName != null) {
          widget.onRouteToLoading(userName);
        } else {
          widget.onRouteToLogin();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E2933),
        body: StoreOnboardingBackdrop(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 48).clamp(0, 2000),
                    ),
                    child: Center(
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: ScaleTransition(
                          scale: _scaleAnimation,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.08),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.24,
                                      ),
                                      blurRadius: 28,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: const AppLogo(
                                  size: 108,
                                  showShadow: false,
                                ),
                              ),
                              const SizedBox(height: 26),
                              Semantics(
                                header: true,
                                child: Text(
                                  AppConstants.appName,
                                  textAlign: TextAlign.center,
                                  style: textTheme.headlineMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                                ),
                                child: Text(
                                  AppConstants.appTagline,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
