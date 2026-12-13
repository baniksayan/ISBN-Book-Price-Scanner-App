import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../domain/models/sales_analytics.dart';
import '../../../../core/app_theme.dart';
import '../../../../core/formatters/indian_number_formatter.dart';

enum _MarketMetric { revenue, copies }

/// Interactive financial stock-market style chart visualizing daily sales
/// revenue (`₹`) and copy volume with Y-axis scaling, dashed crosshair scrubbing,
/// trend delta pill, and bottom volume mini-bars.
class SalesTrendWaveChart extends StatefulWidget {
  /// Creates a [SalesTrendWaveChart].
  const SalesTrendWaveChart({
    super.key,
    required this.points,
    this.subtitle = 'Financial trend across active days',
    this.currencySymbol = '₹',
  });

  final List<DailySalesPoint> points;
  final String subtitle;
  final String currencySymbol;

  @override
  State<SalesTrendWaveChart> createState() => _SalesTrendWaveChartState();
}

class _SalesTrendWaveChartState extends State<SalesTrendWaveChart> {
  _MarketMetric _metric = _MarketMetric.revenue;
  int? _inspectedIndex;

  @override
  void didUpdateWidget(covariant SalesTrendWaveChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_inspectedIndex != null && _inspectedIndex! >= widget.points.length) {
      _inspectedIndex = null;
    }
  }

  double _metricValue(DailySalesPoint p) => _metric == _MarketMetric.revenue
      ? p.verifiedRevenue
      : p.copiesSold.toDouble();

  String _formatMetricValue(double value) {
    if (_metric == _MarketMetric.revenue) {
      return IndianNumberFormatter.formatCurrency(
        value,
        symbol: widget.currencySymbol,
      );
    }
    final count = value.round();
    return '${IndianNumberFormatter.formatInt(count)} ${count == 1 ? 'copy' : 'copies'}';
  }

  void _updateScrubPosition(Offset localPosition, double chartWidth) {
    final points = widget.points;
    if (points.length <= 1) {
      setState(() => _inspectedIndex = points.isEmpty ? null : 0);
      return;
    }
    const leftAxisReserve = 52.0;
    const rightPad = 14.0;
    final plotWidth = math.max(1.0, chartWidth - leftAxisReserve - rightPad);
    final relX = (localPosition.dx - leftAxisReserve).clamp(0.0, plotWidth);
    final idx = ((relX / plotWidth) * (points.length - 1)).round().clamp(
      0,
      points.length - 1,
    );
    if (_inspectedIndex != idx) {
      setState(() => _inspectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    final textTheme = Theme.of(context).textTheme;
    final activeIdx = (_inspectedIndex ?? (points.length - 1)).clamp(
      0,
      points.length - 1,
    );
    final activePoint = points[activeIdx];
    final activeValue = _metricValue(activePoint);

    final prevValue = activeIdx > 0
        ? _metricValue(points[activeIdx - 1])
        : null;
    final double? delta = prevValue != null ? activeValue - prevValue : null;
    final bool isPositiveOrFlat = (delta ?? 0) >= 0;

    final rawMax = points.fold<double>(
      0.0,
      (m, p) => math.max(m, _metricValue(p)),
    );
    final maxY = _niceAxisCeiling(rawMax);
    final maxCopies = points.fold<int>(1, (m, p) => math.max(m, p.copiesSold));

    final isBullish =
        points.length == 1 ||
        _metricValue(points.last) >= _metricValue(points.first);
    final lineColor = isBullish ? AppTheme.successGreen : AppTheme.accentTeal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Daily Sales Market Chart',
                        style: textTheme.titleMedium?.copyWith(
                          color: AppTheme.inkPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
                SegmentedButton<_MarketMetric>(
                  key: const Key('market_chart_metric_toggle'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment<_MarketMetric>(
                      value: _MarketMetric.revenue,
                      label: Text('Revenue'),
                    ),
                    ButtonSegment<_MarketMetric>(
                      value: _MarketMetric.copies,
                      label: Text('Volume'),
                    ),
                  ],
                  selected: {_metric},
                  onSelectionChanged: (selection) {
                    setState(() => _metric = selection.first);
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatMetricValue(activeValue),
                        key: const Key('market_chart_active_value'),
                        style: textTheme.headlineSmall?.copyWith(
                          color: AppTheme.inkPrimary,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_shortDate(activePoint.date)} • ${IndianNumberFormatter.formatInt(activePoint.copiesSold)} ${activePoint.copiesSold == 1 ? 'copy' : 'copies'} sold',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppTheme.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (delta != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (isPositiveOrFlat
                                  ? AppTheme.successGreen
                                  : AppTheme.dangerRed)
                              .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPositiveOrFlat
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          size: 16,
                          color: isPositiveOrFlat
                              ? AppTheme.successGreenText
                              : AppTheme.dangerRed,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${delta >= 0 ? '+' : '-'}${_formatMetricValue(delta.abs())}',
                          style: textTheme.labelSmall?.copyWith(
                            color: isPositiveOrFlat
                                ? AppTheme.successGreenText
                                : AppTheme.dangerRed,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _updateScrubPosition(
                    d.localPosition,
                    constraints.maxWidth,
                  ),
                  onHorizontalDragStart: (d) => _updateScrubPosition(
                    d.localPosition,
                    constraints.maxWidth,
                  ),
                  onHorizontalDragUpdate: (d) => _updateScrubPosition(
                    d.localPosition,
                    constraints.maxWidth,
                  ),
                  child: SizedBox(
                    height: 196,
                    width: double.infinity,
                    child: CustomPaint(
                      key: const Key('sales_wave_chart'),
                      painter: _FinancialMarketPainter(
                        points: points,
                        values: points
                            .map(_metricValue)
                            .toList(growable: false),
                        maxY: maxY,
                        maxCopies: maxCopies,
                        selectedIndex: _inspectedIndex ?? activeIdx,
                        hasExplicitSelection: _inspectedIndex != null,
                        lineColor: lineColor,
                        volumeColor: AppTheme.accentTeal,
                        currencySymbol: widget.currencySymbol,
                        isRevenue: _metric == _MarketMetric.revenue,
                        textDirection: Directionality.of(context),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _shortDate(points.first.date),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppTheme.inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (points.length >= 3)
                  Text(
                    _shortDate(points[points.length ~/ 2].date),
                    style: textTheme.labelSmall?.copyWith(
                      color: AppTheme.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Text(
                  points.length == 1
                      ? 'Tap point to inspect'
                      : _shortDate(points.last.date),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppTheme.inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static double _niceAxisCeiling(double rawMax) {
    if (rawMax <= 0) return 100;
    final padded = rawMax * 1.16;
    if (padded <= 10) return padded.ceilToDouble();
    final magnitude = math
        .pow(10, (math.log(padded) / math.ln10).floor())
        .toDouble();
    final step = magnitude / 2;
    return (padded / step).ceilToDouble() * step;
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
    final day = d.day.toString().padLeft(2, '0');
    return '$day ${months[d.month - 1]}';
  }
}

class _FinancialMarketPainter extends CustomPainter {
  const _FinancialMarketPainter({
    required this.points,
    required this.values,
    required this.maxY,
    required this.maxCopies,
    required this.selectedIndex,
    required this.hasExplicitSelection,
    required this.lineColor,
    required this.volumeColor,
    required this.currencySymbol,
    required this.isRevenue,
    required this.textDirection,
  });

  final List<DailySalesPoint> points;
  final List<double> values;
  final double maxY;
  final int maxCopies;
  final int selectedIndex;
  final bool hasExplicitSelection;
  final Color lineColor;
  final Color volumeColor;
  final String currencySymbol;
  final bool isRevenue;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 52.0;
    const rightPad = 14.0;
    const topPad = 14.0;
    const bottomPad = 12.0;

    final plotW = math.max(1.0, size.width - leftPad - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);
    final baselineY = topPad + plotH;

    // 1. Horizontal dashed gridlines & Y-axis labels (0%, 50%, 100%)
    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..strokeWidth = 1;

    for (var i = 0; i <= 2; i++) {
      final ratio = i / 2.0;
      final y = baselineY - (plotH * ratio);
      _drawDashedLine(
        canvas,
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
        dashWidth: 4,
        gapWidth: 4,
      );

      final tickVal = maxY * ratio;
      final label = isRevenue
          ? _compactCurrency(tickVal, currencySymbol)
          : IndianNumberFormatter.formatInt(tickVal.round());
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: AppTheme.inkSecondary.withValues(alpha: 0.9),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: textDirection,
      )..layout(maxWidth: leftPad - 6);
      tp.paint(canvas, Offset(leftPad - tp.width - 8, y - tp.height / 2));
    }

    // 2. Compute coordinates
    final coords = <Offset>[];
    if (points.length == 1) {
      final valRatio = (values.first / maxY).clamp(0.0, 1.0);
      final y = baselineY - (plotH * valRatio);
      coords.add(Offset(leftPad + plotW / 2, y));
    } else {
      for (var i = 0; i < points.length; i++) {
        final x = leftPad + (plotW * i / (points.length - 1));
        final valRatio = (values[i] / maxY).clamp(0.0, 1.0);
        final y = baselineY - (plotH * valRatio);
        coords.add(Offset(x, y));
      }
    }

    // 3. Subtle bottom volume bars (copies sold)
    final maxVolBarH = plotH * 0.22;
    final barWidth = points.length == 1
        ? 22.0
        : math.min(14.0, (plotW / points.length) * 0.45);
    final volPaint = Paint()..color = volumeColor.withValues(alpha: 0.16);
    final activeVolPaint = Paint()..color = volumeColor.withValues(alpha: 0.34);

    for (var i = 0; i < coords.length; i++) {
      final copies = points[i].copiesSold;
      if (copies <= 0) continue;
      final volRatio = (copies / math.max(1, maxCopies)).clamp(0.0, 1.0);
      final barH = math.max(3.0, maxVolBarH * volRatio);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          coords[i].dx - barWidth / 2,
          baselineY - barH,
          barWidth,
          barH,
        ),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(rect, i == selectedIndex ? activeVolPaint : volPaint);
    }

    // 4. Area + Line path (handles >= 2 points smoothly without negative dips,
    // and 1-day view cleanly with an anchor stem + dot)
    if (coords.length == 1) {
      final pt = coords.first;
      final stemPaint = Paint()
        ..color = lineColor.withValues(alpha: 0.35)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(pt.dx, baselineY), pt, stemPaint);
    } else {
      final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
      for (var i = 0; i < coords.length - 1; i++) {
        final p0 = coords[i];
        final p1 = coords[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        final c1Y = p0.dy.clamp(topPad, baselineY);
        final c2Y = p1.dy.clamp(topPad, baselineY);
        linePath.cubicTo(midX, c1Y, midX, c2Y, p1.dx, p1.dy);
      }

      final fillPath = Path.from(linePath)
        ..lineTo(coords.last.dx, baselineY)
        ..lineTo(coords.first.dx, baselineY)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.28),
            lineColor.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTWH(leftPad, topPad, plotW, plotH));
      canvas.drawPath(fillPath, fillPaint);

      final strokePaint = Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, strokePaint);
    }

    // 5. Data point markers (compact)
    for (var i = 0; i < coords.length; i++) {
      if (coords.length > 16 && i != selectedIndex && i != coords.length - 1) {
        continue;
      }
      final pt = coords[i];
      canvas.drawCircle(pt, 4.0, Paint()..color = Colors.white);
      canvas.drawCircle(
        pt,
        2.6,
        Paint()
          ..color = i == selectedIndex ? AppTheme.highlightAmber : lineColor,
      );
    }

    // 6. Active Crosshair + Glowing Target Marker
    final activePt = coords[selectedIndex.clamp(0, coords.length - 1)];
    final crosshairPaint = Paint()
      ..color = AppTheme.inkPrimary.withValues(
        alpha: hasExplicitSelection ? 0.35 : 0.16,
      )
      ..strokeWidth = 1.2;
    _drawDashedLine(
      canvas,
      Offset(activePt.dx, topPad),
      Offset(activePt.dx, baselineY),
      crosshairPaint,
      dashWidth: 3,
      gapWidth: 3,
    );

    canvas.drawCircle(
      activePt,
      9,
      Paint()..color = lineColor.withValues(alpha: 0.18),
    );
    canvas.drawCircle(activePt, 5.5, Paint()..color = Colors.white);
    canvas.drawCircle(activePt, 4.0, Paint()..color = lineColor);
  }

  static void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    double dashWidth = 4,
    double gapWidth = 4,
  }) {
    final total = (end - start).distance;
    if (total <= 0) return;
    final dir = (end - start) / total;
    var progress = 0.0;
    while (progress < total) {
      final segEnd = math.min(total, progress + dashWidth);
      canvas.drawLine(start + dir * progress, start + dir * segEnd, paint);
      progress += dashWidth + gapWidth;
    }
  }

  static String _compactCurrency(double value, String symbol) {
    if (value >= 100000) {
      return '$symbol${(value / 100000).toStringAsFixed(1)}L';
    }
    if (value >= 1000) {
      final k = value / 1000;
      return '$symbol${k % 1 == 0 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}K';
    }
    return '$symbol${value.round()}';
  }

  @override
  bool shouldRepaint(covariant _FinancialMarketPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.maxY != maxY ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.hasExplicitSelection != hasExplicitSelection ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.isRevenue != isRevenue;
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
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Customer Purchase Times',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.inkPrimary,
                      fontWeight: FontWeight.w700,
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
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 20;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: isLargeText ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              valueLabel,
              style: textTheme.labelLarge?.copyWith(
                color: barColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 8,
            child: Stack(
              children: [
                Container(color: AppTheme.surfaceWarm),
                FractionallySizedBox(
                  widthFactor: ratio,
                  child: Container(
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
