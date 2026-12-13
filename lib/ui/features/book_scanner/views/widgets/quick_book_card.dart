import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';

/// Clean, modern result card displaying book title, author, Original MRP,
/// current discount percentage, discounted price, selection checkbox, and
/// clear red highlighting when the book is out of stock.
class QuickBookCard extends StatelessWidget {
  /// Creates a [QuickBookCard].
  const QuickBookCard({
    super.key,
    required this.title,
    required this.author,
    required this.originalMrp,
    required this.onTap,
    this.discountPercent = '0%',
    this.discountedPrice = 'Not set',
    this.hasDiscount = false,
    this.isInStock = true,
    this.isSelected = false,
    this.onSelectionChanged,
    this.onDismiss,
    this.cardKey,
    this.checkboxKey,
  });

  final String title;
  final String author;
  final String originalMrp;
  final String discountPercent;
  final String discountedPrice;
  final bool hasDiscount;
  final VoidCallback onTap;
  final bool isInStock;
  final bool isSelected;
  final ValueChanged<bool>? onSelectionChanged;
  final VoidCallback? onDismiss;
  final Key? cardKey;
  final Key? checkboxKey;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final titleColor = isInStock ? AppTheme.inkPrimary : AppTheme.dangerRed;

    return Material(
      color: isSelected
          ? AppTheme.accentTeal.withValues(alpha: 0.05)
          : AppTheme.cardWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected
              ? AppTheme.accentTeal
              : !isInStock
              ? AppTheme.dangerRed.withValues(alpha: 0.35)
              : Colors.black.withValues(alpha: 0.08),
          width: isSelected ? 1.6 : 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onSelectionChanged != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Checkbox(
                key: checkboxKey,
                value: isSelected,
                semanticLabel: isInStock
                    ? 'Select $title by $author'
                    : 'Select $title by $author (Out of stock)',
                materialTapTargetSize: MaterialTapTargetSize.padded,
                activeColor: AppTheme.accentTeal,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                onChanged: (value) => onSelectionChanged!(value ?? false),
              ),
            ),
          Expanded(
            child: Semantics(
              button: true,
              onTapHint: 'Open book details',
              child: InkWell(
                key: cardKey ?? const Key('quick_book_card'),
                onTap: onTap,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    onSelectionChanged != null ? 4 : 18,
                    14,
                    onDismiss != null ? 4 : 16,
                    14,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: isLargeText ? 3 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: titleColor,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  author,
                                  maxLines: isLargeText ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: AppTheme.inkSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (onDismiss != null)
                            IconButton(
                              key: const Key('dismiss_quick_card_button'),
                              onPressed: onDismiss,
                              tooltip: 'Clear scanned book',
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
                        ],
                      ),
                      if (!isInStock) ...[
                        const SizedBox(height: 8),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: _OutOfStockLabel(),
                        ),
                      ],
                      const SizedBox(height: 10),
                      _PricingStrip(
                        originalMrp: originalMrp,
                        discountPercent: discountPercent,
                        discountedPrice: discountedPrice,
                        hasDiscount: hasDiscount,
                        isInStock: isInStock,
                        isLargeText: isLargeText,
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

class _PricingStrip extends StatelessWidget {
  const _PricingStrip({
    required this.originalMrp,
    required this.discountPercent,
    required this.discountedPrice,
    required this.hasDiscount,
    required this.isInStock,
    required this.isLargeText,
  });

  final String originalMrp;
  final String discountPercent;
  final String discountedPrice;
  final bool hasDiscount;
  final bool isInStock;
  final bool isLargeText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasSetDiscountPrice = discountedPrice != 'Not set';
    final effectiveAccent = isInStock
        ? AppTheme.accentTeal
        : AppTheme.dangerRed;

    final mrpColumn = _PriceMetric(
      label: 'Original MRP',
      child: Text(
        originalMrp,
        style: textTheme.titleSmall?.copyWith(
          color: hasDiscount
              ? AppTheme.inkSecondary
              : (isInStock ? AppTheme.inkPrimary : AppTheme.dangerRed),
          fontWeight: FontWeight.w700,
          decoration: hasDiscount && originalMrp != 'Not verified'
              ? TextDecoration.lineThrough
              : null,
        ),
      ),
    );

    final discountColumn = _PriceMetric(
      label: 'Current Discount',
      crossAxisAlignment: isLargeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: hasDiscount
              ? AppTheme.successGreen.withValues(alpha: 0.12)
              : AppTheme.inkSecondary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          discountPercent,
          style: textTheme.labelSmall?.copyWith(
            color: hasDiscount
                ? AppTheme.successGreenText
                : AppTheme.inkSecondary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );

    final discountedColumn = _PriceMetric(
      label: 'Discounted Price',
      crossAxisAlignment: isLargeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      child: Text(
        discountedPrice,
        style: textTheme.titleMedium?.copyWith(
          color: hasSetDiscountPrice ? effectiveAccent : AppTheme.inkSecondary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWarm,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: isLargeText
          ? Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [mrpColumn, discountColumn, discountedColumn],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: mrpColumn),
                const SizedBox(width: 6),
                Expanded(child: discountColumn),
                const SizedBox(width: 6),
                Expanded(child: discountedColumn),
              ],
            ),
    );
  }
}

class _PriceMetric extends StatelessWidget {
  const _PriceMetric({
    required this.label,
    required this.child,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String label;
  final Widget child;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Text(
          label,
          maxLines: 2,
          textAlign: crossAxisAlignment == CrossAxisAlignment.center
              ? TextAlign.center
              : (crossAxisAlignment == CrossAxisAlignment.end
                    ? TextAlign.end
                    : TextAlign.start),
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppTheme.inkSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        child,
      ],
    );
  }
}

class _OutOfStockLabel extends StatelessWidget {
  const _OutOfStockLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.dangerRed.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Unavailable • Out of stock',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppTheme.dangerRed, fontWeight: FontWeight.w700),
      ),
    );
  }
}
