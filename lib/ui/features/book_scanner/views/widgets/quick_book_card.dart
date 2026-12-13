import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';

/// Minimalist result card displaying the book name, author, and original MRP,
/// with clear red highlighting when the book is out of stock.
class QuickBookCard extends StatelessWidget {
  /// Creates a [QuickBookCard].
  const QuickBookCard({
    super.key,
    required this.title,
    required this.author,
    required this.originalMrp,
    required this.onTap,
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
                    onSelectionChanged != null ? 4 : 20,
                    16,
                    onDismiss != null ? 4 : 16,
                    16,
                  ),
                  child: isLargeText
                      ? _buildStackedContent(textTheme, titleColor)
                      : _buildRowContent(textTheme, titleColor),
                ),
              ),
            ),
          ),
          if (onDismiss != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                key: const Key('dismiss_quick_card_button'),
                onPressed: onDismiss,
                tooltip: 'Clear scanned book',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppTheme.inkSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRowContent(TextTheme textTheme, Color titleColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  color: titleColor,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.inkSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (!isInStock) ...[
                const SizedBox(height: 6),
                const _OutOfStockLabel(),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          flex: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Original MRP',
                style: textTheme.labelSmall?.copyWith(
                  color: AppTheme.inkSecondary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                originalMrp,
                style: textTheme.titleLarge?.copyWith(
                  color: isInStock ? AppTheme.accentTeal : AppTheme.dangerRed,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStackedContent(TextTheme textTheme, Color titleColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleMedium?.copyWith(
            color: titleColor,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          author,
          style: textTheme.bodyMedium?.copyWith(
            color: AppTheme.inkSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (!isInStock) ...[
          const SizedBox(height: 6),
          const _OutOfStockLabel(),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Original MRP',
              style: textTheme.labelSmall?.copyWith(
                color: AppTheme.inkSecondary,
              ),
            ),
            Text(
              originalMrp,
              style: textTheme.titleLarge?.copyWith(
                color: isInStock ? AppTheme.accentTeal : AppTheme.dangerRed,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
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
