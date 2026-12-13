import 'package:flutter/foundation.dart';

import '../../../../domain/models/book.dart';
import '../../../core/formatters/indian_number_formatter.dart';
import 'book_scanner_view_model.dart';

/// ViewModel preparing essential pricing and inventory details for [BookDetailView].
class BookDetailViewModel extends ChangeNotifier {
  /// Creates a [BookDetailViewModel] for [_book].
  BookDetailViewModel({required this._book});

  Book _book;

  /// Underlying domain model.
  Book get book => _book;

  /// Updates the displayed book after a quick-sell or restock mutation.
  void updateBook(Book updated) {
    _book = updated;
    notifyListeners();
  }

  String get title => _book.title;
  String get author => _book.author;
  String get isbn => _book.isbn;
  String? get isbn10 => _book.isbn10;
  String get categoryLabel => _book.category.trim();

  String get originalMrpLabel {
    final mrp = _book.originalMrp;
    if (mrp == null) return 'Not verified';
    return BookScannerViewModel.formatPrice(
      mrp,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get discountedPriceLabel {
    final discounted = _book.discountedPrice;
    if (discounted == null) return 'Not set';
    return BookScannerViewModel.formatPrice(
      discounted,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get buyingPriceLabel {
    final cost = _book.buyingPrice;
    if (cost == null) return 'Not set';
    return BookScannerViewModel.formatPrice(
      cost,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get minSellingPriceLabel {
    final minPrice = _book.minSellingPrice;
    if (minPrice == null) return 'Not set';
    return BookScannerViewModel.formatPrice(
      minPrice,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get savingsLabel {
    final savings = _book.savingsAmount;
    if (savings == null) return 'Not set';
    return BookScannerViewModel.formatPrice(
      savings,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get maxDiscountLabel {
    final maxDiscount = _book.effectiveMaxDiscountPercent;
    if (maxDiscount == null) return 'Not set';
    return '${_formatPercent(maxDiscount)}%';
  }

  String get appliedDiscountLabel {
    final applied = _book.appliedDiscountPercent;
    if (applied == null) return 'Not set';
    return '${_formatPercent(applied)}% (Save $savingsLabel)';
  }

  String get initialQuantityLabel =>
      IndianNumberFormatter.formatInt(_book.initialQuantity);

  String get availableQuantityLabel =>
      IndianNumberFormatter.formatInt(_book.availableQuantity);

  String get soldQuantityLabel =>
      IndianNumberFormatter.formatInt(_book.soldQuantity);

  bool get isInStock => _book.isInStock;
  bool get hasDiscountedPrice => _book.discountedPrice != null;
  bool get isBlockedBelowMinPrice => _book.isBlockedBelowMinPrice;
  bool get canQuickSell => _book.isInStock && !_book.isBlockedBelowMinPrice;

  String get quickSellPriceLabel {
    final effective = _book.effectiveSellingPrice;
    if (effective == null) return originalMrpLabel;
    return BookScannerViewModel.formatPrice(
      effective,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get stockStatusLabel => _book.isInStock ? 'In Stock' : 'Out of Stock';

  String get unavailabilityNotice =>
      'This book is unavailable because its stock has been exhausted.';

  String get minPriceBlockedNotice =>
      'Sale blocked: active selling price is below minimum price floor ($minSellingPriceLabel).';

  static String _formatPercent(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }
}
