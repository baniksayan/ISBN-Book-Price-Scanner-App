/// Immutable domain model representing a recorded book sale entry.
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
    this.catalogSellingPrice,
    this.unitBuyingPrice,
    this.unitMinSellingPrice,
    this.currencySymbol = '₹',
    this.isPriceEdited = false,
    required this.quantity,
    required this.soldAt,
  });

  static const Object _unset = Object();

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
      catalogSellingPrice: (json['catalog_selling_price'] as num?)?.toDouble(),
      unitBuyingPrice: (json['unit_buying_price'] as num?)?.toDouble(),
      unitMinSellingPrice: (json['unit_min_selling_price'] as num?)?.toDouble(),
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      isPriceEdited: json['is_price_edited'] as bool? ?? false,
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

  /// Snapshot of the catalog's listed selling price at sale time (before any manual bill discount).
  final double? catalogSellingPrice;

  /// Optional snapshot of store purchase cost for reference while adjusting bill price.
  final double? unitBuyingPrice;

  /// Optional snapshot of minimum allowed selling floor for warning hints.
  final double? unitMinSellingPrice;

  final String currencySymbol;

  /// Whether the cashier manually edited this bill's unit selling price after checkout.
  final bool isPriceEdited;

  final int quantity;
  final DateTime soldAt;

  /// Effective price per unit (negotiated/discounted selling price if set, else original MRP).
  double? get effectiveUnitPrice => unitSellingPrice ?? unitMrp;

  /// Original listed price prior to manual adjustment, if available.
  double? get baselineListedPrice => catalogSellingPrice ?? unitMrp;

  /// Whether the billed price was manually adjusted or differs from catalog listed price.
  bool get hasManualPriceAdjustment {
    if (isPriceEdited) return true;
    final billed = unitSellingPrice;
    final baseline = catalogSellingPrice;
    if (billed == null || baseline == null) return false;
    return (billed - baseline).abs() > 0.009;
  }

  /// Total value for this line item, or `0` if price is not verified.
  double get lineTotal => (effectiveUnitPrice ?? 0) * quantity;

  /// Returns an updated copy of this [SaleRecord].
  SaleRecord copyWith({
    String? id,
    String? catalogKey,
    String? isbn,
    String? title,
    String? author,
    String? category,
    Object? unitMrp = _unset,
    Object? unitSellingPrice = _unset,
    Object? catalogSellingPrice = _unset,
    Object? unitBuyingPrice = _unset,
    Object? unitMinSellingPrice = _unset,
    String? currencySymbol,
    bool? isPriceEdited,
    int? quantity,
    DateTime? soldAt,
  }) {
    return SaleRecord(
      id: id ?? this.id,
      catalogKey: catalogKey ?? this.catalogKey,
      isbn: isbn ?? this.isbn,
      title: title ?? this.title,
      author: author ?? this.author,
      category: category ?? this.category,
      unitMrp: identical(unitMrp, _unset) ? this.unitMrp : unitMrp as double?,
      unitSellingPrice: identical(unitSellingPrice, _unset)
          ? this.unitSellingPrice
          : unitSellingPrice as double?,
      catalogSellingPrice: identical(catalogSellingPrice, _unset)
          ? this.catalogSellingPrice
          : catalogSellingPrice as double?,
      unitBuyingPrice: identical(unitBuyingPrice, _unset)
          ? this.unitBuyingPrice
          : unitBuyingPrice as double?,
      unitMinSellingPrice: identical(unitMinSellingPrice, _unset)
          ? this.unitMinSellingPrice
          : unitMinSellingPrice as double?,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      isPriceEdited: isPriceEdited ?? this.isPriceEdited,
      quantity: quantity ?? this.quantity,
      soldAt: soldAt ?? this.soldAt,
    );
  }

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
      if (catalogSellingPrice != null)
        'catalog_selling_price': catalogSellingPrice,
      if (unitBuyingPrice != null) 'unit_buying_price': unitBuyingPrice,
      if (unitMinSellingPrice != null)
        'unit_min_selling_price': unitMinSellingPrice,
      'currency_symbol': currencySymbol,
      if (isPriceEdited) 'is_price_edited': true,
      'quantity': quantity,
      'sold_at': soldAt.toIso8601String(),
    };
  }
}
