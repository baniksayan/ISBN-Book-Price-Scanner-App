/// Raw data transfer model representing a book record from an API or database.
class BookApiModel {
  /// Creates a [BookApiModel].
  const BookApiModel({
    required this.isbn,
    required this.title,
    required this.author,
    required this.totalInitialQty,
    required this.remainingAvailableQty,
    required this.originalMrp,
    required this.discountedPrice,
    required this.maxDiscountPercent,
    this.currencySymbol = '₹',
    this.publisher = '',
    this.category = '',
    this.shelfLocation = '',
  });

  /// Parses a JSON map into a [BookApiModel].
  factory BookApiModel.fromJson(Map<String, dynamic> json) {
    return BookApiModel(
      isbn: json['isbn'] as String? ?? '',
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? '',
      totalInitialQty: (json['total_initial_qty'] as num?)?.toInt() ?? 0,
      remainingAvailableQty:
          (json['remaining_available_qty'] as num?)?.toInt() ?? 0,
      originalMrp: (json['original_mrp'] as num?)?.toDouble() ?? 0,
      discountedPrice: (json['discounted_price'] as num?)?.toDouble() ?? 0,
      maxDiscountPercent:
          (json['max_discount_percent'] as num?)?.toDouble() ?? 0,
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      publisher: json['publisher'] as String? ?? '',
      category: json['category'] as String? ?? '',
      shelfLocation: json['shelf_location'] as String? ?? '',
    );
  }

  final String isbn;
  final String title;
  final String author;
  final int totalInitialQty;
  final int remainingAvailableQty;
  final double originalMrp;
  final double discountedPrice;
  final double maxDiscountPercent;
  final String currencySymbol;
  final String publisher;
  final String category;
  final String shelfLocation;

  /// Converts this DTO back into a JSON map.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'isbn': isbn,
      'title': title,
      'author': author,
      'total_initial_qty': totalInitialQty,
      'remaining_available_qty': remainingAvailableQty,
      'original_mrp': originalMrp,
      'discounted_price': discountedPrice,
      'max_discount_percent': maxDiscountPercent,
      'currency_symbol': currencySymbol,
      'publisher': publisher,
      'category': category,
      'shelf_location': shelfLocation,
    };
  }
}
