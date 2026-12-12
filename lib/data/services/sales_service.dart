import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/sale_record.dart';

/// Tracks cumulative sold and restocked quantities independently for a book.
class StockAdjustment {
  /// Creates a [StockAdjustment].
  const StockAdjustment({this.soldDelta = 0, this.restockedDelta = 0});

  /// Parses from JSON map (or legacy integer net delta).
  factory StockAdjustment.fromJson(Object? raw) {
    if (raw is num) {
      final net = raw.toInt();
      return net < 0
          ? StockAdjustment(soldDelta: -net)
          : StockAdjustment(restockedDelta: net);
    }
    if (raw is Map<String, dynamic>) {
      return StockAdjustment(
        soldDelta: (raw['sold'] as num?)?.toInt() ?? 0,
        restockedDelta: (raw['restocked'] as num?)?.toInt() ?? 0,
      );
    }
    return const StockAdjustment();
  }

  /// Total units sold/dispatched since seed baseline.
  final int soldDelta;

  /// Total units restocked since seed baseline.
  final int restockedDelta;

  bool get isZero => soldDelta == 0 && restockedDelta == 0;

  StockAdjustment copyWith({int? soldDelta, int? restockedDelta}) {
    return StockAdjustment(
      soldDelta: soldDelta ?? this.soldDelta,
      restockedDelta: restockedDelta ?? this.restockedDelta,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sold': soldDelta,
    'restocked': restockedDelta,
  };
}

/// Contract for persisting Today's Sales records and stock quantity adjustments.
abstract interface class SalesService {
  /// Returns sale records saved for the calendar day of [date].
  Future<List<SaleRecord>> fetchSalesForDate(DateTime date);

  /// Persists the full list of [records] for the calendar day of [date].
  Future<void> saveSalesForDate(DateTime date, List<SaleRecord> records);

  /// Returns per-book stock adjustments (`catalogKey -> StockAdjustment`).
  Future<Map<String, StockAdjustment>> fetchStockAdjustments();

  /// Persists per-book stock adjustments (`catalogKey -> StockAdjustment`).
  Future<void> saveStockAdjustments(Map<String, StockAdjustment> adjustments);
}

/// [SalesService] backed by `SharedPreferences`.
class SharedPreferencesSalesService implements SalesService {
  /// Creates a [SharedPreferencesSalesService].
  SharedPreferencesSalesService({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance;

  static const String _salesPrefix = 'book_store_sales_';
  static const String _stockDeltasKey = 'book_store_stock_deltas';

  final Future<SharedPreferences> Function() _preferencesProvider;

  static String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$_salesPrefix$y-$m-$d';
  }

  @override
  Future<List<SaleRecord>> fetchSalesForDate(DateTime date) async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_dateKey(date));
    if (raw == null || raw.isEmpty) return const [];

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(SaleRecord.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> saveSalesForDate(DateTime date, List<SaleRecord> records) async {
    final prefs = await _preferencesProvider();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(_dateKey(date), encoded);
  }

  @override
  Future<Map<String, StockAdjustment>> fetchStockAdjustments() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_stockDeltasKey);
    if (raw == null || raw.isEmpty) return const {};

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (key, value) => MapEntry(key, StockAdjustment.fromJson(value)),
    );
  }

  @override
  Future<void> saveStockAdjustments(
    Map<String, StockAdjustment> adjustments,
  ) async {
    final prefs = await _preferencesProvider();
    final encoded = adjustments.map(
      (key, value) => MapEntry(key, value.toJson()),
    );
    await prefs.setString(_stockDeltasKey, jsonEncode(encoded));
  }
}

/// In-memory [SalesService] for unit and widget tests.
class InMemorySalesService implements SalesService {
  /// Creates an [InMemorySalesService].
  InMemorySalesService({
    List<SaleRecord>? initialTodaysSales,
    Map<String, StockAdjustment>? initialStockAdjustments,
  }) : _salesByDate = {
         if (initialTodaysSales != null)
           _dateKey(DateTime.now()): List.of(initialTodaysSales),
       },
       _stockAdjustments = Map.of(initialStockAdjustments ?? const {});

  final Map<String, List<SaleRecord>> _salesByDate;
  Map<String, StockAdjustment> _stockAdjustments;

  static String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Future<List<SaleRecord>> fetchSalesForDate(DateTime date) async {
    return List.unmodifiable(_salesByDate[_dateKey(date)] ?? const []);
  }

  @override
  Future<void> saveSalesForDate(DateTime date, List<SaleRecord> records) async {
    _salesByDate[_dateKey(date)] = List.of(records);
  }

  @override
  Future<Map<String, StockAdjustment>> fetchStockAdjustments() async {
    return Map.unmodifiable(_stockAdjustments);
  }

  @override
  Future<void> saveStockAdjustments(
    Map<String, StockAdjustment> adjustments,
  ) async {
    _stockAdjustments = Map.of(adjustments);
  }
}
