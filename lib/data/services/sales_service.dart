import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/sale_record.dart';

/// Contract for persisting Today's Sales records and stock quantity deltas.
abstract interface class SalesService {
  /// Returns sale records saved for the calendar day of [date].
  Future<List<SaleRecord>> fetchSalesForDate(DateTime date);

  /// Persists the full list of [records] for the calendar day of [date].
  Future<void> saveSalesForDate(DateTime date, List<SaleRecord> records);

  /// Returns per-book stock quantity deltas (`catalogKey -> delta`).
  Future<Map<String, int>> fetchStockAdjustments();

  /// Persists per-book stock quantity deltas (`catalogKey -> delta`).
  Future<void> saveStockAdjustments(Map<String, int> deltas);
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
  Future<Map<String, int>> fetchStockAdjustments() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_stockDeltasKey);
    if (raw == null || raw.isEmpty) return const {};

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((key, value) => MapEntry(key, (value as num).toInt()));
  }

  @override
  Future<void> saveStockAdjustments(Map<String, int> deltas) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_stockDeltasKey, jsonEncode(deltas));
  }
}

/// In-memory [SalesService] for unit and widget tests.
class InMemorySalesService implements SalesService {
  /// Creates an [InMemorySalesService].
  InMemorySalesService({
    List<SaleRecord>? initialTodaysSales,
    Map<String, int>? initialStockDeltas,
  }) : _salesByDate = {
         if (initialTodaysSales != null)
           _dateKey(DateTime.now()): List.of(initialTodaysSales),
       },
       _stockDeltas = Map.of(initialStockDeltas ?? const {});

  final Map<String, List<SaleRecord>> _salesByDate;
  Map<String, int> _stockDeltas;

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
  Future<Map<String, int>> fetchStockAdjustments() async {
    return Map.unmodifiable(_stockDeltas);
  }

  @override
  Future<void> saveStockAdjustments(Map<String, int> deltas) async {
    _stockDeltas = Map.of(deltas);
  }
}
