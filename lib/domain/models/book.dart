/// Immutable domain model representing a book in the store inventory.
class Book {
  /// Creates a [Book] domain entity.
  const Book({
    this.serialNumber,
    required this.isbn,
    this.isbn10,
    required this.title,
    required this.author,
    required this.initialQuantity,
    required this.availableQuantity,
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

  static const Object _unset = Object();

  /// Row/catalog serial number (`No.`) from the inventory catalog, if assigned.
  final int? serialNumber;

  /// Primary ISBN-13 barcode string (e.g. `9780143461159`), or fallback code.
  final String isbn;

  /// Normalized ISBN-10 string (e.g. `014346115X`), if available.
  final String? isbn10;

  /// Book title.
  final String title;

  /// Author name(s).
  final String author;

  /// Total initial stock received by the store.
  final int initialQuantity;

  /// Remaining available copies in stock.
  final int availableQuantity;

  /// Original printed Maximum Retail Price (MRP), or `null` if not verified.
  final double? originalMrp;

  /// Current selling price after discount, or `null` if sold at MRP.
  final double? discountedPrice;

  /// Store's purchase/acquisition cost per copy, or `null` if not set.
  final double? buyingPrice;

  /// Minimum allowed selling price floor (e.g. under ₹50 cannot sell).
  final double? minSellingPrice;

  /// Maximum allowed discount percentage for this title, or `null` if not configured.
  final double? maxDiscountPercent;

  /// Currency symbol used to format prices.
  final String currencySymbol;

  /// Publisher name.
  final String publisher;

  /// Book investment/inventory category name.
  final String category;

  /// Physical shelf or aisle location in the store.
  final String shelfLocation;

  /// Stable unique identifier even when an entry lacks a verified ISBN.
  String get catalogKey {
    if (isbn.isNotEmpty) return isbn;
    final norm10 = isbn10?.trim().toUpperCase();
    if (norm10 != null && norm10.isNotEmpty) return norm10;
    return '${serialNumber ?? 0}:${title.toLowerCase()}';
  }

  /// Active customer selling price (discounted price when configured, else MRP).
  double? get effectiveSellingPrice => discountedPrice ?? originalMrp;

  /// Amount saved compared to [originalMrp], or `null` if pricing is incomplete.
  double? get savingsAmount {
    final mrp = originalMrp;
    final discounted = discountedPrice;
    if (mrp == null || discounted == null) return null;
    return (mrp - discounted).clamp(0, mrp);
  }

  /// Applied discount percentage based on [originalMrp] and [discountedPrice].
  double? get appliedDiscountPercent {
    final mrp = originalMrp;
    final discounted = discountedPrice;
    if (mrp == null || discounted == null || mrp <= 0) return null;
    return ((mrp - discounted) / mrp * 100).clamp(0, 100);
  }

  /// Effective maximum allowed discount percentage from explicit cap or [minSellingPrice].
  double? get effectiveMaxDiscountPercent {
    if (maxDiscountPercent != null) return maxDiscountPercent;
    final mrp = originalMrp;
    final minPrice = minSellingPrice;
    if (mrp == null || minPrice == null || mrp <= 0) return null;
    return ((mrp - minPrice) / mrp * 100).clamp(0, 100);
  }

  /// Whether selling at [effectiveSellingPrice] is blocked by [minSellingPrice].
  bool get isBlockedBelowMinPrice {
    final minPrice = minSellingPrice;
    if (minPrice == null || minPrice <= 0) return false;
    final selling = effectiveSellingPrice;
    if (selling == null) return true;
    return selling < minPrice;
  }

  /// Estimated unit margin when both [effectiveSellingPrice] and [buyingPrice] exist.
  double? get profitPerCopy {
    final selling = effectiveSellingPrice;
    final cost = buyingPrice;
    if (selling == null || cost == null) return null;
    return selling - cost;
  }

  /// Number of copies sold or allocated from initial stock.
  int get soldQuantity =>
      (initialQuantity - availableQuantity).clamp(0, initialQuantity);

  /// Whether at least one copy is currently available.
  bool get isInStock => availableQuantity > 0;

  /// Returns a copy of this [Book] with updated properties.
  Book copyWith({
    Object? serialNumber = _unset,
    String? isbn,
    Object? isbn10 = _unset,
    String? title,
    String? author,
    int? initialQuantity,
    int? availableQuantity,
    Object? originalMrp = _unset,
    Object? discountedPrice = _unset,
    Object? buyingPrice = _unset,
    Object? minSellingPrice = _unset,
    Object? maxDiscountPercent = _unset,
    String? currencySymbol,
    String? publisher,
    String? category,
    String? shelfLocation,
  }) {
    return Book(
      serialNumber: identical(serialNumber, _unset)
          ? this.serialNumber
          : serialNumber as int?,
      isbn: isbn ?? this.isbn,
      isbn10: identical(isbn10, _unset) ? this.isbn10 : isbn10 as String?,
      title: title ?? this.title,
      author: author ?? this.author,
      initialQuantity: initialQuantity ?? this.initialQuantity,
      availableQuantity: availableQuantity ?? this.availableQuantity,
      originalMrp: identical(originalMrp, _unset)
          ? this.originalMrp
          : (originalMrp as num?)?.toDouble(),
      discountedPrice: identical(discountedPrice, _unset)
          ? this.discountedPrice
          : (discountedPrice as num?)?.toDouble(),
      buyingPrice: identical(buyingPrice, _unset)
          ? this.buyingPrice
          : (buyingPrice as num?)?.toDouble(),
      minSellingPrice: identical(minSellingPrice, _unset)
          ? this.minSellingPrice
          : (minSellingPrice as num?)?.toDouble(),
      maxDiscountPercent: identical(maxDiscountPercent, _unset)
          ? this.maxDiscountPercent
          : (maxDiscountPercent as num?)?.toDouble(),
      currencySymbol: currencySymbol ?? this.currencySymbol,
      publisher: publisher ?? this.publisher,
      category: category ?? this.category,
      shelfLocation: shelfLocation ?? this.shelfLocation,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Book &&
        other.serialNumber == serialNumber &&
        other.isbn == isbn &&
        other.isbn10 == isbn10 &&
        other.title == title &&
        other.author == author &&
        other.initialQuantity == initialQuantity &&
        other.availableQuantity == availableQuantity &&
        other.originalMrp == originalMrp &&
        other.discountedPrice == discountedPrice &&
        other.buyingPrice == buyingPrice &&
        other.minSellingPrice == minSellingPrice &&
        other.maxDiscountPercent == maxDiscountPercent &&
        other.currencySymbol == currencySymbol &&
        other.publisher == publisher &&
        other.category == category &&
        other.shelfLocation == shelfLocation;
  }

  @override
  int get hashCode => Object.hash(
    serialNumber,
    isbn,
    isbn10,
    title,
    author,
    initialQuantity,
    availableQuantity,
    originalMrp,
    discountedPrice,
    buyingPrice,
    minSellingPrice,
    maxDiscountPercent,
    currencySymbol,
    publisher,
    category,
    shelfLocation,
  );

  @override
  String toString() =>
      'Book(isbn: $isbn, title: $title, author: $author, mrp: $originalMrp)';
}
