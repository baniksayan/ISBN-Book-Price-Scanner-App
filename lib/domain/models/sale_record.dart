/// Immutable domain model representing a book sale logged for today.
class SaleRecord {
  /// Creates a [SaleRecord].
  const SaleRecord({
    required this.id,
    required this.catalogKey,
    required this.isbn,
    required this.title,
    required this.author,
    this.category = '',
    required this.unitMrp,
    this.unitSellingPrice,
    this.currencySymbol = '₹',
    required this.quantity,
    required this.soldAt,
  });

  /// Parses a [SaleRecord] from a persisted JSON map.
  factory SaleRecord.fromJson(Map<String, dynamic> json) {
    return SaleRecord(
      id: json['id'] as String? ?? '',
      catalogKey: json['catalog_key'] as String? ?? '',
      isbn: json['isbn'] as String? ?? '',
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? '',
      category: json['category'] as String? ?? '',
      unitMrp: (json['unit_mrp'] as num?)?.toDouble(),
      unitSellingPrice: (json['unit_selling_price'] as num?)?.toDouble(),
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      soldAt:
          DateTime.tryParse(json['sold_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  final String id;
  final String catalogKey;
  final String isbn;
  final String title;
  final String author;
  final String category;
  final double? unitMrp;
  final double? unitSellingPrice;
  final String currencySymbol;
  final int quantity;
  final DateTime soldAt;

  /// Effective price per unit (discounted price if configured, else original MRP).
  double? get effectiveUnitPrice => unitSellingPrice ?? unitMrp;

  /// Total value for this line item, or `0` if price is not verified.
  double get lineTotal => (effectiveUnitPrice ?? 0) * quantity;

  /// Converts this record to JSON for local persistence.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'catalog_key': catalogKey,
      'isbn': isbn,
      'title': title,
      'author': author,
      'category': category,
      'unit_mrp': unitMrp,
      'unit_selling_price': unitSellingPrice,
      'currency_symbol': currencySymbol,
      'quantity': quantity,
      'sold_at': soldAt.toIso8601String(),
    };
  }
}
