import 'package:flutter/foundation.dart';

import '../../../../data/repositories/sales_repository.dart';
import '../../../../data/services/export_service.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/sale_record.dart';
import '../../../../domain/models/sales_analytics.dart';
import '../../../../domain/use_cases/compute_sales_analytics.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// Filter scope for the Sales History & Analytics tab.
enum SalesDateScope { today, selectedDate, dateRange, allHistory }

/// ViewModel managing full daily sales history, date/range filtering,
/// manual selling price updates, book-wise analytics, chart data, sale
/// reversal, and PDF report export.
class TodaysSalesViewModel extends ChangeNotifier {
  /// Creates a [TodaysSalesViewModel].
  TodaysSalesViewModel({
    required this._salesRepository,
    ExportService? exportService,
    ComputeSalesAnalytics? computeAnalytics,
    DateTime Function()? nowProvider,
  }) : _exportService = exportService ?? LocalExportService(),
       _computeAnalytics = computeAnalytics ?? ComputeSalesAnalytics(),
       _nowProvider = nowProvider ?? DateTime.now {
    final today = _dateOnly(_nowProvider());
    _rangeStart = today;
    _rangeEnd = today;
  }

  final SalesRepository _salesRepository;
  final ExportService _exportService;
  final ComputeSalesAnalytics _computeAnalytics;
  final DateTime Function() _nowProvider;

  List<SaleRecord> _allSales = const [];
  List<SaleRecord> _scopedSales = const [];
  SalesDateScope _scope = SalesDateScope.today;
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  SalesAnalyticsSummary _scopedAnalytics = ComputeSalesAnalytics()(const []);
  SalesAnalyticsSummary _overallAnalytics = ComputeSalesAnalytics()(const []);
  bool _isLoading = false;
  bool _isExporting = false;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Sale records matching the active filter scope (newest first).
  List<SaleRecord> get sales => List.unmodifiable(_scopedSales);

  /// Complete historical sales across all days.
  List<SaleRecord> get allSales => List.unmodifiable(_allSales);

  /// Active filter scope.
  SalesDateScope get scope => _scope;

  /// Start calendar date of active filter (or Today).
  DateTime get rangeStart => _rangeStart;

  /// End calendar date of active filter (or Today).
  DateTime get rangeEnd => _rangeEnd;

  /// Alias for single-day consumers ([rangeStart]).
  DateTime get selectedDate => _rangeStart;

  /// Analytics computed strictly for the active date/range/scope.
  SalesAnalyticsSummary get scopedAnalytics => _scopedAnalytics;

  /// Overall analytics computed across all persisted sales history.
  SalesAnalyticsSummary get overallAnalytics => _overallAnalytics;

  /// Analytics displayed in the Insights & Charts section:
  /// strictly [scopedAnalytics] when viewing a custom range or All Time, and
  /// [overallAnalytics] only when viewing an empty single-day snapshot while
  /// prior history exists.
  SalesAnalyticsSummary get insightsAnalytics {
    if (_scope == SalesDateScope.dateRange) return _scopedAnalytics;
    if (_scope == SalesDateScope.allHistory) return _overallAnalytics;
    return _scopedSales.isNotEmpty ? _scopedAnalytics : _overallAnalytics;
  }

  /// Continuous chronological daily series for the financial trend chart.
  List<DailySalesPoint> get marketChartSeries {
    if (_scope == SalesDateScope.dateRange) {
      return ComputeSalesAnalytics.buildMarketSeries(
        _scopedAnalytics.dailyTrend,
        rangeStart: _rangeStart,
        rangeEnd: _rangeEnd,
      );
    }
    if (_scope == SalesDateScope.allHistory) {
      return ComputeSalesAnalytics.buildMarketSeries(
        _overallAnalytics.dailyTrend,
      );
    }
    if (_overallAnalytics.dailyTrend.length > 1) {
      return ComputeSalesAnalytics.buildMarketSeries(
        _overallAnalytics.dailyTrend,
      );
    }
    return ComputeSalesAnalytics.buildMarketSeries(_scopedAnalytics.dailyTrend);
  }

  /// Subtitle explaining the range plotted by [marketChartSeries].
  String get marketChartSubtitle {
    if (_scope == SalesDateScope.dateRange) {
      return 'Revenue & volume • ${formatDateRangeLabel(_rangeStart, _rangeEnd)}';
    }
    return 'Financial trend across active & recent days';
  }

  /// Whether sales data is currently being loaded.
  bool get isLoading => _isLoading;

  /// Whether a PDF analytics export is in progress.
  bool get isExporting => _isExporting;

  /// Total book copies sold in the active scope.
  int get totalUnitsSold => _scopedAnalytics.totalCopiesSold;

