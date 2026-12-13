import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/app_theme.dart';

/// Confirmation modal for removing a book entry from the dynamic catalog.
class RemoveBookDialog extends StatelessWidget {
  /// Creates a [RemoveBookDialog].
  const RemoveBookDialog({super.key, required this.bookTitle});

  final String bookTitle;

  static const Color _deleteRed = Color(0xFFC81E1E);
  static const Color _cancelFill = Color(0xFFEAEFF4);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stackActions = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final cancelButton = FilledButton(
      key: const Key('cancel_delete_book_button'),
      onPressed: () => Navigator.of(context).pop(false),
      style: FilledButton.styleFrom(
        backgroundColor: _cancelFill,
        foregroundColor: AppTheme.inkPrimary,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: const Text(
        'Cancel',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );

    final deleteButton = FilledButton.icon(
      key: const Key('confirm_delete_book_button'),
      onPressed: () => Navigator.of(context).pop(true),
      icon: const Icon(Icons.delete_outline_rounded, size: 18),
      label: const Text(
        'Delete',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: _deleteRed,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Material(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          elevation: 12,
          child: Stack(
            children: [
              Positioned(
                top: -48,
                left: -48,
                child: IgnorePointer(
                  child: Container(
                    width: 220,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFFEE2E2).withValues(alpha: 0.72),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/remove_book_illustration.svg',
                      height: 148,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text.rich(
                        TextSpan(
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.inkPrimary,
                            letterSpacing: -0.4,
                          ),
                          children: const [
                            TextSpan(text: 'Remove '),
                            TextSpan(
                              text: 'Book?',
                              style: TextStyle(color: _deleteRed),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Delete "$bookTitle" from your dynamic catalog?',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (stackActions) ...[
                      SizedBox(width: double.infinity, child: deleteButton),
                      const SizedBox(height: 10),
                      SizedBox(width: double.infinity, child: cancelButton),
                    ] else
                      Row(
                        children: [
                          Expanded(child: cancelButton),
                          const SizedBox(width: 12),
                          Expanded(child: deleteButton),
                        ],
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: IconButton(
                  key: const Key('remove_book_close_button'),
                  onPressed: () => Navigator.of(context).pop(false),
                  tooltip: 'Close dialog',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: AppTheme.inkPrimary,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFEFF3F6),
                    minimumSize: const Size(48, 48),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
