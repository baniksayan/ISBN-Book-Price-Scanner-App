import 'package:flutter/foundation.dart';

import '../../../../data/repositories/activity_log_repository.dart';
import '../../../../data/repositories/book_repository.dart';
import '../../../../data/repositories/category_repository.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../../domain/models/book.dart';
import '../../../../domain/models/book_category.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// ViewModel managing dynamic creation and editing of catalog [Book] records,
/// including automatic discount %, ISBN-10/13 conversion, buying price floor
/// enforcement, quantity reconciliation, and dynamic categories.
class BookFormViewModel extends ChangeNotifier {
  /// Creates a [BookFormViewModel].
  BookFormViewModel({
    required this._bookRepository,
    required this._categoryRepository,
    this.activityLogRepository,
    this.initialBook,
    String? initialIsbn,
  }) : _isEditing = initialBook != null {
    if (initialBook != null) {
      _title = initialBook!.title;
      _author = initialBook!.author;
      _isbn13 = initialBook!.isbn;
      _isbn10 = initialBook!.isbn10 ?? '';
      _originalMrpText = _formatInputDouble(initialBook!.originalMrp);
      _discountedPriceText = _formatInputDouble(initialBook!.discountedPrice);
      _buyingPriceText = _formatInputDouble(initialBook!.buyingPrice);
      _minSellingPriceText = _formatInputDouble(initialBook!.minSellingPrice);
      _maxDiscountText = _formatInputDouble(initialBook!.maxDiscountPercent);
      _totalQtyText = initialBook!.initialQuantity.toString();
      _soldQtyText = initialBook!.soldQuantity.toString();
      _remainingQtyText = initialBook!.availableQuantity.toString();
      _selectedCategory = initialBook!.category;
      _publisher = initialBook!.publisher;
      _shelfLocation = initialBook!.shelfLocation;
    } else if (initialIsbn != null && initialIsbn.trim().isNotEmpty) {
      _applyIsbnValue(initialIsbn.trim());
    }
  }

  final BookRepository _bookRepository;
  final CategoryRepository _categoryRepository;
  final ActivityLogRepository? activityLogRepository;
  final Book? initialBook;
  final bool _isEditing;

  List<BookCategory> _categories = const [];
  String _title = '';
  String _author = '';
  String _isbn13 = '';
  String _isbn10 = '';
  String _originalMrpText = '';
  String _discountedPriceText = '';
  String _buyingPriceText = '';
  String _minSellingPriceText = '';
  String _maxDiscountText = '';
  String _totalQtyText = '1';
  String _soldQtyText = '0';
  String _remainingQtyText = '1';
  String _selectedCategory = '';
  String _publisher = '';
  String _shelfLocation = '';
  bool _isLoadingCategories = false;
  bool _isSaving = false;
  bool _attemptedSubmit = false;
  String? _formError;

  bool get isEditing => _isEditing;
  bool get isLoadingCategories => _isLoadingCategories;
  bool get isSaving => _isSaving;
  String? get formError => _formError;

  String? get titleError => !_attemptedSubmit || _title.trim().isNotEmpty
      ? null
      : 'Book title is required.';

  String? get authorError => !_attemptedSubmit || _author.trim().isNotEmpty
      ? null
      : 'Author name is required.';

  String? get isbn13Error {
    if (!_attemptedSubmit) return null;
    final norm13 = BookRepository.normalizeIsbn(_isbn13);
    if (norm13.isNotEmpty &&
        (!BookRepository.isValidIsbn(norm13) || norm13.length != 13)) {
      return 'Valid 13 digits required.';
    }
    return null;
  }

  String? get isbn10Error {
    if (!_attemptedSubmit) return null;
    final norm10 = BookRepository.normalizeIsbn(_isbn10);
    if (norm10.isNotEmpty &&
        (!BookRepository.isValidIsbn(norm10) || norm10.length != 10)) {
      return 'Valid 10 chars required.';
    }
    return null;
  }

  String? get mrpError {
    if (!_attemptedSubmit) return null;
    if (_originalMrpText.trim().isNotEmpty && parsedOriginalMrp == null) {
      return 'Invalid amount.';
    }
    return null;
  }

  String? get discountedPriceError {
    if (!_attemptedSubmit) return null;
    if (_discountedPriceText.trim().isNotEmpty &&
        parsedDiscountedPrice == null) {
      return 'Invalid amount.';
    }
    final mrp = parsedOriginalMrp;
    final discounted = parsedDiscountedPrice;
    if (mrp != null && discounted != null && discounted > mrp) {
      return 'Exceeds MRP.';
    }
    return null;
  }

