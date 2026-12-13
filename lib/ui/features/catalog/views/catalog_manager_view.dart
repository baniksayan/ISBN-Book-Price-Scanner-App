import 'package:flutter/material.dart';

import '../../../../data/repositories/activity_log_repository.dart';
import '../../../../data/repositories/book_repository.dart';
import '../../../../data/repositories/category_repository.dart';
import '../../../../domain/models/book.dart';
import '../../../core/app_theme.dart';
import '../../../core/formatters/indian_number_formatter.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/book_form_view_model.dart';
import '../view_models/catalog_manager_view_model.dart';
import 'book_form_view.dart';
import 'widgets/remove_book_dialog.dart';

/// Full dynamic catalog management screen opened from Hamburger -> Catalog -> Manage Books.
class CatalogManagerView extends StatefulWidget {
  /// Creates a [CatalogManagerView].
  const CatalogManagerView({
    super.key,
    required this.viewModel,
    required this.bookRepository,
    required this.categoryRepository,
    this.activityLogRepository,
    this.onScanBarcode,
  });

  final CatalogManagerViewModel viewModel;
  final BookRepository bookRepository;
  final CategoryRepository categoryRepository;
  final ActivityLogRepository? activityLogRepository;
  final BarcodeScanCallback? onScanBarcode;

  @override
  State<CatalogManagerView> createState() => _CatalogManagerViewState();
}

