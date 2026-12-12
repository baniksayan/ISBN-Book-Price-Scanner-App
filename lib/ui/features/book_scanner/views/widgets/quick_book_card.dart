import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';

/// Minimalist result card displaying ONLY the book name, author, and original MRP.
class QuickBookCard extends StatelessWidget {
  /// Creates a [QuickBookCard].
  const QuickBookCard({
    super.key,
    required this.title,
    required this.author,
    required this.originalMrp,
    required this.onTap,
    this.onDismiss,
  });

  final String title;
  final String author;
  final String originalMrp;
  final VoidCallback onTap;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: AppTheme.cardWhite,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: const Key('quick_book_card'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
          child: Row(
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
                      style: textTheme.titleLarge?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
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
              const SizedBox(width: 16),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Original MRP',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppTheme.inkSecondary,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    originalMrp,
                    style: textTheme.headlineSmall?.copyWith(
                      color: AppTheme.accentTeal,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (onDismiss != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: const Key('dismiss_quick_card_button'),
                  onPressed: onDismiss,
                  tooltip: 'Clear scan',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppTheme.inkSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