  String? get buyingPriceError {
    if (!_attemptedSubmit) return null;
    if (_buyingPriceText.trim().isNotEmpty && parsedBuyingPrice == null) {
      return 'Invalid cost.';
    }
    return null;
  }

  String? get minFloorError {
    if (!_attemptedSubmit) return null;
    if (_minSellingPriceText.trim().isNotEmpty &&
        parsedMinSellingPrice == null) {
      return 'Invalid floor.';
    }
    if (isSellingBelowMinimumFloor) {
      return 'Above sell price.';
    }
    return null;
  }

  String? get totalQtyError {
    if (!_attemptedSubmit) return null;
    final total = parsedTotalQty;
    if (total == null || total < 0) return 'Min 0.';
    return null;
  }

  String? get soldQtyError {
    if (!_attemptedSubmit) return null;
    final sold = parsedSoldQty;
    if (sold == null || sold < 0) return 'Min 0.';
    return null;
  }

  String? get remainingQtyError {
    if (!_attemptedSubmit) return null;
    final remaining = parsedRemainingQty;
    if (remaining == null || remaining < 0) return 'Min 0.';
    final total = parsedTotalQty;
    final sold = parsedSoldQty;
    if (total != null && sold != null && sold + remaining != total) {
      return 'Check sum.';
    }
    return null;
  }

  List<BookCategory> get categories => List.unmodifiable(_categories);
  String get title => _title;
  String get author => _author;
  String get isbn13 => _isbn13;
  String get isbn10 => _isbn10;
  String get originalMrpText => _originalMrpText;
  String get discountedPriceText => _discountedPriceText;
  String get buyingPriceText => _buyingPriceText;
  String get minSellingPriceText => _minSellingPriceText;
  String get maxDiscountText => _maxDiscountText;
  String get totalQtyText => _totalQtyText;
  String get soldQtyText => _soldQtyText;
  String get remainingQtyText => _remainingQtyText;
  String get selectedCategory => _selectedCategory;
  String get publisher => _publisher;
  String get shelfLocation => _shelfLocation;

  double? get parsedOriginalMrp => _parsePositiveOrZero(_originalMrpText);
  double? get parsedDiscountedPrice =>
      _parsePositiveOrZero(_discountedPriceText);
  double? get parsedBuyingPrice => _parsePositiveOrZero(_buyingPriceText);
  double? get parsedMinSellingPrice =>
      _parsePositiveOrZero(_minSellingPriceText);
  double? get parsedMaxDiscount => _parsePositiveOrZero(_maxDiscountText);

  int? get parsedTotalQty => int.tryParse(_totalQtyText.trim());
  int? get parsedSoldQty => int.tryParse(_soldQtyText.trim());
  int? get parsedRemainingQty => int.tryParse(_remainingQtyText.trim());

  /// Automatically calculated current discount percentage from Original MRP
  /// and Discounted Price.
  double? get calculatedCurrentDiscountPercent {
    final mrp = parsedOriginalMrp;
    final discounted = parsedDiscountedPrice;
    if (mrp == null || mrp <= 0) return null;
    if (discounted == null) return 0;
    return ((mrp - discounted) / mrp * 100).clamp(0, 100);
  }

  /// Customer savings in ₹ compared to Original MRP.
  double? get calculatedSavingsAmount {
    final mrp = parsedOriginalMrp;
    final discounted = parsedDiscountedPrice;
    if (mrp == null || discounted == null) return null;
    return (mrp - discounted).clamp(0, mrp);
  }

  /// Human-readable auto-calculated current discount banner summary.
  String get currentDiscountSummary {
    final mrp = parsedOriginalMrp;
    final discounted = parsedDiscountedPrice;
    if (mrp == null || mrp <= 0) {
      return 'Enter Original MRP and Discounted Price to auto-calculate discount %';
    }
    if (discounted == null) {
      return '0% discount (Sold at Original MRP ${IndianNumberFormatter.formatCurrency(mrp)})';
    }
    if (discounted > mrp) {
      return 'Discounted price exceeds Original MRP';
    }
    final pct = calculatedCurrentDiscountPercent ?? 0;
    final save = calculatedSavingsAmount ?? 0;
    return '${_formatPercent(pct)}% off • Customer saves ${IndianNumberFormatter.formatCurrency(save)}';
  }

