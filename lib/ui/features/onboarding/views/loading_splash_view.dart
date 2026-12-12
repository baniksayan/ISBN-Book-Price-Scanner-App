import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../view_models/loading_splash_view_model.dart';

/// Short loading screen shown before entering the main dashboard.
class LoadingSplashView extends StatefulWidget {
  /// Creates a [LoadingSplashView].
  const LoadingSplashView({
    super.key,
    required this.viewModel,
    required this.onReady,
  });

  final LoadingSplashViewModel viewModel;
  final void Function(String userName) onReady;

  @override
  State<LoadingSplashView> createState() => _LoadingSplashViewState();
}

class _LoadingSplashViewState extends State<LoadingSplashView> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_handleViewModelUpdate);
    widget.viewModel.startLoading();
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_handleViewModelUpdate);
    super.dispose();
  }

  void _handleViewModelUpdate() {
    if (_navigated || !mounted) return;
    if (!widget.viewModel.isReady) return;

    _navigated = true;
    widget.onReady(widget.viewModel.userName);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.accentTeal,
        body: SafeArea(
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
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const AppLogo(size: 88),
                        const SizedBox(height: 24),
                        Semantics(
                          header: true,
                          child: Text(
                            widget.viewModel.greetingText,
                            textAlign: TextAlign.center,
                            style: textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Starting ISBN barcode scanner...',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 28),
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppTheme.highlightAmber,
                            semanticsLabel: 'Loading scanner',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
