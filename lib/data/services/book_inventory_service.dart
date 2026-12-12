import '../models/book_api_model.dart';

/// Contract for fetching raw book inventory data by ISBN barcode.
abstract interface class BookInventoryService {
  /// Fetches a [BookApiModel] matching [isbn], or `null` if not found.
  Future<BookApiModel?> fetchBookByIsbn(String isbn);
}

/// In-memory bookstore catalog service simulating a store inventory backend.
class LocalBookInventoryService implements BookInventoryService {
  LocalBookInventoryService({List<BookApiModel>? seedBooks})
    : _catalog = {
        for (final book in seedBooks ?? _defaultCatalog) book.isbn: book,
      };

  final Map<String, BookApiModel> _catalog;

  static const List<BookApiModel> _defaultCatalog = [
    BookApiModel(
      isbn: '9780143461159',
      title: 'The Housemaid',
      author: 'Freida McFadden',
      totalInitialQty: 40,
      remainingAvailableQty: 14,
      originalMrp: 499.0,
      discountedPrice: 374.0,
      maxDiscountPercent: 30.0,
      publisher: 'Penguin Select',
      category: 'Psychological Thriller',
      shelfLocation: 'Aisle 3 • Rack B',
    ),
    BookApiModel(
      isbn: '9781847941831',
      title: 'Atomic Habits',
      author: 'James Clear',
      totalInitialQty: 60,
      remainingAvailableQty: 22,
      originalMrp: 799.0,
      discountedPrice: 559.0,
      maxDiscountPercent: 35.0,
      publisher: 'Random House Business',
      category: 'Self-Help',
      shelfLocation: 'Aisle 1 • Rack A',
    ),
    BookApiModel(
      isbn: '9780062315007',
      title: 'The Alchemist',
      author: 'Paulo Coelho',
      totalInitialQty: 50,
      remainingAvailableQty: 19,
      originalMrp: 399.0,
      discountedPrice: 299.0,
      maxDiscountPercent: 25.0,
      publisher: 'HarperCollins',
      category: 'Fiction',
      shelfLocation: 'Aisle 2 • Rack C',
    ),
    BookApiModel(
      isbn: '9781786330895',
      title: 'Ikigai: The Japanese Secret to a Long and Happy Life',
      author: 'Héctor García & Francesc Miralles',
      totalInitialQty: 35,
      remainingAvailableQty: 9,
      originalMrp: 550.0,
      discountedPrice: 412.0,
      maxDiscountPercent: 30.0,
      publisher: 'Hutchinson',
      category: 'Lifestyle & Philosophy',
      shelfLocation: 'Aisle 1 • Rack D',
    ),
    BookApiModel(
      isbn: '9780857197689',
      title: 'The Psychology of Money',
      author: 'Morgan Housel',
      totalInitialQty: 45,
      remainingAvailableQty: 0,
      originalMrp: 499.0,
      discountedPrice: 349.0,
      maxDiscountPercent: 30.0,
      publisher: 'Harriman House',
      category: 'Personal Finance',
      shelfLocation: 'Aisle 4 • Rack A',
    ),
    BookApiModel(
      isbn: '9780141036144',
      title: '1984',
      author: 'George Orwell',
      totalInitialQty: 30,
      remainingAvailableQty: 11,
      originalMrp: 299.0,
      discountedPrice: 239.0,
      maxDiscountPercent: 25.0,
      publisher: 'Penguin Classics',
      category: 'Classic Fiction',
      shelfLocation: 'Aisle 2 • Rack A',
    ),
  ];

  @override
  Future<BookApiModel?> fetchBookByIsbn(String isbn) async {
    return _catalog[isbn];
  }
}