class _CatalogManagerViewState extends State<CatalogManagerView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.viewModel.searchQuery,
    );
    widget.viewModel.loadCatalog();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm({Book? initialBook}) async {
    final saved = await Navigator.of(context).push<Book>(
      MaterialPageRoute<Book>(
        builder: (_) => BookFormView(
          viewModel: BookFormViewModel(
            bookRepository: widget.bookRepository,
            categoryRepository: widget.categoryRepository,
            activityLogRepository: widget.activityLogRepository,
            initialBook: initialBook,
          ),
          onScanBarcode: widget.onScanBarcode,
        ),
      ),
    );

    if (saved != null && mounted) {
      await widget.viewModel.loadCatalog();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Saved "${saved.title}".')));
    }
  }

  Future<void> _confirmDelete(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RemoveBookDialog(bookTitle: book.title),
    );
    if (confirmed == true) {
      await widget.viewModel.deleteBook(book);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final books = vm.visibleBooks;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Manage Books'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  key: const Key('catalog_manager_add_button'),
                  onPressed: () => _openForm(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentTeal,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Book'),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _CatalogSummaryBanner(viewModel: vm),
                          const SizedBox(height: 10),
                          Material(
                            color: AppTheme.cardWhite,
                            borderRadius: BorderRadius.circular(14),
                            child: TextField(
                              key: const Key('catalog_manager_search_input'),
                              controller: _searchController,
                              onChanged: vm.setSearchQuery,
                              decoration: InputDecoration(
                                hintText:
                                    'Search title, author, ISBN, or category',
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? Semantics(
                                        label: 'Clear search',
                                        button: true,
                                        child: IconButton(
                                          tooltip: 'Clear search',
                                          onPressed: () {
                                            _searchController.clear();
                                            vm.setSearchQuery('');
                                          },
                                          icon: const Icon(Icons.close_rounded),
                                        ),
                                      )
                                    : null,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: Colors.black.withValues(alpha: 0.1),
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          if (vm.categories.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ChoiceChip(
                                    label: const Text('All Categories'),
                                    selected: vm.selectedCategory == null,
                                    onSelected: (_) =>
                                        vm.setCategoryFilter(null),
                                  ),
                                  const SizedBox(width: 8),
                                  for (final cat in vm.categories) ...[
                                    ChoiceChip(
                                      label: Text(cat.name),
                                      selected: vm.selectedCategory == cat.name,
                                      onSelected: (_) =>
                                          vm.setCategoryFilter(cat.name),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      child: vm.isLoading
                          ? const StoreLoadingState(
                              message: 'Updating catalog...',
                              subtitle:
                                  'Loading offline books and pricing tiers',
                            )
                          : books.isEmpty
                          ? _EmptyCatalogView(
                              hasBooks: vm.allBooks.isNotEmpty,
                              onAddBook: () => _openForm(),
                            )
                          : ListView.separated(
                              key: const Key('catalog_manager_list'),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: books.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) => _CatalogBookTile(
                                book: books[index],
                                onEdit: () =>
                                    _openForm(initialBook: books[index]),
                                onDelete: () => _confirmDelete(books[index]),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CatalogSummaryBanner extends StatelessWidget {
  const _CatalogSummaryBanner({required this.viewModel});

  final CatalogManagerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.accentTeal,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatColumn(
              label: 'Titles',
              value: viewModel.formattedTotalTitles,
              textTheme: textTheme,
            ),
          ),
          Expanded(
            child: _StatColumn(
              label: 'Copies Left',
              value: viewModel.formattedRemainingCopies,
              textTheme: textTheme,
            ),
          ),
          Expanded(
            child: _StatColumn(
              label: 'Unsold Cost',
              value: viewModel.formattedUnsoldStockCost,
              textTheme: textTheme,
            ),
          ),
          Expanded(
            child: _StatColumn(
              label: 'Total Invested',
              value: viewModel.formattedTotalInvestment,
              textTheme: textTheme,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.label,
    required this.value,
    required this.textTheme,
  });

  final String label;
  final String value;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _CatalogBookTile extends StatelessWidget {
  const _CatalogBookTile({
    required this.book,
    required this.onEdit,
    required this.onDelete,
  });

  final Book book;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final inStock = book.isInStock;
    final titleColor = inStock ? AppTheme.inkPrimary : AppTheme.dangerRed;

    final mrpText = book.originalMrp != null
        ? IndianNumberFormatter.formatCurrency(
            book.originalMrp!,
            symbol: book.currencySymbol,
          )
        : 'Not verified';
    final sellText = book.discountedPrice != null
        ? IndianNumberFormatter.formatCurrency(
            book.discountedPrice!,
            symbol: book.currencySymbol,
          )
        : null;
    final discountPct = book.appliedDiscountPercent;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    style: textTheme.titleMedium?.copyWith(
                      color: titleColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    book.author,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (book.category.isNotEmpty)
                        _BadgePill(
                          label: book.category,
                          fg: AppTheme.accentTeal,
                          bg: AppTheme.accentTeal.withValues(alpha: 0.1),
                        ),
                      _BadgePill(
                        label: 'MRP $mrpText',
                        fg: AppTheme.inkPrimary,
                        bg: AppTheme.surfaceWarm,
                      ),
                      if (sellText != null)
                        _BadgePill(
                          label: discountPct != null && discountPct > 0
                              ? 'Sell $sellText (${discountPct.toStringAsFixed(0)}% off)'
                              : 'Sell $sellText',
                          fg: AppTheme.successGreenText,
                          bg: AppTheme.successGreen.withValues(alpha: 0.1),
                        ),
                      if (book.buyingPrice != null)
                        _BadgePill(
                          label:
                              'Cost ${IndianNumberFormatter.formatCurrency(book.buyingPrice!, symbol: book.currencySymbol)}',
                          fg: AppTheme.inkSecondary,
                          bg: AppTheme.surfaceWarm,
                        ),
                      if (book.minSellingPrice != null)
                        _BadgePill(
                          label:
                              'Min ${IndianNumberFormatter.formatCurrency(book.minSellingPrice!, symbol: book.currencySymbol)}',
                          fg: book.isBlockedBelowMinPrice
                              ? AppTheme.dangerRed
                              : AppTheme.inkPrimary,
                          bg: book.isBlockedBelowMinPrice
                              ? AppTheme.dangerRed.withValues(alpha: 0.1)
                              : AppTheme.surfaceWarm,
                        ),
                      _BadgePill(
                        label:
                            'Rem ${IndianNumberFormatter.formatInt(book.availableQuantity)} / Tot ${IndianNumberFormatter.formatInt(book.initialQuantity)} (Sold ${IndianNumberFormatter.formatInt(book.soldQuantity)})',
                        fg: inStock ? AppTheme.accentTeal : AppTheme.dangerRed,
                        bg: (inStock ? AppTheme.accentTeal : AppTheme.dangerRed)
                            .withValues(alpha: 0.09),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  key: Key('edit_book_${book.catalogKey}'),
                  tooltip: 'Edit ${book.title}',
                  onPressed: onEdit,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppTheme.accentTeal,
                  ),
                ),
                IconButton(
                  key: Key('delete_book_${book.catalogKey}'),
                  tooltip: 'Delete ${book.title}',
                  onPressed: onDelete,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.dangerRed,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.fg, required this.bg});

  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _EmptyCatalogView extends StatelessWidget {
  const _EmptyCatalogView({required this.hasBooks, required this.onAddBook});

  final bool hasBooks;
  final VoidCallback onAddBook;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.library_books_outlined,
              size: 46,
              color: AppTheme.inkSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              hasBooks
                  ? 'No books match your filters'
                  : 'No books in dynamic catalog yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasBooks ? 'Try clearing your search or category filter.' : 'Add books dynamically with ISBNs, cost floors, auto-discounts, and investment categories.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppTheme.inkSecondary),
            ),
            if (!hasBooks) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAddBook,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add First Book'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