  /// Maximum safe discount percentage derived automatically from Original MRP
  /// and Minimum Selling Price when available.
  double? get derivedMaxDiscountPercent {
    final cap = parsedMaxDiscount;
    if (cap != null) return cap;
    final mrp = parsedOriginalMrp;
    final minPrice = parsedMinSellingPrice;
    if (mrp == null || minPrice == null || mrp <= 0) return null;
    return ((mrp - minPrice) / mrp * 100).clamp(0, 100);
  }

  /// Effective customer selling price (`Discounted Price` if set, else `Original MRP`).
  double? get effectiveSellingPrice =>
      parsedDiscountedPrice ?? parsedOriginalMrp;

  /// True if the active selling price falls below the configured minimum selling price.
  bool get isSellingBelowMinimumFloor {
    final minPrice = parsedMinSellingPrice;
    final selling = effectiveSellingPrice;
    if (minPrice == null || minPrice <= 0 || selling == null) return false;
    return selling < minPrice;
  }

  /// Estimated unit profit relative to [parsedBuyingPrice].
  double? get estimatedUnitMargin {
    final selling = effectiveSellingPrice;
    final cost = parsedBuyingPrice;
    if (selling == null || cost == null) return null;
    return selling - cost;
  }

  String? get minPriceViolationMessage {
    final minPrice = parsedMinSellingPrice;
    final selling = effectiveSellingPrice;
    if (minPrice == null || minPrice <= 0 || selling == null) return null;
    if (selling < minPrice) {
      return 'Selling price (${IndianNumberFormatter.formatCurrency(selling)}) is under minimum allowed floor (${IndianNumberFormatter.formatCurrency(minPrice)}).';
    }
    return null;
  }

  String? get marginSummary {
    final margin = estimatedUnitMargin;
    if (margin == null) return null;
    final absFormatted = IndianNumberFormatter.formatCurrency(margin.abs());
    if (margin < 0) return 'Loss of $absFormatted per copy vs buying cost';
    return 'Est. profit +$absFormatted per copy vs buying cost';
  }

  /// Loads dynamic categories offline and ensures initial selection stays valid.
  Future<void> loadCategories() async {
    _isLoadingCategories = true;
    notifyListeners();
    try {
      _categories = await _categoryRepository.getCategories();
      if (_selectedCategory.isEmpty && _categories.isNotEmpty) {
        _selectedCategory = _categories.first.name;
      }
    } finally {
      _isLoadingCategories = false;
      notifyListeners();
    }
  }

  void setTitle(String value) {
    _title = value;
    _clearErrorIfSet();
  }

  void setAuthor(String value) {
    _author = value;
    _clearErrorIfSet();
  }

  /// Updates ISBN-13 and automatically fills ISBN-10 when it is a valid `978` barcode.
  ///
  /// Returns any auto-derived ISBN-10 if populated so the UI controller can sync.
  String? setIsbn13(String value) {
    _isbn13 = value;
    _formError = null;
    final norm13 = BookRepository.normalizeIsbn(value);
    String? derived10;
    if (norm13.length == 13 && norm13.startsWith('978')) {
      derived10 = BookRepository.isbn13ToIsbn10(norm13);
      if (derived10 != null && _isbn10.trim().isEmpty) {
        _isbn10 = derived10;
      }
    }
    notifyListeners();
    return derived10;
  }

  /// Updates ISBN-10 and automatically fills ISBN-13 if blank.
  String? setIsbn10(String value) {
    _isbn10 = value;
    _formError = null;
    final norm10 = BookRepository.normalizeIsbn(value);
    String? derived13;
    if (BookRepository.isValidIsbn(norm10) && norm10.length == 10) {
      derived13 = BookRepository.isbn10ToIsbn13(norm10);
      if (derived13 != null && _isbn13.trim().isEmpty) {
        _isbn13 = derived13;
      }
    }
    notifyListeners();
    return derived13;
  }

  /// Applies a scanned barcode (ISBN-13 or ISBN-10) cleanly to both ISBN fields.
  ({String isbn13, String isbn10}) applyScannedBarcode(String rawBarcode) {
    _applyIsbnValue(rawBarcode);
    notifyListeners();
    return (isbn13: _isbn13, isbn10: _isbn10);
  }

