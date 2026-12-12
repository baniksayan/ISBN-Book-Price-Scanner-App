import 'package:flutter/foundation.dart';

import '../../../../domain/models/book.dart';
import 'book_scanner_view_model.dart';

/// ViewModel preparing essential pricing and inventory details for [BookDetailView].
class BookDetailViewModel extends ChangeNotifier {
  /// Creates a [BookDetailViewModel] for [_book].
  BookDetailViewModel({required this._book});

  final Book _book;

  /// Underlying domain model.
  Book get book => _book;

  String get title => _book.title;
  String get author => _book.author;
  String get isbn => _book.isbn;
  String? get isbn10 => _book.isbn10;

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

  String get savingsLabel {
    final savings = _book.savingsAmount;
    if (savings == null) return 'Not set';
    return BookScannerViewModel.formatPrice(
      savings,
      currencySymbol: _book.currencySymbol,
    );
  }

  String get maxDiscountLabel {
    final maxDiscount = _book.maxDiscountPercent;
    if (maxDiscount == null) return 'Not set';
    return '${_formatPercent(maxDiscount)}%';
  }

  String get appliedDiscountLabel {
    final applied = _book.appliedDiscountPercent;
    if (applied == null) return 'Not set';
    return '${_formatPercent(applied)}% (Save $savingsLabel)';
  }

  String get initialQuantityLabel => '${_book.initialQuantity}';
  String get availableQuantityLabel => '${_book.availableQuantity}';
  String get soldQuantityLabel => '${_book.soldQuantity}';

  bool get isInStock => _book.isInStock;
  bool get hasDiscountedPrice => _book.discountedPrice != null;

  String get stockStatusLabel => _book.isInStock ? 'In Stock' : 'Out of Stock';

  static String _formatPercent(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }
}
