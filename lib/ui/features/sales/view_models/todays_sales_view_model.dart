import 'package:flutter/foundation.dart';

import '../../../../data/repositories/sales_repository.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/sale_record.dart';
import '../../book_scanner/view_models/book_scanner_view_model.dart';

/// ViewModel managing Today's Sales summary, entries, and stock actions.
class TodaysSalesViewModel extends ChangeNotifier {
  /// Creates a [TodaysSalesViewModel].
  TodaysSalesViewModel({required this._salesRepository});

  final SalesRepository _salesRepository;

  List<SaleRecord> _sales = const [];
  bool _isLoading = false;

  /// List of sale entries recorded today (newest first).
  List<SaleRecord> get sales => List.unmodifiable(_sales);

  /// Whether sales data is currently being loaded or updated.
  bool get isLoading => _isLoading;

  /// Total book copies sold today.
  int get totalUnitsSold =>
      _sales.fold<int>(0, (sum, item) => sum + item.quantity);

  /// Number of units sold today whose Original MRP / selling price is unverified.
  int get unverifiedUnitsCount => _sales
      .where((item) => item.effectiveUnitPrice == null)
      .fold<int>(0, (sum, item) => sum + item.quantity);

  /// Whether any sold items today lack a verified price.
  bool get hasUnverifiedItems => unverifiedUnitsCount > 0;

  /// Concise note clarifying when [totalRevenue] excludes unverified-MRP items.
  String get unverifiedSummaryNote =>
      'Excludes $unverifiedUnitsCount unverified MRP ${unverifiedUnitsCount == 1 ? 'item' : 'items'}';

  /// Total monetary amount across today's sales with verified prices.
  double get totalRevenue =>
      _sales.fold<double>(0, (sum, item) => sum + item.lineTotal);

  /// Formatted total revenue for display.
  String get formattedTotalRevenue {
    final symbol = _sales.isNotEmpty ? _sales.first.currencySymbol : '₹';
    return BookScannerViewModel.formatPrice(
      totalRevenue,
      currencySymbol: symbol,
    );
  }

  /// Formats a [SaleRecord] unit/line price cleanly.
  String formatRecordPrice(SaleRecord record) {
    final unit = record.effectiveUnitPrice;
    if (unit == null) return 'Not verified';
    return BookScannerViewModel.formatPrice(
      unit * record.quantity,
      currencySymbol: record.currencySymbol,
    );
  }

  /// Formats sale timestamp as `HH:MM`.
  String formatSaleTime(SaleRecord record) {
    final h = record.soldAt.hour.toString().padLeft(2, '0');
    final m = record.soldAt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Loads today's sales and synchronizes persisted stock adjustments.
  Future<void> loadTodaysSales() async {
    _isLoading = true;
    notifyListeners();

    try {
      _sales = await _salesRepository.loadTodaysSales();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logs a sale for each in-stock book in [books] and reloads today's sales.
  Future<SalesBatchResult> recordSalesForBooks(List<Book> books) async {
    final result = await _salesRepository.recordSales(books);
    _sales = await _salesRepository.loadTodaysSales();
    notifyListeners();
    return result;
  }

  /// Restocks (+1 copy) each selected book.
  Future<int> restockBooks(List<Book> books) async {
    return _salesRepository.restockBooks(books);
  }

  /// Reverts a recorded sale [record] and restores sold stock quantity.
  Future<void> undoSale(SaleRecord record) async {
    _sales = await _salesRepository.undoSale(record);
    notifyListeners();
  }
}