  void _applyIsbnValue(String rawBarcode) {
    final norm = BookRepository.normalizeIsbn(rawBarcode);
    if (norm.length == 13) {
      _isbn13 = norm;
      _isbn10 = BookRepository.isbn13ToIsbn10(norm) ?? _isbn10;
    } else if (norm.length == 10) {
      _isbn10 = norm;
      _isbn13 = BookRepository.isbn10ToIsbn13(norm) ?? _isbn13;
    } else {
      _isbn13 = norm;
    }
  }

  void setOriginalMrp(String value) {
    _originalMrpText = value;
    _formError = null;
    notifyListeners();
  }

  void setDiscountedPrice(String value) {
    _discountedPriceText = value;
    _formError = null;
    notifyListeners();
  }

  void setBuyingPrice(String value) {
    _buyingPriceText = value;
    _formError = null;
    notifyListeners();
  }

  void setMinSellingPrice(String value) {
    _minSellingPriceText = value;
    _formError = null;
    notifyListeners();
  }

  void setMaxDiscount(String value) {
    _maxDiscountText = value;
    _formError = null;
    notifyListeners();
  }

  /// Copies the entered buying price into Minimum Selling Price and returns it.
  String? useBuyingPriceAsMinimum() {
    if (_buyingPriceText.trim().isEmpty) return null;
    _minSellingPriceText = _buyingPriceText.trim();
    _formError = null;
    notifyListeners();
    return _minSellingPriceText;
  }

  /// Updates `Total Qty` and recomputes `Remaining Qty = Total Qty - Sold Qty`.
  String updateTotalQty(String value) {
    _totalQtyText = value;
    _formError = null;
    final total = int.tryParse(value.trim());
    final sold = int.tryParse(_soldQtyText.trim()) ?? 0;
    if (total != null && total >= 0) {
      final rem = (total - sold).clamp(0, total);
      _remainingQtyText = rem.toString();
    }
    notifyListeners();
    return _remainingQtyText;
  }

  /// Updates `Sold Qty` and recomputes `Remaining Qty = Total Qty - Sold Qty`.
  String updateSoldQty(String value) {
    _soldQtyText = value;
    _formError = null;
    final total = int.tryParse(_totalQtyText.trim());
    final sold = int.tryParse(value.trim());
    if (total != null && total >= 0 && sold != null && sold >= 0) {
      final rem = (total - sold).clamp(0, total);
      _remainingQtyText = rem.toString();
    }
    notifyListeners();
    return _remainingQtyText;
  }

  /// Updates `Remaining Qty` directly and adjusts `Sold Qty = Total Qty - Remaining Qty`.
  String updateRemainingQty(String value) {
    _remainingQtyText = value;
    _formError = null;
    final total = int.tryParse(_totalQtyText.trim());
    final rem = int.tryParse(value.trim());
    if (total != null &&
        total >= 0 &&
        rem != null &&
        rem >= 0 &&
        rem <= total) {
      _soldQtyText = (total - rem).toString();
    }
    notifyListeners();
    return _soldQtyText;
  }

  void setCategory(String categoryName) {
    _selectedCategory = categoryName;
    _clearErrorIfSet();
  }

  void setPublisher(String value) {
    _publisher = value;
    _clearErrorIfSet();
  }

  void setShelfLocation(String value) {
    _shelfLocation = value;
    _clearErrorIfSet();
  }

  /// Creates a new dynamic category inline and selects it immediately.
  Future<BookCategory?> addDynamicCategory(
    String name, {
    String description = '',
  }) async {
    try {
      final created = await _categoryRepository.addCategory(
        rawName: name,
        description: description,
      );
      _categories = await _categoryRepository.getCategories(forceRefresh: true);
      _selectedCategory = created.name;
      _formError = null;
      notifyListeners();
      await activityLogRepository?.record(
        category: ActivityCategory.category,
        action: 'Created dynamic category',
        details: created.name,
        reason: 'Added new category while entering book details',
      );
      return created;
    } on ArgumentError catch (e) {
      _formError = e.message?.toString() ?? 'Invalid category name.';
      notifyListeners();
      return null;
    }
  }

