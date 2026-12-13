import '../models/sale_record.dart';
import '../models/sales_analytics.dart';

/// Pure domain use case computing book-wise sales analytics, daily wave trends,
/// peak hours, and performance insights from [SaleRecord] lists.
class ComputeSalesAnalytics {
  /// Computes a [SalesAnalyticsSummary] from [records].
  SalesAnalyticsSummary call(List<SaleRecord> records) {
    if (records.isEmpty) {
      return const SalesAnalyticsSummary(
        totalCopiesSold: 0,
        totalVerifiedRevenue: 0,
        unverifiedCopiesCount: 0,
        activeSellingDays: 0,
        averageCopiesPerActiveDay: 0,
        currencySymbol: '₹',
        bookBreakdown: [],
        dailyTrend: [],
        hourlyBreakdown: [],
        timeOfDayBuckets: [],
        mostFrequentBook: null,
        bestRevenueBook: null,
        peakDay: null,
        peakHour: null,
        peakTimeOfDay: null,
      );
    }

    var totalCopies = 0;
    var totalRevenue = 0.0;
    var unverifiedCopies = 0;
    final symbol = records.first.currencySymbol;

    final byBook = <String, _MutableBookStat>{};
    final byDay = <DateTime, _MutableDayStat>{};
    final byHour = List<int>.filled(24, 0);

    var morningCount = 0; // 06:00 - 11:59
    var afternoonCount = 0; // 12:00 - 16:59
    var eveningCount = 0; // 17:00 - 20:59
    var nightCount = 0; // 21:00 - 05:59

    for (final record in records) {
      final qty = record.quantity;
      totalCopies += qty;
      final isUnverified = record.effectiveUnitPrice == null;
      if (isUnverified) {
        unverifiedCopies += qty;
      } else {
        totalRevenue += record.lineTotal;
      }

      final bookStat = byBook.putIfAbsent(
        record.catalogKey,
        () => _MutableBookStat(
          catalogKey: record.catalogKey,
          title: record.title,
          author: record.author,
          currencySymbol: record.currencySymbol,
        ),
      );
      bookStat.copiesSold += qty;
      bookStat.transactionCount += 1;
      if (isUnverified) {
        bookStat.unverifiedCopies += qty;
      } else {
        bookStat.verifiedRevenue += record.lineTotal;
      }

      final dayKey = DateTime(
        record.soldAt.year,
        record.soldAt.month,
        record.soldAt.day,
      );
      final dayStat = byDay.putIfAbsent(dayKey, () => _MutableDayStat(dayKey));
      dayStat.copiesSold += qty;
      if (!isUnverified) {
        dayStat.verifiedRevenue += record.lineTotal;
      }

      final hour = record.soldAt.hour.clamp(0, 23);
      byHour[hour] += qty;

      if (hour >= 6 && hour < 12) {
        morningCount += qty;
      } else if (hour >= 12 && hour < 17) {
        afternoonCount += qty;
      } else if (hour >= 17 && hour < 21) {
        eveningCount += qty;
      } else {
        nightCount += qty;
      }
    }

    final bookBreakdown =
        byBook.values
            .map(
              (b) => BookSalesStat(
                catalogKey: b.catalogKey,
                title: b.title,
                author: b.author,
                copiesSold: b.copiesSold,
                transactionCount: b.transactionCount,
                verifiedRevenue: b.verifiedRevenue,
                unverifiedCopies: b.unverifiedCopies,
                currencySymbol: b.currencySymbol,
              ),
            )
            .toList()
          ..sort((a, b) {
            final cmp = b.copiesSold.compareTo(a.copiesSold);
            if (cmp != 0) return cmp;
            return b.verifiedRevenue.compareTo(a.verifiedRevenue);
          });

    final bestRevenueList = [...bookBreakdown]
      ..sort((a, b) {
        final cmp = b.verifiedRevenue.compareTo(a.verifiedRevenue);
        if (cmp != 0) return cmp;
        return b.copiesSold.compareTo(a.copiesSold);
      });

    final dailyTrend =
        byDay.values
            .map(
              (d) => DailySalesPoint(
                date: d.date,
                copiesSold: d.copiesSold,
                verifiedRevenue: d.verifiedRevenue,
              ),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    DailySalesPoint? peakDay;
    for (final day in dailyTrend) {
      if (peakDay == null || day.copiesSold > peakDay.copiesSold) {
        peakDay = day;
      }
    }

    final hourlyBreakdown = [
      for (var h = 0; h < 24; h++)
        HourlySalesPoint(hour: h, copiesSold: byHour[h]),
    ];

    HourlySalesPoint? peakHour;
    for (final point in hourlyBreakdown) {
      if (point.copiesSold > 0 &&
          (peakHour == null || point.copiesSold > peakHour.copiesSold)) {
        peakHour = point;
      }
    }

    final timeOfDayBuckets = [
      TimeOfDayBucket(
        label: 'Morning',
        hourRangeLabel: '6 AM – 12 PM',
        copiesSold: morningCount,
      ),
      TimeOfDayBucket(
        label: 'Afternoon',
        hourRangeLabel: '12 PM – 5 PM',
        copiesSold: afternoonCount,
      ),
      TimeOfDayBucket(
        label: 'Evening',
        hourRangeLabel: '5 PM – 9 PM',
        copiesSold: eveningCount,
      ),
      TimeOfDayBucket(
        label: 'Night',
        hourRangeLabel: '9 PM – 6 AM',
        copiesSold: nightCount,
      ),
    ];

    TimeOfDayBucket? peakTimeOfDay;
    for (final bucket in timeOfDayBuckets) {
      if (bucket.copiesSold > 0 &&
          (peakTimeOfDay == null ||
              bucket.copiesSold > peakTimeOfDay.copiesSold)) {
        peakTimeOfDay = bucket;
      }
    }

    final activeDays = dailyTrend.length;
    final avgPerDay = activeDays > 0 ? totalCopies / activeDays : 0.0;

    return SalesAnalyticsSummary(
      totalCopiesSold: totalCopies,
      totalVerifiedRevenue: totalRevenue,
      unverifiedCopiesCount: unverifiedCopies,
      activeSellingDays: activeDays,
      averageCopiesPerActiveDay: avgPerDay,
      currencySymbol: symbol,
      bookBreakdown: List.unmodifiable(bookBreakdown),
      dailyTrend: List.unmodifiable(dailyTrend),
      hourlyBreakdown: List.unmodifiable(hourlyBreakdown),
      timeOfDayBuckets: List.unmodifiable(timeOfDayBuckets),
      mostFrequentBook: bookBreakdown.isNotEmpty ? bookBreakdown.first : null,
      bestRevenueBook: bestRevenueList.isNotEmpty
          ? bestRevenueList.first
          : null,
      peakDay: peakDay,
      peakHour: peakHour,
      peakTimeOfDay: peakTimeOfDay,
    );
  }

  /// Expands [activeDays] into a continuous calendar timeline for market chart
  /// plotting so silent/zero-sale days appear accurately between [rangeStart]
  /// and [rangeEnd] (without altering active selling day metrics).
  static List<DailySalesPoint> buildMarketSeries(
    List<DailySalesPoint> activeDays, {
    DateTime? rangeStart,
    DateTime? rangeEnd,
    int maxGapDays = 90,
  }) {
    if (activeDays.isEmpty && (rangeStart == null || rangeEnd == null)) {
      return const [];
    }

    DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

    final byDate = <DateTime, DailySalesPoint>{
      for (final point in activeDays) dateOnly(point.date): point,
    };

    final effectiveStart = dateOnly(rangeStart ?? activeDays.first.date);
    final effectiveEnd = dateOnly(rangeEnd ?? activeDays.last.date);
    if (effectiveEnd.isBefore(effectiveStart)) return activeDays;

    final spanDays = effectiveEnd.difference(effectiveStart).inDays + 1;
    if (spanDays <= 1 || spanDays > maxGapDays) {
      return activeDays.isEmpty
          ? [
              DailySalesPoint(
                date: effectiveStart,
                copiesSold: 0,
                verifiedRevenue: 0,
              ),
            ]
          : activeDays;
    }

    final series = <DailySalesPoint>[];
    for (var i = 0; i < spanDays; i++) {
      final day = effectiveStart.add(Duration(days: i));
      series.add(
        byDate[day] ??
            DailySalesPoint(date: day, copiesSold: 0, verifiedRevenue: 0),
      );
    }
    return List.unmodifiable(series);
  }
}

class _MutableBookStat {
  _MutableBookStat({
    required this.catalogKey,
    required this.title,
    required this.author,
    required this.currencySymbol,
  });

  final String catalogKey;
  final String title;
  final String author;
  final String currencySymbol;
  int copiesSold = 0;
  int transactionCount = 0;
  double verifiedRevenue = 0;
  int unverifiedCopies = 0;
}

class _MutableDayStat {
  _MutableDayStat(this.date);

  final DateTime date;
  int copiesSold = 0;
  double verifiedRevenue = 0;
}
