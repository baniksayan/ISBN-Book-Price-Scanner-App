import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../domain/models/book.dart';
import '../../../core/app_theme.dart';
import '../../../core/formatters/indian_number_formatter.dart';
import '../../book_scanner/views/widgets/scanner_overlay.dart';
import '../view_models/book_form_view_model.dart';
import 'widgets/category_form_dialog.dart';

/// Optional callback to scan a barcode and return the raw string (used in tests or custom sheets).
typedef BarcodeScanCallback = Future<String?> Function(BuildContext context);

/// Dynamic form screen to create or edit a catalog [Book] with automatic
/// discount calculation, buying/minimum floor protection, ISBN-10/13 conversion,
/// quantity sync, and dynamic category assignment.
class BookFormView extends StatefulWidget {
  /// Creates a [BookFormView].
  const BookFormView({super.key, required this.viewModel, this.onScanBarcode});

  final BookFormViewModel viewModel;
  final BarcodeScanCallback? onScanBarcode;

  @override
  State<BookFormView> createState() => _BookFormViewState();
}

class _BookFormViewState extends State<BookFormView> {
  late final ScrollController _scrollController;
  late final TextEditingController _titleController;
  late final TextEditingController _authorController;
  late final TextEditingController _isbn13Controller;
  late final TextEditingController _isbn10Controller;
  late final TextEditingController _mrpController;
  late final TextEditingController _discountedPriceController;
  late final TextEditingController _buyingPriceController;
  late final TextEditingController _minSellingPriceController;
  late final TextEditingController _totalQtyController;
  late final TextEditingController _soldQtyController;
  late final TextEditingController _remainingQtyController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    final vm = widget.viewModel;
    _titleController = TextEditingController(text: vm.title);
    _authorController = TextEditingController(text: vm.author);
    _isbn13Controller = TextEditingController(text: vm.isbn13);
    _isbn10Controller = TextEditingController(text: vm.isbn10);
    _mrpController = TextEditingController(text: vm.originalMrpText);
    _discountedPriceController = TextEditingController(
      text: vm.discountedPriceText,
    );
    _buyingPriceController = TextEditingController(text: vm.buyingPriceText);
    _minSellingPriceController = TextEditingController(
      text: vm.minSellingPriceText,
    );
    _totalQtyController = TextEditingController(text: vm.totalQtyText);
    _soldQtyController = TextEditingController(text: vm.soldQtyText);
    _remainingQtyController = TextEditingController(text: vm.remainingQtyText);
    vm.loadCategories();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _authorController.dispose();
    _isbn13Controller.dispose();
    _isbn10Controller.dispose();
    _mrpController.dispose();
    _discountedPriceController.dispose();
    _buyingPriceController.dispose();
    _minSellingPriceController.dispose();
    _totalQtyController.dispose();
    _soldQtyController.dispose();
    _remainingQtyController.dispose();
    super.dispose();
  }

  void _syncController(TextEditingController controller, String nextValue) {
    if (controller.text == nextValue) return;
    controller.value = TextEditingValue(
      text: nextValue,
      selection: TextSelection.collapsed(offset: nextValue.length),
    );
  }

  Future<void> _scanBarcode() async {
    String? rawCode;
    if (widget.onScanBarcode != null) {
      rawCode = await widget.onScanBarcode!(context);
    } else {
      rawCode = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppTheme.cardWhite,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const _QuickBarcodeScanSheet(),
      );
    }

    if (rawCode == null || rawCode.trim().isEmpty || !mounted) return;
    final synced = widget.viewModel.applyScannedBarcode(rawCode);
    _syncController(_isbn13Controller, synced.isbn13);
    _syncController(_isbn10Controller, synced.isbn10);
  }

  Future<void> _openQuickAddCategory() async {
    final existing = widget.viewModel.categories;
    final result = await showDialog<CategoryFormResult>(
      context: context,
      builder: (_) => CategoryFormDialog(
        validateDuplicate: (trimmedName) {
          final norm = trimmedName.toLowerCase();
          final dup = existing.any((c) => c.name.trim().toLowerCase() == norm);
          return dup ? 'Category "$trimmedName" already exists.' : null;
        },
      ),
    );
    if (result == null || !mounted) return;
    await widget.viewModel.addDynamicCategory(
      result.name,
      description: result.description,
    );
  }

  Future<void> _handleSave() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final saved = await widget.viewModel.save();
    if (!mounted) return;
    if (saved != null) {
      Navigator.of(context).pop(saved);
    } else if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final textTheme = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(
            title: Text(vm.isEditing ? 'Edit Book Details' : 'Add New Book'),
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  key: const Key('book_form_scroll_view'),
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (vm.formError != null) ...[
                        _ValidationBanner(
                          key: const Key('book_form_error_banner'),
                          message: vm.formError!,
                        ),
                        const SizedBox(height: 12),
                      ],
                      _FormCard(
                        title: 'Book Information & Category',
                        children: [
                          TextField(
                            key: const Key('book_form_title_input'),
                            controller: _titleController,
                            onChanged: vm.setTitle,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: 'Book Title *',
                              hintText: 'e.g. The Psychology of Money',
                              errorText: vm.titleError,
                              prefixIcon: const Icon(Icons.menu_book_rounded),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('book_form_author_input'),
                            controller: _authorController,
                            onChanged: vm.setAuthor,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: 'Author Name *',
                              hintText: 'e.g. Morgan Housel',
                              errorText: vm.authorError,
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                              ),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _CategorySelectorRow(
                            categories: vm.categories,
                            selectedCategory: vm.selectedCategory,
                            isLoading: vm.isLoadingCategories,
                            onChanged: (value) {
                              if (value != null) vm.setCategory(value);
                            },
                            onAddCategory: _openQuickAddCategory,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _FormCard(
                        title: 'ISBN & Barcode Identifiers',
                        subtitle: 'Enter or scan ISBN-13 / ISBN-10 (978 barcodes convert automatically)',
                        trailing: FilledButton.tonalIcon(
                          key: const Key('book_form_scan_isbn_button'),
                          onPressed: _scanBarcode,
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 18,
                          ),
                          label: const Text('Scan'),
                        ),
                        children: [
                          TextField(
                            key: const Key('book_form_isbn13_input'),
                            controller: _isbn13Controller,
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              final derived10 = vm.setIsbn13(val);
                              if (derived10 != null &&
                                  _isbn10Controller.text.trim().isEmpty) {
                                _syncController(_isbn10Controller, derived10);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'ISBN-13 (Primary Barcode)',
                              hintText: 'e.g. 9780143461159',
                              errorText: vm.isbn13Error,
                              prefixIcon: const Icon(Icons.qr_code_2_rounded),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('book_form_isbn10_input'),
                            controller: _isbn10Controller,
                            textCapitalization: TextCapitalization.characters,
                            onChanged: (val) {
                              final derived13 = vm.setIsbn10(val);
                              if (derived13 != null &&
                                  _isbn13Controller.text.trim().isEmpty) {
                                _syncController(_isbn13Controller, derived13);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'ISBN-10',
                              hintText: 'e.g. 014346115X',
                              errorText: vm.isbn10Error,
                              prefixIcon: const Icon(Icons.tag_rounded),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _FormCard(
                        title: 'Pricing, Auto Discount & Cost Floor',
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const Key('book_form_mrp_input'),
                                  controller: _mrpController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: vm.setOriginalMrp,
                                  decoration: InputDecoration(
                                    labelText: 'Original MRP (₹)',
                                    hintText: 'e.g. 499',
                                    errorText: vm.mrpError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  key: const Key(
                                    'book_form_discount_price_input',
                                  ),
                                  controller: _discountedPriceController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: vm.setDiscountedPrice,
                                  decoration: InputDecoration(
                                    labelText: 'Discount Price (₹)',
                                    hintText: 'e.g. 399',
                                    errorText: vm.discountedPriceError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            key: const Key('book_form_current_discount_banner'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.accentTeal.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.percent_rounded,
                                  size: 18,
                                  color: AppTheme.accentTeal,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Auto-Calculated Current Discount',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: AppTheme.accentTeal,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        vm.currentDiscountSummary,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: AppTheme.inkPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const Key(
                                    'book_form_buying_price_input',
                                  ),
                                  controller: _buyingPriceController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: vm.setBuyingPrice,
                                  decoration: InputDecoration(
                                    labelText: 'Buying Cost (₹)',
                                    hintText: 'Cost price',
                                    errorText: vm.buyingPriceError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  key: const Key('book_form_min_price_input'),
                                  controller: _minSellingPriceController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: vm.setMinSellingPrice,
                                  decoration: InputDecoration(
                                    labelText: 'Min Floor (₹)',
                                    hintText: 'e.g. 50',
                                    errorText: vm.minFloorError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (vm.buyingPriceText.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ActionChip(
                                key: const Key(
                                  'book_form_match_buying_price_button',
                                ),
                                avatar: const Icon(
                                  Icons.shield_outlined,
                                  size: 16,
                                  color: AppTheme.accentTeal,
                                ),
                                label: Text(
                                  'Set Min Floor = Buying Price (${IndianNumberFormatter.formatCurrency(vm.parsedBuyingPrice ?? 0)})',
                                ),
                                onPressed: () {
                                  final synced = vm.useBuyingPriceAsMinimum();
                                  if (synced != null) {
                                    _syncController(
                                      _minSellingPriceController,
                                      synced,
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                          if (vm.derivedMaxDiscountPercent != null ||
                              vm.marginSummary != null) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (vm.derivedMaxDiscountPercent != null)
                                  _MetricChip(
                                    label:
                                        'Max Safe Discount: ${vm.derivedMaxDiscountPercent!.toStringAsFixed(vm.derivedMaxDiscountPercent == vm.derivedMaxDiscountPercent!.roundToDouble() ? 0 : 1)}%',
                                    color: AppTheme.inkPrimary,
                                  ),
                                if (vm.marginSummary != null)
                                  _MetricChip(
                                    label: vm.marginSummary!,
                                    color: (vm.estimatedUnitMargin ?? 0) < 0
                                        ? AppTheme.dangerRed
                                        : AppTheme.successGreenText,
                                  ),
                              ],
                            ),
                          ],
                          if (vm.isSellingBelowMinimumFloor) ...[
                            const SizedBox(height: 10),
                            _ValidationBanner(
                              key: const Key('book_form_floor_warning'),
                              message: vm.minPriceViolationMessage!,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      _FormCard(
                        title: 'Inventory Quantities',
                        subtitle: 'Remaining Qty updates automatically from Total Qty minus Sold Qty',
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const Key('book_form_total_qty_input'),
                                  controller: _totalQtyController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    final nextRem = vm.updateTotalQty(val);
                                    _syncController(
                                      _remainingQtyController,
                                      nextRem,
                                    );
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Total Qty',
                                    errorText: vm.totalQtyError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  key: const Key('book_form_sold_qty_input'),
                                  controller: _soldQtyController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    final nextRem = vm.updateSoldQty(val);
                                    _syncController(
                                      _remainingQtyController,
                                      nextRem,
                                    );
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Sold Qty',
                                    errorText: vm.soldQtyError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  key: const Key(
                                    'book_form_remaining_qty_input',
                                  ),
                                  controller: _remainingQtyController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    final nextSold = vm.updateRemainingQty(val);
                                    _syncController(
                                      _soldQtyController,
                                      nextSold,
                                    );
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Left Qty',
                                    errorText: vm.remainingQtyError,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        key: const Key('book_form_save_button'),
                        onPressed: vm.isSaving ? null : _handleSave,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.accentTeal,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 54),
                        ),
                        icon: vm.isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline_rounded),
                        label: Text(
                          vm.isEditing ? 'Save Changes' : 'Add Book to Catalog',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategorySelectorRow extends StatelessWidget {
  const _CategorySelectorRow({
    required this.categories,
    required this.selectedCategory,
    required this.isLoading,
    required this.onChanged,
    required this.onAddCategory,
  });

  final List<dynamic> categories;
  final String selectedCategory;
  final bool isLoading;
  final ValueChanged<String?> onChanged;
  final VoidCallback onAddCategory;

  @override
  Widget build(BuildContext context) {
    final names = categories.map((c) => c.name as String).toList();
    if (selectedCategory.isNotEmpty && !names.contains(selectedCategory)) {
      names.add(selectedCategory);
    }

    final activeValue =
        selectedCategory.isNotEmpty && names.contains(selectedCategory)
        ? selectedCategory
        : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: const Key('book_form_category_dropdown'),
            initialValue: activeValue,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Category',
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 15,
              ),
              border: OutlineInputBorder(),
            ),
            hint: Text(isLoading ? 'Loading...' : 'Select category'),
            items: [
              for (final name in names)
                DropdownMenuItem<String>(
                  value: name,
                  child: Text(name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 56,
          child: FilledButton.tonalIcon(
            key: const Key('book_form_add_category_button'),
            onPressed: onAddCategory,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accentTeal.withValues(alpha: 0.12),
              foregroundColor: AppTheme.accentTeal,
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New'),
          ),
        ),
      ],
    );
  }
}

class _QuickBarcodeScanSheet extends StatefulWidget {
  const _QuickBarcodeScanSheet();

  @override
  State<_QuickBarcodeScanSheet> createState() => _QuickBarcodeScanSheetState();
}

class _QuickBarcodeScanSheetState extends State<_QuickBarcodeScanSheet> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 360,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Scan Book ISBN Barcode',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  tooltip: 'Close scanner',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      onDetect: (capture) {
                        if (_handled) return;
                        for (final barcode in capture.barcodes) {
                          final value = barcode.rawValue;
                          if (value != null && value.trim().isNotEmpty) {
                            _handled = true;
                            Navigator.of(context).pop(value.trim());
                            break;
                          }
                        }
                      },
                    ),
                    const ScannerOverlay(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.title,
    this.subtitle,
    this.trailing,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: textTheme.titleMedium?.copyWith(
                            color: AppTheme.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.inkSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ValidationBanner extends StatelessWidget {
  const _ValidationBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.dangerRed.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.dangerRed.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppTheme.dangerRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.dangerRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWarm,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
