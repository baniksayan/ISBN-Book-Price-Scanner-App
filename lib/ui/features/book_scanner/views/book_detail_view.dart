import 'package:flutter/material.dart';

import '../../../../domain/models/book.dart';
import '../../../core/app_theme.dart';
import '../view_models/book_detail_view_model.dart';

/// Full book details screen opened when tapping a book card.
class BookDetailView extends StatefulWidget {
  /// Creates a [BookDetailView] bound to [viewModel].
  const BookDetailView({
    super.key,
    required this.viewModel,
    this.onMarkOneSold,
  });

  final BookDetailViewModel viewModel;
  final Future<Book?> Function(Book book)? onMarkOneSold;

  @override
  State<BookDetailView> createState() => _BookDetailViewState();
}

class _BookDetailViewState extends State<BookDetailView> {
  bool _isSelling = false;

  Future<void> _handleMarkSold() async {
    final callback = widget.onMarkOneSold;
    if (callback == null || _isSelling || !widget.viewModel.canQuickSell) {
      return;
    }
    setState(() => _isSelling = true);
    try {
      final updated = await callback(widget.viewModel.book);
      if (!mounted) return;
      if (updated != null) {
        widget.viewModel.updateBook(updated);
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Marked 1 copy of "${updated.title}" sold (${updated.availableQuantity} left).',
              ),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _isSelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final viewModel = widget.viewModel;
        final textTheme = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(title: const Text('Book Details')),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeaderCard(viewModel: viewModel),
                      if (widget.onMarkOneSold != null) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('book_detail_mark_sold_button'),
                          onPressed: viewModel.canQuickSell && !_isSelling
                              ? _handleMarkSold
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.accentTeal,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.shade300,
                            disabledForegroundColor: Colors.grey.shade700,
                            minimumSize: const Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _isSelling
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.point_of_sale_rounded,
                                  size: 20,
                                ),
                          label: Text(
                            viewModel.canQuickSell
                                ? 'Mark 1 Sold (${viewModel.quickSellPriceLabel})'
                                : !viewModel.isInStock
                                ? 'Out of Stock — Cannot Sell'
                                : 'Blocked Below Min Floor',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _SectionCard(
                        title: 'Pricing & Discounts',
                        children: [
                          _DetailRow(
                            label: 'Original MRP',
                            value: viewModel.originalMrpLabel,
                            valueStyle: textTheme.titleMedium?.copyWith(
                              color: AppTheme.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          _DetailRow(
                            label: 'Discounted Price',
                            value: viewModel.discountedPriceLabel,
                            valueStyle: textTheme.titleMedium?.copyWith(
                              color: viewModel.hasDiscountedPrice
                                  ? AppTheme.successGreenText
                                  : AppTheme.inkSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          _DetailRow(
                            label: 'Current Discount',
                            value: viewModel.appliedDiscountLabel,
                          ),
                          _DetailRow(
                            label: 'Maximum Discount',
                            value: viewModel.maxDiscountLabel,
                          ),
                          _DetailRow(
                            label: 'Our Buying Price',
                            value: viewModel.buyingPriceLabel,
                          ),
                          _DetailRow(
                            label: 'Minimum Selling Price',
                            value: viewModel.minSellingPriceLabel,
                            valueStyle: textTheme.titleMedium?.copyWith(
                              color: viewModel.isBlockedBelowMinPrice
                                  ? AppTheme.dangerRed
                                  : AppTheme.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            isLast: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _SectionCard(
                        title: 'Inventory',
                        trailing: _StockBadge(
                          label: viewModel.stockStatusLabel,
                          inStock: viewModel.isInStock,
                        ),
                        children: [
                          _DetailRow(
                            label: 'Total Initial Quantity',
                            value: viewModel.initialQuantityLabel,
                          ),
                          _DetailRow(
                            label: 'Remaining Available Quantity',
                            value: viewModel.availableQuantityLabel,
                            valueStyle: textTheme.titleMedium?.copyWith(
                              color: viewModel.isInStock
                                  ? AppTheme.accentTeal
                                  : AppTheme.dangerRed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          _DetailRow(
                            label: 'Sold / Dispatched',
                            value: viewModel.soldQuantityLabel,
                            isLast: true,
                          ),
                        ],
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

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.viewModel});

  final BookDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final titleColor = viewModel.isInStock
        ? AppTheme.inkPrimary
        : AppTheme.dangerRed;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                viewModel.title,
                style: textTheme.headlineSmall?.copyWith(
                  color: titleColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'by ${viewModel.author}',
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.inkSecondary,
              ),
            ),
            if (!viewModel.isInStock) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.dangerRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.dangerRed.withValues(alpha: 0.3),
                  ),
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
                        viewModel.unavailabilityNotice,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (viewModel.isBlockedBelowMinPrice) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.dangerRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.dangerRed.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.gpp_maybe_outlined,
                      size: 18,
                      color: AppTheme.dangerRed,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        viewModel.minPriceBlockedNotice,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (viewModel.categoryLabel.isNotEmpty ||
                viewModel.isbn.isNotEmpty ||
                (viewModel.isbn10 != null && viewModel.isbn10!.isNotEmpty)) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (viewModel.categoryLabel.isNotEmpty)
                    _InfoChip(label: viewModel.categoryLabel),
                  if (viewModel.isbn.isNotEmpty)
                    _InfoChip(label: 'ISBN-13 ${viewModel.isbn}'),
                  if (viewModel.isbn10 != null && viewModel.isbn10!.isNotEmpty)
                    _InfoChip(label: 'ISBN-10 ${viewModel.isbn10}'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWarm,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: AppTheme.inkSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (trailing != null) const SizedBox(width: 8),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueStyle,
    this.isLast = false,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 22;

    final resolvedValueStyle =
        valueStyle ??
        textTheme.bodyLarge?.copyWith(
          color: AppTheme.inkPrimary,
          fontWeight: FontWeight.w600,
        );

    return MergeSemantics(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: isLargeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppTheme.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(value, style: resolvedValueStyle),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppTheme.inkSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Flexible(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: resolvedValueStyle,
                        ),
                      ),
                    ],
                  ),
          ),
          if (!isLast)
            Divider(height: 1, color: Colors.black.withValues(alpha: 0.06)),
        ],
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.label, required this.inStock});

  final String label;
  final bool inStock;

  @override
  Widget build(BuildContext context) {
    final bgBase = inStock ? AppTheme.successGreen : AppTheme.dangerRed;
    final fgColor = inStock ? AppTheme.successGreenText : AppTheme.dangerRed;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgBase.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: fgColor, fontWeight: FontWeight.w700),
      ),
    );
  }
}
