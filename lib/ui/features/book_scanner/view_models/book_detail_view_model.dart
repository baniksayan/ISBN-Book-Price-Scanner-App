import 'package:flutter/foundation.dart';

import '../../../../domain/models/book.dart';
import 'book_scanner_view_model.dart';

/// ViewModel preparing full inventory and pricing details for [BookDetailView].
class BookDetailViewModel extends ChangeNotifier {
  /// Creates a [BookDetailViewModel] for [_book].
  BookDetailViewModel({required this._book});

  final Book _book;

  /// Underlying domain model.
  Book get book => _book;

  String get title => _book.title;
  String get author => _book.author;
  String get isbn => _book.isbn;
  String get publisher => _book.publisher;
  String get category => _book.category;
  String get shelfLocation => _book.shelfLocation;

  String get originalMrpLabel => BookScannerViewModel.formatPrice(
    _book.originalMrp,
    currencySymbol: _book.currencySymbol,
  );

  String get discountedPriceLabel => BookScannerViewModel.formatPrice(
    _book.discountedPrice,
    currencySymbol: _book.currencySymbol,
  );

  String get savingsLabel => BookScannerViewModel.formatPrice(
    _book.savingsAmount,
    currencySymbol: _book.currencySymbol,
  );

  String get maxDiscountLabel => '${_formatPercent(_book.maxDiscountPercent)}%';

  String get appliedDiscountLabel =>
      '${_formatPercent(_book.appliedDiscountPercent)}%';

  String get initialQuantityLabel => '${_book.initialQuantity}';
  String get availableQuantityLabel => '${_book.availableQuantity}';
  String get soldQuantityLabel => '${_book.soldQuantity}';

  bool get isInStock => _book.isInStock;

  String get stockStatusLabel => _book.isInStock ? 'In Stock' : 'Out of Stock';

  static String _formatPercent(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }
}
