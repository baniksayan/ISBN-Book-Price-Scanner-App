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
    this.skippedBelowMinPriceCount = 0,
    this.recordedBooks = const [],
    this.blockedMinPriceBooks = const [],
  });

  final int recordedCount;
  final int skippedOutOfStockCount;
  final int skippedBelowMinPriceCount;
  final List<Book> recordedBooks;
  final List<Book> blockedMinPriceBooks;
}

/// Repository coordinating daily sales history persistence and stock updates.
class SalesRepository {
  /// Creates a [SalesRepository].
  SalesRepository({required this._salesService, required this._bookRepository});

  final SalesService _salesService;
  final BookRepository _bookRepository;

  /// Loads all historical sales and syncs persisted stock adjustments when needed.
  Future<List<SaleRecord>> loadAllSales() async {
    if (!_bookRepository.persistsStockDirectly) {
      final adjustments = await _salesService.fetchStockAdjustments();
      await _bookRepository.syncStockAdjustments(adjustments);
    }
    return _salesService.fetchAllSales();
  }

  /// Loads sales for [date] (defaults to today) and syncs stock adjustments when needed.
  Future<List<SaleRecord>> loadTodaysSales({DateTime? now}) async {
    final targetDate = now ?? DateTime.now();
    if (!_bookRepository.persistsStockDirectly) {
      final adjustments = await _salesService.fetchStockAdjustments();
      await _bookRepository.syncStockAdjustments(adjustments);
    }
    return _salesService.fetchSalesForDate(targetDate);
  }

  /// Records a sale of 1 unit for each eligible in-stock book in [books].
  ///
  /// Books whose selling price falls below their configured `minSellingPrice`
  /// floor are skipped and returned in [SalesBatchResult.blockedMinPriceBooks].
  Future<SalesBatchResult> recordSales(
    List<Book> books, {
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final inStockBooks = books.where((b) => b.isInStock).toList();
    final skippedOutOfStockCount = books.length - inStockBooks.length;

    final blockedMinPriceBooks = inStockBooks
        .where((b) => b.isBlockedBelowMinPrice)
        .toList(growable: false);
    final sellableBooks = inStockBooks
        .where((b) => !b.isBlockedBelowMinPrice)
        .toList(growable: false);

    if (sellableBooks.isEmpty) {
      return SalesBatchResult(
        recordedCount: 0,
        skippedOutOfStockCount: skippedOutOfStockCount,
        skippedBelowMinPriceCount: blockedMinPriceBooks.length,
        blockedMinPriceBooks: blockedMinPriceBooks,
      );
    }

    final existing = await _salesService.fetchSalesForDate(today);
    final keysToSell = sellableBooks.map((b) => b.catalogKey).toList();

    await _bookRepository.adjustStockByKeys(keysToSell, soldDelta: 1);
    if (!_bookRepository.persistsStockDirectly) {
      await _incrementPersistedAdjustments(keysToSell, soldDelta: 1);
    }

    final newRecords = <SaleRecord>[];
    for (var i = 0; i < sellableBooks.length; i++) {
      final book = sellableBooks[i];
      newRecords.add(
        SaleRecord(
          id: '${today.microsecondsSinceEpoch}_$i',
          catalogKey: book.catalogKey,
          isbn: book.isbn,
          title: book.title,
          author: book.author,
          category: book.category,
          unitMrp: book.originalMrp,
          unitSellingPrice: book.discountedPrice,
          catalogSellingPrice: book.effectiveSellingPrice,
          unitBuyingPrice: book.buyingPrice,
          unitMinSellingPrice: book.minSellingPrice,
          currencySymbol: book.currencySymbol,
          quantity: 1,
          soldAt: today,
        ),
      );
    }

    final updatedSales = [...newRecords, ...existing];
    await _salesService.saveSalesForDate(today, updatedSales);

    return SalesBatchResult(
      recordedCount: sellableBooks.length,
      skippedOutOfStockCount: skippedOutOfStockCount,
      skippedBelowMinPriceCount: blockedMinPriceBooks.length,
      recordedBooks: List.unmodifiable(sellableBooks),
      blockedMinPriceBooks: blockedMinPriceBooks,
    );
  }

  /// Updates the billed unit selling price of [record] and persists all records.
  Future<List<SaleRecord>> updateSalePrice(
    SaleRecord record,
    double newUnitSellingPrice,
  ) async {
    final saleDate = record.soldAt;
    final existing = await _salesService.fetchSalesForDate(saleDate);
    var changed = false;
    final updated = existing
        .map((item) {
          if (item.id != record.id) return item;
          changed = true;
          return item.copyWith(
            unitSellingPrice: newUnitSellingPrice,
            catalogSellingPrice:
                item.catalogSellingPrice ?? item.effectiveUnitPrice,
            isPriceEdited: true,
          );
        })
        .toList(growable: false);

    if (changed) {
      await _salesService.saveSalesForDate(saleDate, updated);
    }
    return _salesService.fetchAllSales();
  }

  /// Increases initial and available stock by +1 for each book in [books].
  Future<int> restockBooks(List<Book> books) async {
    if (books.isEmpty) return 0;
    final keys = books.map((b) => b.catalogKey).toList();
    await _bookRepository.adjustStockByKeys(keys, restockedDelta: 1);
    if (!_bookRepository.persistsStockDirectly) {
      await _incrementPersistedAdjustments(keys, restockedDelta: 1);
    }
    return books.length;
  }

  /// Removes [record] from its sale date and restores its sold stock quantity.
  Future<List<SaleRecord>> undoSale(SaleRecord record) async {
    final saleDate = record.soldAt;
    final existing = await _salesService.fetchSalesForDate(saleDate);
    final updated = existing
        .where((item) => item.id != record.id)
        .toList(growable: false);

    if (updated.length != existing.length) {
      await _salesService.saveSalesForDate(saleDate, updated);
      await _bookRepository.adjustStockByKeys([
        record.catalogKey,
      ], soldDelta: -record.quantity);
      if (!_bookRepository.persistsStockDirectly) {
        await _incrementPersistedAdjustments([
          record.catalogKey,
        ], soldDelta: -record.quantity);
      }
    }

    return _salesService.fetchAllSales();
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