  /// Total copies sold today regardless of active filter (used for nav badge).
  int get todaysUnitsSold {
    final today = _dateOnly(_nowProvider());
    return _allSales
        .where((s) => _dateOnly(s.soldAt) == today)
        .fold<int>(0, (sum, s) => sum + s.quantity);
  }

  /// Number of sold copies in active scope lacking a verified price.
  int get unverifiedUnitsCount => _scopedAnalytics.unverifiedCopiesCount;

  /// Whether any sold items in active scope lack a verified price.
  bool get hasUnverifiedItems => unverifiedUnitsCount > 0;

  /// Concise note clarifying when [totalRevenue] excludes unverified-MRP items.
  String get unverifiedSummaryNote =>
      'Excludes ${IndianNumberFormatter.formatInt(unverifiedUnitsCount)} unverified MRP ${unverifiedUnitsCount == 1 ? 'item' : 'items'}';

  /// Total verified monetary amount in the active scope.
  double get totalRevenue => _scopedAnalytics.totalVerifiedRevenue;

  /// Formatted total revenue in Indian numbering format.
  String get formattedTotalRevenue => IndianNumberFormatter.formatCurrency(
    totalRevenue,
    symbol: _scopedAnalytics.currencySymbol,
  );

  /// Formatted total units sold in Indian numbering format.
  String get formattedTotalUnits =>
      IndianNumberFormatter.formatInt(totalUnitsSold);

  /// Distinct calendar dates with recorded sales (newest first).
  List<DateTime> get availableSaleDates {
    final seen = <DateTime>{};
    final result = <DateTime>[];
    for (final record in _allSales) {
      final d = _dateOnly(record.soldAt);
      if (seen.add(d)) {
        result.add(d);
      }
    }
    result.sort((a, b) => b.compareTo(a));
    return result;
  }

  /// Human-readable label describing the active filter scope.
  String get activeScopeLabel {
    switch (_scope) {
      case SalesDateScope.today:
        return 'Today (${formatDateLabel(_dateOnly(_nowProvider()))})';
      case SalesDateScope.selectedDate:
        return formatDateLabel(_rangeStart);
      case SalesDateScope.dateRange:
        return formatDateRangeLabel(_rangeStart, _rangeEnd);
      case SalesDateScope.allHistory:
        return 'All Time';
    }
  }

  /// Compact button label shown on the Date Range picker chip.
  String get dateRangeChipLabel {
    switch (_scope) {
      case SalesDateScope.selectedDate:
        return formatDateLabel(_rangeStart);
      case SalesDateScope.dateRange:
        return formatDateRangeLabel(_rangeStart, _rangeEnd);
      case SalesDateScope.today:
      case SalesDateScope.allHistory:
        return 'Date Range';
    }
  }

  /// Formats a [SaleRecord] bill line total cleanly using Indian grouping.
  String formatRecordPrice(SaleRecord record) {
    final unit = record.effectiveUnitPrice;
    if (unit == null) return 'Not verified';
    return IndianNumberFormatter.formatCurrency(
      unit * record.quantity,
      symbol: record.currencySymbol,
    );
  }

  /// Formats a single unit price using Indian numbering rules.
  String formatCurrencyAmount(double amount, {String symbol = '₹'}) {
    return IndianNumberFormatter.formatCurrency(amount, symbol: symbol);
  }

  /// Formats any [BookSalesStat] revenue cleanly using Indian grouping.
  String formatBookStatRevenue(BookSalesStat stat) {
    if (stat.unverifiedCopies > 0 && stat.verifiedRevenue == 0) {
      return 'Not verified';
    }
    return IndianNumberFormatter.formatCurrency(
      stat.verifiedRevenue,
      symbol: stat.currencySymbol,
    );
  }

  /// Formats a count in standard Indian number format (`1,23,456`).
  String formatCount(int count) => IndianNumberFormatter.formatInt(count);

  /// Formats an hour (`0..23`) into a readable 12-hour slot.
  String formatHourSlot(int hour) {
    String fmt(int h) {
      final h12 = h % 12 == 0 ? 12 : h % 12;
      final period = h < 12 ? 'AM' : 'PM';
      return '$h12 $period';
    }

    return '${fmt(hour)} – ${fmt((hour + 1) % 24)}';
  }

  /// Formats a calendar date as `DD MMM YYYY`.
  String formatDateLabel(DateTime date) {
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
    final d = date.day.toString().padLeft(2, '0');
    return '$d ${months[date.month - 1]} ${date.year}';
  }

  /// Formats an inclusive calendar date range concisely (`01 Dec – 06 Dec 2026`).
  String formatDateRangeLabel(DateTime start, DateTime end) {
    final normStart = _dateOnly(start);
    final normEnd = _dateOnly(end);
    if (normStart == normEnd) return formatDateLabel(normStart);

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
    if (normStart.year == normEnd.year) {
      final sDay = normStart.day.toString().padLeft(2, '0');
      final eDay = normEnd.day.toString().padLeft(2, '0');
      return '$sDay ${months[normStart.month - 1]} – $eDay ${months[normEnd.month - 1]} ${normEnd.year}';
    }
    return '${formatDateLabel(normStart)} – ${formatDateLabel(normEnd)}';
  }

