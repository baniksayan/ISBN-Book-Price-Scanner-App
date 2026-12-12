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
    this.maxDiscountPercent,
    this.currencySymbol = '₹',
    this.publisher = '',
    this.category = '',
    this.shelfLocation = '',
  });

  /// Row/catalog serial number (`No.`) from the inventory sheet, if assigned.
  final int? serialNumber;

  /// Normalized ISBN-13 barcode string (e.g. `9780143461159`).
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

  /// Current selling price after discount, or `null` if not configured.
  final double? discountedPrice;

  /// Maximum allowed discount percentage for this title, or `null` if not configured.
  final double? maxDiscountPercent;

  /// Currency symbol used to format prices.
  final String currencySymbol;

  /// Publisher name.
  final String publisher;

  /// Book genre or category.
  final String category;

  /// Physical shelf or aisle location in the store.
  final String shelfLocation;

  /// Stable unique identifier even when an entry lacks a verified ISBN.
  String get catalogKey =>
      isbn.isNotEmpty ? isbn : '${serialNumber ?? 0}:${title.toLowerCase()}';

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

  /// Number of copies sold or allocated from initial stock.
  int get soldQuantity =>
      (initialQuantity - availableQuantity).clamp(0, initialQuantity);

  /// Whether at least one copy is currently available.
  bool get isInStock => availableQuantity > 0;

  /// Returns a copy of this [Book] with updated stock quantities.
  Book copyWith({int? initialQuantity, int? availableQuantity}) {
    return Book(
      serialNumber: serialNumber,
      isbn: isbn,
      isbn10: isbn10,
      title: title,
      author: author,
      initialQuantity: initialQuantity ?? this.initialQuantity,
      availableQuantity: availableQuantity ?? this.availableQuantity,
      originalMrp: originalMrp,
      discountedPrice: discountedPrice,
      maxDiscountPercent: maxDiscountPercent,
      currencySymbol: currencySymbol,
      publisher: publisher,
      category: category,
      shelfLocation: shelfLocation,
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
