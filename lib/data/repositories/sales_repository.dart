import 'dart:math' as math;

import '../../domain/models/book.dart';
import '../../domain/models/sale_record.dart';
import '../services/sales_service.dart';
import 'book_repository.dart';

/// Result summary returned after recording a batch of sales.
class SalesBatchResult {
  /// Creates a [SalesBatchResult].
  const SalesBatchResult({
    required this.recordedCount,
    required this.skippedOutOfStockCount,
  });

  final int recordedCount;
  final int skippedOutOfStockCount;
}

/// Repository coordinating Today's Sales persistence and stock updates.
class SalesRepository {
  /// Creates a [SalesRepository].
  SalesRepository({required this._salesService, required this._bookRepository});

  final SalesService _salesService;
  final BookRepository _bookRepository;

  /// Loads today's sale records and syncs persisted stock adjustments.
  Future<List<SaleRecord>> loadTodaysSales({DateTime? now}) async {
    final today = now ?? DateTime.now();
    final adjustments = await _salesService.fetchStockAdjustments();
    await _bookRepository.syncStockAdjustments(adjustments);
    return _salesService.fetchSalesForDate(today);
  }

  /// Records a sale of 1 unit for each in-stock book in [books].
  Future<SalesBatchResult> recordSales(
    List<Book> books, {
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final inStockBooks = books.where((b) => b.isInStock).toList();
    final skippedCount = books.length - inStockBooks.length;

    if (inStockBooks.isEmpty) {
      return SalesBatchResult(
        recordedCount: 0,
        skippedOutOfStockCount: skippedCount,
      );
    }

    final existing = await _salesService.fetchSalesForDate(today);
    final keysToSell = inStockBooks.map((b) => b.catalogKey).toList();

    await _bookRepository.adjustStockByKeys(keysToSell, soldDelta: 1);
    await _incrementPersistedAdjustments(keysToSell, soldDelta: 1);

    final newRecords = <SaleRecord>[];
    for (var i = 0; i < inStockBooks.length; i++) {
      final book = inStockBooks[i];
      newRecords.add(
        SaleRecord(
          id: '${today.microsecondsSinceEpoch}_$i',
          catalogKey: book.catalogKey,
          isbn: book.isbn,
          title: book.title,
          author: book.author,
          unitMrp: book.originalMrp,
          unitSellingPrice: book.discountedPrice,
          currencySymbol: book.currencySymbol,
          quantity: 1,
          soldAt: today,
        ),
      );
    }

    final updatedSales = [...newRecords, ...existing];
    await _salesService.saveSalesForDate(today, updatedSales);

    return SalesBatchResult(
      recordedCount: inStockBooks.length,
      skippedOutOfStockCount: skippedCount,
    );
  }

  /// Increases initial and available stock by +1 for each book in [books].
  Future<int> restockBooks(List<Book> books) async {
    if (books.isEmpty) return 0;
    final keys = books.map((b) => b.catalogKey).toList();
    await _bookRepository.adjustStockByKeys(keys, restockedDelta: 1);
    await _incrementPersistedAdjustments(keys, restockedDelta: 1);
    return books.length;
  }

  /// Removes [record] from today's sales and restores its sold stock quantity.
  Future<List<SaleRecord>> undoSale(SaleRecord record, {DateTime? now}) async {
    final today = now ?? DateTime.now();
    final existing = await _salesService.fetchSalesForDate(today);
    final updated = existing
        .where((item) => item.id != record.id)
        .toList(growable: false);

    if (updated.length != existing.length) {
      await _salesService.saveSalesForDate(today, updated);
      await _bookRepository.adjustStockByKeys([
        record.catalogKey,
      ], soldDelta: -record.quantity);
      await _incrementPersistedAdjustments([
        record.catalogKey,
      ], soldDelta: -record.quantity);
    }

    return updated;
  }

  Future<void> _incrementPersistedAdjustments(
    Iterable<String> catalogKeys, {
    int soldDelta = 0,
    int restockedDelta = 0,
  }) async {
    final current = Map<String, StockAdjustment>.from(
      await _salesService.fetchStockAdjustments(),
    );
    for (final key in catalogKeys) {
      final prev = current[key] ?? const StockAdjustment();
      final next = StockAdjustment(
        soldDelta: math.max(0, prev.soldDelta + soldDelta),
        restockedDelta: math.max(0, prev.restockedDelta + restockedDelta),
      );
      if (next.isZero) {
        current.remove(key);
      } else {
        current[key] = next;
      }
    }
    await _salesService.saveStockAdjustments(current);
  }
}
