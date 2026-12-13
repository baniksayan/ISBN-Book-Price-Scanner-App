import 'package:flutter/material.dart';

import '../../../../domain/models/book.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/stock_inventory_view_model.dart';

/// Dedicated Stock Management tab displaying complete book inventory,
/// search, availability filters, out-of-stock red indicators, and multi-select.
class StockInventoryView extends StatefulWidget {
  /// Creates a [StockInventoryView].
  const StockInventoryView({
    super.key,
    required this.viewModel,
    required this.onOpenBookDetails,
    this.onToggleSelection,
    this.onAddBook,
    this.onEditBook,
  });

  final StockInventoryViewModel viewModel;
  final ValueChanged<Book> onOpenBookDetails;
  final ValueChanged<Book>? onToggleSelection;
  final VoidCallback? onAddBook;
  final ValueChanged<Book>? onEditBook;

  @override
  State<StockInventoryView> createState() => _StockInventoryViewState();
}

class _StockInventoryViewState extends State<StockInventoryView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.viewModel.searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    widget.viewModel.setSearchQuery('');
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final books = vm.visibleBooks;

        return SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StockSearchBar(
                          controller: _searchController,
                          onChanged: vm.setSearchQuery,
                          onClear: _clearSearch,
                        ),
                        const SizedBox(height: 10),
                        _StockSummaryAndFilters(viewModel: vm),
                      ],
                    ),
                  ),
                  Expanded(
                    child: vm.isLoading
                        ? const StoreLoadingState(
                            message: 'Loading stock inventory...',
                            subtitle:
                                'Syncing offline book quantities and prices',
                            semanticsLabel: 'Loading stock inventory',
                          )
                        : books.isEmpty
                        ? _EmptyStockState(
                            hasBooks: vm.allBooks.isNotEmpty,
                            hasQuery:
                                vm.searchQuery.trim().isNotEmpty ||
                                vm.filter != StockFilter.all ||
                                vm.selectedCategory != null,
                            onReset: () {
                              _searchController.clear();
                              vm.setSearchQuery('');
                              vm.setFilter(StockFilter.all);
                              vm.setCategoryFilter(null);
                            },
                            onAddBook: widget.onAddBook,
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final isLargeText =
                                  MediaQuery.textScalerOf(context).scale(16) >=
                                  22;
                              final isWide = constraints.maxWidth >= 620;
                              if (!isWide || isLargeText) {
                                return ListView.separated(
                                  key: const Key('stock_inventory_list'),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    24,
                                  ),
                                  itemCount: books.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) =>
                                      _buildBookTile(books[index], vm),
                                );
                              }

                              return GridView.builder(
                                key: const Key('stock_inventory_list'),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  24,
                                ),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 10,
                                      crossAxisSpacing: 10,
                                      mainAxisExtent: 196,
                                    ),
                                itemCount: books.length,
                                itemBuilder: (context, index) =>
                                    _buildBookTile(books[index], vm),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBookTile(Book book, StockInventoryViewModel vm) {
    return _StockBookCard(
      book: book,
      mrpLabel: vm.formatOriginalMrpFor(book),
      discountedPriceLabel: vm.formatDiscountedPriceFor(book),
      stockLabel: vm.formatStockLabel(book),
      isSelected: vm.isBookSelected(book),
      onSelectionChanged: (_) {
        if (widget.onToggleSelection != null) {
          widget.onToggleSelection!(book);
        } else {
          vm.toggleBookSelection(book);
        }
      },
      onTap: () => widget.onOpenBookDetails(book),
      onEdit: widget.onEditBook != null ? () => widget.onEditBook!(book) : null,
    );
  }
}

