import 'package:flutter/material.dart';

/// Translucent camera overlay highlighting the ISBN barcode scanning target.
class ScannerOverlay extends StatelessWidget {
  /// Creates a [ScannerOverlay].
  const ScannerOverlay({super.key});

  static const Color _highlightColor = Color(0xFFF59E0B);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth * 0.78).clamp(200.0, 320.0);
          final height = (constraints.maxHeight * 0.50).clamp(108.0, 172.0);
          final centerY = constraints.maxHeight * 0.56;
          final frameTop = centerY - (height / 2);

          return Stack(
            children: [
              CustomPaint(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                painter: _ScannerCutoutPainter(
                  cutoutRect: Rect.fromCenter(
                    center: Offset(constraints.maxWidth / 2, centerY),
                    width: width,
                    height: height,
                  ),
                  borderRadius: 18,
                  bracketColor: _highlightColor,
                ),
              ),
              Positioned(
                top: 14,
                left: 14,
                right: 112,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    key: const Key('scan_guide_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _highlightColor.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 15,
                          color: _highlightColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Point ISBN barcode inside frame',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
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
              Positioned(
                top: frameTop,
                left: (constraints.maxWidth - width) / 2,
                width: width,
                height: height,
                child: Center(
                  key: const Key('scanner_target_area'),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: _highlightColor.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: _highlightColor.withValues(alpha: 0.55),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScannerCutoutPainter extends CustomPainter {
  const _ScannerCutoutPainter({
    required this.cutoutRect,
    required this.borderRadius,
    required this.bracketColor,
  });

  final Rect cutoutRect;
  final double borderRadius;
  final Color bracketColor;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final cutoutRRect = RRect.fromRectAndRadius(
      cutoutRect,
      Radius.circular(borderRadius),
    );

    final cutoutPath = Path()..addRRect(cutoutRRect);

    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black.withValues(alpha: 0.56),
    );

    canvas.drawRRect(
      cutoutRRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final bracketPaint = Paint()
      ..color = bracketColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    const cornerLen = 26.0;
    final left = cutoutRect.left;
    final right = cutoutRect.right;
    final top = cutoutRect.top;
    final bottom = cutoutRect.bottom;
    final r = borderRadius;

    final corners = Path()
      // Top-left
      ..moveTo(left, top + cornerLen)
      ..lineTo(left, top + r)
      ..arcToPoint(Offset(left + r, top), radius: Radius.circular(r))
      ..lineTo(left + cornerLen, top)
      // Top-right
      ..moveTo(right - cornerLen, top)
      ..lineTo(right - r, top)
      ..arcToPoint(Offset(right, top + r), radius: Radius.circular(r))
      ..lineTo(right, top + cornerLen)
      // Bottom-right
      ..moveTo(right, bottom - cornerLen)
      ..lineTo(right, bottom - r)
      ..arcToPoint(Offset(right - r, bottom), radius: Radius.circular(r))
      ..lineTo(right - cornerLen, bottom)
      // Bottom-left
      ..moveTo(left + cornerLen, bottom)
      ..lineTo(left + r, bottom)
      ..arcToPoint(Offset(left, bottom - r), radius: Radius.circular(r))
      ..lineTo(left, bottom - cornerLen);

    canvas.drawPath(corners, bracketPaint);
  }

  @override
  bool shouldRepaint(covariant _ScannerCutoutPainter oldDelegate) {
    return oldDelegate.cutoutRect != cutoutRect ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.bracketColor != bracketColor;
  }
}
