import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';

/// Minimalist result card displaying ONLY the book name, author, and original MRP,
/// with an optional selection checkbox beside the book.
class QuickBookCard extends StatelessWidget {
  /// Creates a [QuickBookCard].
  const QuickBookCard({
    super.key,
    required this.title,
    required this.author,
    required this.originalMrp,
    required this.onTap,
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
  final bool isSelected;
  final ValueChanged<bool>? onSelectionChanged;
  final VoidCallback? onDismiss;
  final Key? cardKey;
  final Key? checkboxKey;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    return Material(
      color: isSelected
          ? AppTheme.accentTeal.withValues(alpha: 0.05)
          : AppTheme.cardWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected
              ? AppTheme.accentTeal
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
                semanticLabel: 'Select $title by $author',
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
                      ? _buildStackedContent(textTheme)
                      : _buildRowContent(textTheme),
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

  Widget _buildRowContent(TextTheme textTheme) {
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
                  color: AppTheme.inkPrimary,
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
                  color: AppTheme.accentTeal,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStackedContent(TextTheme textTheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleMedium?.copyWith(
            color: AppTheme.inkPrimary,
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
                color: AppTheme.accentTeal,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