  /// Formats sale timestamp as `HH:MM`.
  String formatSaleTime(SaleRecord record) {
    final h = record.soldAt.hour.toString().padLeft(2, '0');
    final m = record.soldAt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Loads all historical sales records and synchronizes stock adjustments.
  Future<void> loadTodaysSales() async {
    _isLoading = true;
    notifyListeners();

    try {
      _allSales = await _salesRepository.loadAllSales();
      _recompute();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Filters analytics and book sales to Today.
  void selectToday() {
    final today = _dateOnly(_nowProvider());
    _scope = SalesDateScope.today;
    _rangeStart = today;
    _rangeEnd = today;
    _recompute();
    notifyListeners();
  }

  /// Filters analytics and book sales to a single calendar [date].
  void selectDate(DateTime date) {
    final normalized = _dateOnly(date);
    final today = _dateOnly(_nowProvider());
    _rangeStart = normalized;
    _rangeEnd = normalized;
    _scope = normalized == today
        ? SalesDateScope.today
        : SalesDateScope.selectedDate;
    _recompute();
    notifyListeners();
  }

  /// Filters analytics and book sales to an inclusive date range [start]..[end].
  void selectDateRange(DateTime start, DateTime end) {
    var normStart = _dateOnly(start);
    var normEnd = _dateOnly(end);
    if (normEnd.isBefore(normStart)) {
      final tmp = normStart;
      normStart = normEnd;
      normEnd = tmp;
    }

    if (normStart == normEnd) {
      selectDate(normStart);
      return;
    }

    _rangeStart = normStart;
    _rangeEnd = normEnd;
    _scope = SalesDateScope.dateRange;
    _recompute();
    notifyListeners();
  }

  /// Shows complete sales history and analytics across all recorded days.
  void selectAllHistory() {
    _scope = SalesDateScope.allHistory;
    _recompute();
    notifyListeners();
  }

  /// Logs a sale for each in-stock book in [books] and refreshes analytics.
  Future<SalesBatchResult> recordSalesForBooks(List<Book> books) async {
    final result = await _salesRepository.recordSales(books);
    _allSales = await _salesRepository.loadAllSales();
    _recompute();
    notifyListeners();
    return result;
  }

  /// Restocks (+1 copy) each selected book.
  Future<int> restockBooks(List<Book> books) async {
    return _salesRepository.restockBooks(books);
  }

  /// Updates the billed unit selling price of [record] across records, bill pad,
  /// and revenue calculations, and persists it offline.
  Future<SaleRecord?> updateSalePrice(
    SaleRecord record,
    double newUnitSellingPrice,
  ) async {
    if (newUnitSellingPrice < 0 ||
        newUnitSellingPrice.isNaN ||
        newUnitSellingPrice.isInfinite) {
      return null;
    }

    _allSales = await _salesRepository.updateSalePrice(
      record,
      newUnitSellingPrice,
    );
    _recompute();
    notifyListeners();

    for (final item in _allSales) {
      if (item.id == record.id) return item;
    }
    return null;
  }

  /// Reverts a recorded sale [record] after confirmation and restores stock.
  Future<void> undoSale(SaleRecord record) async {
    _allSales = await _salesRepository.undoSale(record);
    _recompute();
    notifyListeners();
  }

  /// Exports the active sales analytics and bill statement strictly as PDF.
  Future<ExportResult?> exportAnalyticsPdf() async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();

    try {
      return await _exportService.exportSalesAnalyticsPdf(
        _scopedAnalytics,
        scopeLabel: activeScopeLabel,
        records: _scopedSales,
      );
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  void _recompute() {
    switch (_scope) {
      case SalesDateScope.today:
        final today = _dateOnly(_nowProvider());
        _rangeStart = today;
        _rangeEnd = today;
        _scopedSales = _allSales
            .where((r) => _dateOnly(r.soldAt) == today)
            .toList(growable: false);
      case SalesDateScope.selectedDate:
        _scopedSales = _allSales
            .where((r) => _dateOnly(r.soldAt) == _rangeStart)
            .toList(growable: false);
      case SalesDateScope.dateRange:
        _scopedSales = _allSales
            .where((r) {
              final d = _dateOnly(r.soldAt);
              return !d.isBefore(_rangeStart) && !d.isAfter(_rangeEnd);
            })
            .toList(growable: false);
      case SalesDateScope.allHistory:
        _scopedSales = _allSales;
    }

    _scopedAnalytics = _computeAnalytics(_scopedSales);
    _overallAnalytics = _computeAnalytics(_allSales);
  }
}
