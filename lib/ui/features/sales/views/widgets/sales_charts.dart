import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../domain/models/sales_analytics.dart';
import '../../../../core/app_theme.dart';
import '../../../../core/formatters/indian_number_formatter.dart';

/// Smooth cubic-Bezier wave chart visualizing daily copies sold over time.
class SalesTrendWaveChart extends StatelessWidget {
  /// Creates a [SalesTrendWaveChart].
  const SalesTrendWaveChart({super.key, required this.points});

  final List<DailySalesPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    final maxCopies = points.fold<int>(1, (m, p) => math.max(m, p.copiesSold));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Daily Sales Wave',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Copies sold across active days',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppTheme.inkSecondary),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 140,
              width: double.infinity,
              child: CustomPaint(
                key: const Key('sales_wave_chart'),
                painter: _WaveChartPainter(
                  points: points,
                  maxValue: maxCopies.toDouble(),
                  lineColor: AppTheme.accentTeal,
                  accentColor: AppTheme.highlightAmber,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _shortDate(points.first.date),
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppTheme.inkSecondary),
                ),
                Text(
                  'Peak: ${IndianNumberFormatter.formatInt(maxCopies)} ${maxCopies == 1 ? 'copy' : 'copies'}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppTheme.accentTeal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (points.length > 1)
                  Text(
                    _shortDate(points.last.date),
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppTheme.inkSecondary),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _shortDate(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]}';
  }
}

class _WaveChartPainter extends CustomPainter {
  const _WaveChartPainter({
    required this.points,
    required this.maxValue,
    required this.lineColor,
    required this.accentColor,
  });

  final List<DailySalesPoint> points;
  final double maxValue;
  final Color lineColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalPad = 14.0;
    const topPad = 14.0;
    const bottomPad = 14.0;

    final chartW = math.max(1.0, size.width - horizontalPad * 2);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = topPad + (chartH * i / 2);
      canvas.drawLine(
        Offset(horizontalPad, y),
        Offset(size.width - horizontalPad, y),
        gridPaint,
      );
    }

    final coords = <Offset>[];
    if (points.length == 1) {
      final y = topPad + chartH * (1 - points.first.copiesSold / maxValue);
      coords.add(Offset(horizontalPad, y));
      coords.add(Offset(size.width / 2, y));
      coords.add(Offset(size.width - horizontalPad, y));
    } else {
      for (var i = 0; i < points.length; i++) {
        final x = horizontalPad + (chartW * i / (points.length - 1));
        final ratio = (points[i].copiesSold / maxValue).clamp(0.0, 1.0);
        final y = topPad + chartH * (1 - ratio);
        coords.add(Offset(x, y));
      }
    }

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 0; i < coords.length - 1; i++) {
      final p0 = coords[i];
      final p1 = coords[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(coords.last.dx, topPad + chartH)
      ..lineTo(coords.first.dx, topPad + chartH)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);

    final dotPoints = points.length == 1 ? [coords[1]] : coords;
    for (final pt in dotPoints) {
      canvas.drawCircle(pt, 5.5, Paint()..color = Colors.white);
      canvas.drawCircle(pt, 3.8, Paint()..color = accentColor);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveChartPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.maxValue != maxValue;
  }
}

/// Visualizes sales distribution across times of day and highlights peak hour.
class TimeOfDaySalesChart extends StatelessWidget {
  /// Creates a [TimeOfDaySalesChart].
  const TimeOfDaySalesChart({
    super.key,
    required this.buckets,
    required this.peakHourLabel,
  });

  final List<TimeOfDayBucket> buckets;
  final String? peakHourLabel;

  @override
  Widget build(BuildContext context) {
    if (buckets.isEmpty) return const SizedBox.shrink();
    final maxCount = buckets.fold<int>(1, (m, b) => math.max(m, b.copiesSold));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Customer Purchase Times',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (peakHourLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.highlightAmber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Peak: $peakHourLabel',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppTheme.accentAmber,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < buckets.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _HorizontalBarRow(
                label: '${buckets[i].label} (${buckets[i].hourRangeLabel})',
                valueLabel: IndianNumberFormatter.formatInt(
                  buckets[i].copiesSold,
                ),
                ratio: (buckets[i].copiesSold / maxCount).clamp(0.0, 1.0),
                barColor: AppTheme.accentTeal,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Visualizes top-selling books by copies sold.
class TopBooksChart extends StatelessWidget {
  /// Creates a [TopBooksChart].
  const TopBooksChart({super.key, required this.topBooks});

  final List<BookSalesStat> topBooks;

  @override
  Widget build(BuildContext context) {
    if (topBooks.isEmpty) return const SizedBox.shrink();
    final items = topBooks.take(5).toList(growable: false);
    final maxCopies = items.fold<int>(1, (m, b) => math.max(m, b.copiesSold));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Top Selling Books',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _HorizontalBarRow(
                label: items[i].title,
                valueLabel:
                    '${IndianNumberFormatter.formatInt(items[i].copiesSold)} ${items[i].copiesSold == 1 ? 'copy' : 'copies'}',
                ratio: (items[i].copiesSold / maxCopies).clamp(0.0, 1.0),
                barColor: i == 0 ? AppTheme.accentAmber : AppTheme.accentTeal,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HorizontalBarRow extends StatelessWidget {
  const _HorizontalBarRow({
    required this.label,
    required this.valueLabel,
    required this.ratio,
    required this.barColor,
  });

  final String label;
  final String valueLabel;
  final double ratio;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueLabel,
              style: textTheme.labelMedium?.copyWith(
                color: AppTheme.inkSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: AppTheme.surfaceWarm,
            color: barColor,
          ),
        ),
      ],
    );
  }
}