class _StockSearchBar extends StatelessWidget {
  const _StockSearchBar({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardWhite,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black.withValues(alpha: 0.1)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: AppTheme.inkSecondary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('stock_search_input'),
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search stock by ISBN, title, or author',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              Semantics(
                label: 'Clear stock search',
                button: true,
                child: IconButton(
                  key: const Key('stock_clear_search_button'),
                  onPressed: onClear,
                  tooltip: 'Clear stock search',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppTheme.inkSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StockSummaryAndFilters extends StatelessWidget {
  const _StockSummaryAndFilters({required this.viewModel});

  final StockInventoryViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('stock_filter_all'),
                  label: Text('All (${viewModel.formattedTotalTitles})'),
                  selected: viewModel.filter == StockFilter.all,
                  onSelected: (_) => viewModel.setFilter(StockFilter.all),
                ),
                ChoiceChip(
                  key: const Key('stock_filter_in_stock'),
                  label: Text(
                    'In Stock (${viewModel.formattedTotalCopies} ${viewModel.totalAvailableCopies == 1 ? 'copy' : 'copies'})',
                  ),
                  selected: viewModel.filter == StockFilter.inStock,
                  onSelected: (_) => viewModel.setFilter(StockFilter.inStock),
                ),
                ChoiceChip(
                  key: const Key('stock_filter_out_of_stock'),
                  label: Text(
                    'Out of Stock (${viewModel.formattedOutOfStockCount})',
                  ),
                  selected: viewModel.filter == StockFilter.outOfStock,
                  onSelected: (_) =>
                      viewModel.setFilter(StockFilter.outOfStock),
                ),
              ],
            ),
          ],
        ),
        if (viewModel.categories.isNotEmpty) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  key: const Key('stock_category_all'),
                  label: const Text('All Categories'),
                  selected: viewModel.selectedCategory == null,
                  onSelected: (_) => viewModel.setCategoryFilter(null),
                ),
                const SizedBox(width: 8),
                for (final category in viewModel.categories) ...[
                  ChoiceChip(
                    key: Key('stock_category_${category.id}'),
                    label: Text(category.name),
                    selected: viewModel.selectedCategory == category.name,
                    onSelected: (_) =>
                        viewModel.setCategoryFilter(category.name),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StockBookCard extends StatelessWidget {
  const _StockBookCard({
    required this.book,
    required this.mrpLabel,
    this.discountedPriceLabel,
    required this.stockLabel,
    required this.isSelected,
    required this.onSelectionChanged,
    required this.onTap,
    this.onEdit,
  });

  final Book book;
  final String mrpLabel;
  final String? discountedPriceLabel;
  final String stockLabel;
  final bool isSelected;
  final ValueChanged<bool> onSelectionChanged;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final inStock = book.isInStock;
    final titleColor = inStock ? AppTheme.inkPrimary : AppTheme.dangerRed;

    return Material(
      color: isSelected
          ? AppTheme.accentTeal.withValues(alpha: 0.05)
          : AppTheme.cardWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isSelected
              ? AppTheme.accentTeal
              : !inStock
              ? AppTheme.dangerRed.withValues(alpha: 0.35)
              : Colors.black.withValues(alpha: 0.08),
          width: isSelected ? 1.6 : 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Checkbox(
              key: Key('stock_checkbox_${book.catalogKey}'),
              value: isSelected,
              semanticLabel: inStock
                  ? 'Select ${book.title} by ${book.author}'
                  : 'Select ${book.title} by ${book.author} (Out of stock)',
              materialTapTargetSize: MaterialTapTargetSize.padded,
              activeColor: AppTheme.accentTeal,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
              onChanged: (value) => onSelectionChanged(value ?? false),
            ),
          ),
          Expanded(
            child: Semantics(
              button: true,
              onTapHint: 'Open book details',
              child: InkWell(
                key: Key('stock_card_${book.catalogKey}'),
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 16, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                color: titleColor,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              book.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppTheme.inkSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (inStock
                                                ? AppTheme.successGreen
                                                : AppTheme.dangerRed)
                                            .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    inStock
                                        ? stockLabel
                                        : 'Unavailable • Out of stock',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: inStock
                                          ? AppTheme.successGreenText
                                          : AppTheme.dangerRed,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (book.category.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceWarm,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      book.category,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppTheme.inkSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            discountedPriceLabel != null
                                ? 'Sell Price'
                                : 'Original MRP',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            discountedPriceLabel ?? mrpLabel,
                            style: textTheme.titleMedium?.copyWith(
                              color: inStock
                                  ? AppTheme.accentTeal
                                  : AppTheme.dangerRed,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (discountedPriceLabel != null)
                            Text(
                              'MRP $mrpLabel',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppTheme.inkSecondary,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          if (onEdit != null) ...[
                            const SizedBox(height: 4),
                            IconButton(
                              key: Key('stock_edit_${book.catalogKey}'),
                              onPressed: onEdit,
                              tooltip: 'Edit ${book.title}',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: AppTheme.inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStockState extends StatelessWidget {
  const _EmptyStockState({
    required this.hasBooks,
    required this.hasQuery,
    required this.onReset,
    this.onAddBook,
  });

  final bool hasBooks;
  final bool hasQuery;
  final VoidCallback onReset;
  final VoidCallback? onAddBook;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 44,
              color: AppTheme.inkSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              !hasBooks
                  ? 'Your dynamic catalog is empty'
                  : hasQuery
                  ? 'No matching books in stock'
                  : 'No books available in stock',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!hasBooks && onAddBook != null) ...[
              const SizedBox(height: 8),
              Text(
                'Add books and investment categories using the button below or the Hamburger menu.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppTheme.inkSecondary),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('empty_stock_add_book_button'),
                onPressed: onAddBook,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Book'),
              ),
            ] else if (hasQuery) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onReset,
                child: const Text('Reset Filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
