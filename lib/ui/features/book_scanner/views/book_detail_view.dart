import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../view_models/book_detail_view_model.dart';

/// Full book details screen opened when tapping a scanned book card.
class BookDetailView extends StatelessWidget {
  /// Creates a [BookDetailView] bound to [viewModel].
  const BookDetailView({super.key, required this.viewModel});

  final BookDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final textTheme = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(title: const Text('Book Details')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HeaderCard(viewModel: viewModel),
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
                          color: AppTheme.successGreen,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      _DetailRow(
                        label: 'Current Discount',
                        value:
                            '${viewModel.appliedDiscountLabel} (Save ${viewModel.savingsLabel})',
                      ),
                      _DetailRow(
                        label: 'Maximum Discount',
                        value: viewModel.maxDiscountLabel,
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
                  if (viewModel.publisher.isNotEmpty ||
                      viewModel.category.isNotEmpty ||
                      viewModel.shelfLocation.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Catalog Info',
                      children: [
                        if (viewModel.publisher.isNotEmpty)
                          _DetailRow(
                            label: 'Publisher',
                            value: viewModel.publisher,
                            isLast:
                                viewModel.category.isEmpty &&
                                viewModel.shelfLocation.isEmpty,
                          ),
                        if (viewModel.category.isNotEmpty)
                          _DetailRow(
                            label: 'Category',
                            value: viewModel.category,
                            isLast: viewModel.shelfLocation.isEmpty,
                          ),
                        if (viewModel.shelfLocation.isNotEmpty)
                          _DetailRow(
                            label: 'Shelf Location',
                            value: viewModel.shelfLocation,
                            isLast: true,
                          ),
                      ],
                    ),
                  ],
                ],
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              viewModel.title,
              style: textTheme.headlineSmall?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'by ${viewModel.author}',
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.inkSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.surfaceWarm,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'ISBN ${viewModel.isbn}',
                style: textTheme.labelMedium?.copyWith(
                  color: AppTheme.inkSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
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
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppTheme.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppTheme.inkSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                value,
                style:
                    valueStyle ??
                    textTheme.bodyLarge?.copyWith(
                      color: AppTheme.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(height: 1, color: Colors.black.withValues(alpha: 0.06)),
      ],
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.label, required this.inStock});

  final String label;
  final bool inStock;

  @override
  Widget build(BuildContext context) {
    final color = inStock ? AppTheme.successGreen : AppTheme.dangerRed;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
