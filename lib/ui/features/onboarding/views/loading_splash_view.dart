import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/store_loading_indicator.dart';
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
        backgroundColor: const Color(0xFF0E2933),
        body: StoreOnboardingBackdrop(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 48).clamp(0, 2000),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const BrandedOrbitalLoader(
                                size: 132,
                                semanticsLabel: 'Loading scanner',
                                child: AppLogo(size: 80, showShadow: false),
                              ),
                              const SizedBox(height: 24),
                              Semantics(
                                header: true,
                                child: Text(
                                  widget.viewModel.greetingText,
                                  textAlign: TextAlign.center,
                                  style: textTheme.headlineSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 16,
                                      color: AppTheme.highlightAmber,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        'Starting ISBN barcode scanner...',
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: SizedBox(
                                  width: 170,
                                  height: 5,
                                  child: LinearProgressIndicator(
                                    color: AppTheme.highlightAmber,
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.16,
                                    ),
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
