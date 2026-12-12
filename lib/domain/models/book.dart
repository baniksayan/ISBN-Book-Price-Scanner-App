/// Immutable domain model representing a book in the store inventory.
class Book {
  /// Creates a [Book] domain entity.
  const Book({
    required this.isbn,
    required this.title,
    required this.author,
    required this.initialQuantity,
    required this.availableQuantity,
    required this.originalMrp,
    required this.discountedPrice,
    required this.maxDiscountPercent,
    this.currencySymbol = '₹',
    this.publisher = '',
    this.category = '',
    this.shelfLocation = '',
  });

  /// Normalized ISBN-13 barcode string (e.g. `9780143461159`).
  final String isbn;

  /// Book title.
  final String title;

  /// Author name(s).
  final String author;

  /// Total initial stock received by the store.
  final int initialQuantity;

  /// Remaining available copies in stock.
  final int availableQuantity;

  /// Original printed Maximum Retail Price (MRP).
  final double originalMrp;

  /// Current selling price after discount.
  final double discountedPrice;

  /// Maximum allowed discount percentage for this title.
  final double maxDiscountPercent;

  /// Currency symbol used to format prices.
  final String currencySymbol;

  /// Publisher name.
  final String publisher;

  /// Book genre or category.
  final String category;

  /// Physical shelf or aisle location in the store.
  final String shelfLocation;

  /// Amount saved compared to [originalMrp].
  double get savingsAmount =>
      (originalMrp - discountedPrice).clamp(0, originalMrp);

  /// Applied discount percentage based on [originalMrp] and [discountedPrice].
  double get appliedDiscountPercent {
    if (originalMrp <= 0) return 0;
    return ((originalMrp - discountedPrice) / originalMrp * 100).clamp(0, 100);
  }

  /// Number of copies sold or allocated from initial stock.
  int get soldQuantity =>
      (initialQuantity - availableQuantity).clamp(0, initialQuantity);

  /// Whether at least one copy is currently available.
  bool get isInStock => availableQuantity > 0;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Book &&
        other.isbn == isbn &&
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
    isbn,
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
