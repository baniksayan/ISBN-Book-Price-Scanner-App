import 'package:flutter/material.dart';

import '../../../core/app_constants.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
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

class _SplashViewState extends State<SplashView> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_handleViewModelUpdate);
    widget.viewModel.initialize();
  }

  @override
  void dispose() {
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

    return Scaffold(
      backgroundColor: AppTheme.accentTeal,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const AppLogo(size: 112),
                const SizedBox(height: 24),
                Text(
                  AppConstants.appName,
                  style: textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppConstants.appTagline,
                  style: textTheme.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
