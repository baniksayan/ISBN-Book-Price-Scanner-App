import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_theme.dart';

/// Atmospheric multi-stop deep teal backdrop with soft ambient radial glows
/// shared across onboarding splash and loading transitions.
class StoreOnboardingBackdrop extends StatelessWidget {
  /// Creates a [StoreOnboardingBackdrop].
  const StoreOnboardingBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E2933), Color(0xFF173D4C), AppTheme.accentTeal],
          stops: [0.0, 0.48, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: IgnorePointer(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFBBF24).withValues(alpha: 0.14),
                      const Color(0x00FBBF24),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: IgnorePointer(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF5EEAD4).withValues(alpha: 0.14),
                      const Color(0x005EEAD4),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Rotating circular orbital ring framing the central brand emblem on the
/// startup loading transition screen.
class BrandedOrbitalLoader extends StatefulWidget {
  /// Creates a [BrandedOrbitalLoader].
  const BrandedOrbitalLoader({
    super.key,
    required this.child,
    this.size = 136,
    this.semanticsLabel = 'Loading scanner',
  });

  final Widget child;
  final double size;
  final String semanticsLabel;

  @override
  State<BrandedOrbitalLoader> createState() => _BrandedOrbitalLoaderState();
}

class _BrandedOrbitalLoaderState extends State<BrandedOrbitalLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticsLabel,
      liveRegion: true,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: Container(
                width: widget.size - 14,
                height: widget.size - 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
              ),
            ),
            ExcludeSemantics(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    size: Size.square(widget.size),
                    painter: _OrbitalArcPainter(progress: _controller.value),
                  );
                },
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _OrbitalArcPainter extends CustomPainter {
  const _OrbitalArcPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide / 2) - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = Colors.white.withValues(alpha: 0.14);
    canvas.drawCircle(center, radius, trackPaint);

    final startAngle = (progress * 2 * math.pi) - (math.pi / 2);
    const sweepAngle = math.pi * 1.35;

    final sweepPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: GradientRotation(startAngle),
        colors: [
          Colors.white.withValues(alpha: 0.0),
          const Color(0xFF5EEAD4).withValues(alpha: 0.85),
          const Color(0xFFFBBF24),
        ],
        stops: const [0.0, 0.45, 0.72],
      ).createShader(rect);

    canvas.drawArc(rect, startAngle, sweepAngle, false, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant _OrbitalArcPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// Framed circular loading indicator state for inventory, catalog, sales, and
/// activity log views when fetching or updating offline records.
class StoreLoadingState extends StatelessWidget {
  /// Creates a [StoreLoadingState].
  const StoreLoadingState({
    super.key,
    required this.message,
    this.subtitle,
    this.semanticsLabel,
  });

  final String message;
  final String? subtitle;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          container: true,
          liveRegion: true,
          label: semanticsLabel ?? message,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            decoration: BoxDecoration(
              color: AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.black.withValues(alpha: 0.07)),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentTeal.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.accentTeal.withValues(alpha: 0.08),
                    border: Border.all(
                      color: AppTheme.accentTeal.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.4,
                          strokeCap: StrokeCap.round,
                          color: AppTheme.accentTeal,
                          backgroundColor: AppTheme.accentTeal.withValues(
                            alpha: 0.15,
                          ),
                        ),
                      ),
                      const ExcludeSemantics(
                        child: Icon(
                          Icons.menu_book_rounded,
                          size: 18,
                          color: AppTheme.accentTeal,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: textTheme.titleSmall?.copyWith(
                    color: AppTheme.inkPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.inkSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