  /// Validates every field and saves the dynamic [Book] offline.
  Future<Book?> save() async {
    _attemptedSubmit = true;
    final validationError = validate();
    if (validationError != null) {
      _formError = validationError;
      notifyListeners();
      return null;
    }

    _isSaving = true;
    _formError = null;
    notifyListeners();

    try {
      final totalQty = parsedTotalQty!;
      final remainingQty = parsedRemainingQty!;
      final norm13 = BookRepository.normalizeIsbn(_isbn13);
      final norm10 = BookRepository.normalizeIsbn(_isbn10);

      final bookToSave = Book(
        serialNumber: initialBook?.serialNumber,
        isbn: norm13,
        isbn10: norm10.isEmpty ? null : norm10,
        title: _title.trim(),
        author: _author.trim(),
        initialQuantity: totalQty,
        availableQuantity: remainingQty,
        originalMrp: parsedOriginalMrp,
        discountedPrice: parsedDiscountedPrice,
        buyingPrice: parsedBuyingPrice,
        minSellingPrice: parsedMinSellingPrice,
        maxDiscountPercent: derivedMaxDiscountPercent,
        publisher: _publisher.trim(),
        category: _selectedCategory.trim(),
        shelfLocation: _shelfLocation.trim(),
      );

      final saved = await _bookRepository.saveBook(
        bookToSave,
        replacingCatalogKey: initialBook?.catalogKey,
      );

      await activityLogRepository?.record(
        category: ActivityCategory.catalog,
        action: _isEditing ? 'Updated book details' : 'Added book to catalog',
        details:
            '${saved.title} • Qty ${saved.availableQuantity}/${saved.initialQuantity} (${saved.category.isEmpty ? 'Uncategorized' : saved.category})',
        reason: _isEditing
            ? 'Edited dynamic catalog book entry'
            : 'Added new dynamic catalog entry via menu',
      );
      return saved;
    } on ArgumentError catch (e) {
      _formError = e.message?.toString() ?? 'Could not save book.';
      return null;
    } catch (_) {
      _formError = 'Unable to save book. Please verify your inputs.';
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Runs comprehensive field and pricing-floor validation, returning an error string or `null`.
  String? validate() {
    if (_title.trim().isEmpty) return 'Book title is required.';
    if (_author.trim().isEmpty) return 'Author name is required.';

    final norm13 = BookRepository.normalizeIsbn(_isbn13);
    if (norm13.isNotEmpty &&
        (!BookRepository.isValidIsbn(norm13) || norm13.length != 13)) {
      return 'ISBN-13 must be a valid 13-digit number (or leave blank).';
    }

    final norm10 = BookRepository.normalizeIsbn(_isbn10);
    if (norm10.isNotEmpty &&
        (!BookRepository.isValidIsbn(norm10) || norm10.length != 10)) {
      return 'ISBN-10 must be 10 characters ending in a digit or X (or leave blank).';
    }

    if (_originalMrpText.trim().isNotEmpty && parsedOriginalMrp == null) {
      return 'Original MRP must be a valid non-negative number.';
    }
    if (_discountedPriceText.trim().isNotEmpty &&
        parsedDiscountedPrice == null) {
      return 'Discounted price must be a valid non-negative number.';
    }
    if (_buyingPriceText.trim().isNotEmpty && parsedBuyingPrice == null) {
      return 'Our buying price must be a valid non-negative number.';
    }
    if (_minSellingPriceText.trim().isNotEmpty &&
        parsedMinSellingPrice == null) {
      return 'Minimum selling price must be a valid non-negative number.';
    }

    final mrp = parsedOriginalMrp;
    final discounted = parsedDiscountedPrice;
    if (mrp != null && discounted != null && discounted > mrp) {
      return 'Discounted price cannot exceed Original MRP.';
    }

    final minViolation = minPriceViolationMessage;
    if (minViolation != null) {
      return minViolation;
    }

    final total = parsedTotalQty;
    final sold = parsedSoldQty;
    final remaining = parsedRemainingQty;
    if (total == null || total < 0) {
      return 'Total quantity must be 0 or greater.';
    }
    if (sold == null || sold < 0) {
      return 'Sold quantity must be 0 or greater.';
    }
    if (remaining == null || remaining < 0) {
      return 'Remaining quantity must be 0 or greater.';
    }
    if (sold + remaining != total) {
      return 'Sold Qty ($sold) + Remaining Qty ($remaining) must equal Total Qty ($total).';
    }

    return null;
  }

  void _clearErrorIfSet() {
    if (_formError != null) {
      _formError = null;
    }
    notifyListeners();
  }

  static double? _parsePositiveOrZero(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final val = double.tryParse(trimmed);
    if (val == null || val.isNaN || val.isInfinite || val < 0) return null;
    return val;
  }

  static String _formatInputDouble(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }

  static String _formatPercent(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }
}
