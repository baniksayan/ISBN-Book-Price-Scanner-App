/// Raw data transfer model representing a book record from an API or local store.
class BookApiModel {
  /// Creates a [BookApiModel].
  const BookApiModel({
    this.serialNumber,
    required this.isbn,
    this.isbn10,
    required this.title,
    required this.author,
    required this.totalInitialQty,
    required this.remainingAvailableQty,
    required this.originalMrp,
    this.discountedPrice,
    this.buyingPrice,
    this.minSellingPrice,
    this.maxDiscountPercent,
    this.currencySymbol = '₹',
    this.publisher = '',
    this.category = '',
    this.shelfLocation = '',
  });

  /// Parses a JSON map into a [BookApiModel].
  factory BookApiModel.fromJson(Map<String, dynamic> json) {
    return BookApiModel(
      serialNumber: (json['serial_number'] as num?)?.toInt(),
      isbn: json['isbn'] as String? ?? '',
      isbn10: json['isbn_10'] as String?,
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? '',
      totalInitialQty: (json['total_initial_qty'] as num?)?.toInt() ?? 0,
      remainingAvailableQty:
          (json['remaining_available_qty'] as num?)?.toInt() ?? 0,
      originalMrp: (json['original_mrp'] as num?)?.toDouble(),
      discountedPrice: (json['discounted_price'] as num?)?.toDouble(),
      buyingPrice: (json['buying_price'] as num?)?.toDouble(),
      minSellingPrice: (json['min_selling_price'] as num?)?.toDouble(),
      maxDiscountPercent: (json['max_discount_percent'] as num?)?.toDouble(),
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      publisher: json['publisher'] as String? ?? '',
      category: json['category'] as String? ?? '',
      shelfLocation: json['shelf_location'] as String? ?? '',
    );
  }

  final int? serialNumber;
  final String isbn;
  final String? isbn10;
  final String title;
  final String author;
  final int totalInitialQty;
  final int remainingAvailableQty;
  final double? originalMrp;
  final double? discountedPrice;
  final double? buyingPrice;
  final double? minSellingPrice;
  final double? maxDiscountPercent;
  final String currencySymbol;
  final String publisher;
  final String category;
  final String shelfLocation;

  /// Converts this DTO back into a JSON map.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'serial_number': serialNumber,
      'isbn': isbn,
      'isbn_10': isbn10,
      'title': title,
      'author': author,
      'total_initial_qty': totalInitialQty,
      'remaining_available_qty': remainingAvailableQty,
      'original_mrp': originalMrp,
      'discounted_price': discountedPrice,
      'buying_price': buyingPrice,
      'min_selling_price': minSellingPrice,
      'max_discount_percent': maxDiscountPercent,
      'currency_symbol': currencySymbol,
      'publisher': publisher,
      'category': category,
      'shelf_location': shelfLocation,
    };
  }
}
