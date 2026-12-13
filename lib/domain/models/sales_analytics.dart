/// Aggregated sales performance for a single book title.
class BookSalesStat {
  /// Creates a [BookSalesStat].
  const BookSalesStat({
    required this.catalogKey,
    required this.title,
    required this.author,
    required this.copiesSold,
    required this.transactionCount,
    required this.verifiedRevenue,
    required this.unverifiedCopies,
    required this.currencySymbol,
  });

  final String catalogKey;
  final String title;
  final String author;
  final int copiesSold;
  final int transactionCount;
  final double verifiedRevenue;
  final int unverifiedCopies;
  final String currencySymbol;
}

/// Daily aggregated sales point for wave/trend visualizations.
class DailySalesPoint {
  /// Creates a [DailySalesPoint].
  const DailySalesPoint({
    required this.date,
    required this.copiesSold,
    required this.verifiedRevenue,
  });

  final DateTime date;
  final int copiesSold;
  final double verifiedRevenue;
}

/// Hourly bucket for peak-hour customer purchasing analysis.
class HourlySalesPoint {
  /// Creates an [HourlySalesPoint].
  const HourlySalesPoint({required this.hour, required this.copiesSold});

  /// 24-hour clock hour (`0`–`23`).
  final int hour;
  final int copiesSold;
}

/// Time-of-day sales breakdown bucket (`Morning`, `Afternoon`, `Evening`, `Night`).
class TimeOfDayBucket {
  /// Creates a [TimeOfDayBucket].
  const TimeOfDayBucket({
    required this.label,
    required this.hourRangeLabel,
    required this.copiesSold,
  });

  final String label;
  final String hourRangeLabel;
  final int copiesSold;
}

/// Complete computed analytics and business insights across sales records.
class SalesAnalyticsSummary {
  /// Creates a [SalesAnalyticsSummary].
  const SalesAnalyticsSummary({
    required this.totalCopiesSold,
    required this.totalVerifiedRevenue,
    required this.unverifiedCopiesCount,
    required this.activeSellingDays,
    required this.averageCopiesPerActiveDay,
    required this.currencySymbol,
    required this.bookBreakdown,
    required this.dailyTrend,
    required this.hourlyBreakdown,
    required this.timeOfDayBuckets,
    required this.mostFrequentBook,
    required this.bestRevenueBook,
    required this.peakDay,
    required this.peakHour,
    required this.peakTimeOfDay,
  });

  final int totalCopiesSold;
  final double totalVerifiedRevenue;
  final int unverifiedCopiesCount;
  final int activeSellingDays;
  final double averageCopiesPerActiveDay;
  final String currencySymbol;

  /// Books sorted descending by [BookSalesStat.copiesSold], then revenue.
  final List<BookSalesStat> bookBreakdown;

  /// Chronological daily trend points.
  final List<DailySalesPoint> dailyTrend;

  /// 24-hour distribution (`0..23`) of copies sold.
  final List<HourlySalesPoint> hourlyBreakdown;

  /// Broad time-of-day segments (`Morning`, `Afternoon`, `Evening`, `Night`).
  final List<TimeOfDayBucket> timeOfDayBuckets;

  /// Book sold most frequently by copies/transactions.
  final BookSalesStat? mostFrequentBook;

  /// Book generating the highest verified revenue over time.
  final BookSalesStat? bestRevenueBook;

  /// Calendar day with the highest number of copies sold.
  final DailySalesPoint? peakDay;

  /// Hour (`0..23`) with the highest number of copies sold.
  final HourlySalesPoint? peakHour;

  /// Time-of-day segment with the highest purchase volume.
  final TimeOfDayBucket? peakTimeOfDay;
}
