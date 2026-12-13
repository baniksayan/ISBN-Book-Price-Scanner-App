import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/app_theme.dart';

/// Confirmation modal displayed before reverting a recorded book sale.
class RevertSaleDialog extends StatelessWidget {
  /// Creates a [RevertSaleDialog].
  const RevertSaleDialog({
    super.key,
    required this.bookTitle,
    required this.quantityLabel,
  });

  static const String _illustrationAsset =
      'assets/revert_sale_illustration.svg';
  static const Color _cancelSurface = Color(0xFFEAEFF4);
  static const Color _summaryTint = Color(0xFFFEF2F2);
  static const Color _summaryIconSurface = Color(0xFFFDE2E4);
  static const Color _qtyBadgeSurface = Color(0xFFF7DADC);
  static const Color _revertActionRed = Color(0xFFC81E1E);

  final String bookTitle;
  final String quantityLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Material(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          elevation: 14,
          shadowColor: Colors.black.withValues(alpha: 0.22),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                left: -40,
                child: IgnorePointer(
                  child: Container(
                    width: 240,
                    height: 190,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        bottomRight: Radius.circular(180),
                      ),
                      gradient: RadialGradient(
                        center: Alignment.topLeft,
                        radius: 1.0,
                        colors: [
                          const Color(0xFFFDE4E6).withValues(alpha: 0.9),
                          const Color(0xFFFEF1F2).withValues(alpha: 0.45),
                          const Color(0x00FFFFFF),
                        ],
                        stops: const [0.0, 0.58, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Center(
                        child: SvgPicture.asset(
                          _illustrationAsset,
                          height: 144,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      header: true,
                      child: Text(
                        'Revert Sale?',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          color: AppTheme.inkPrimary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Are you sure you want to revert this sale?',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.inkSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _summaryTint,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _revertActionRed.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _summaryIconSurface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.menu_book_rounded,
                              color: _revertActionRed,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  bookTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleSmall?.copyWith(
                                    color: AppTheme.inkPrimary,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _qtyBadgeSurface,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Qty: $quantityLabel',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: AppTheme.inkPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'will be restored to stock.',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppTheme.inkSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (isLargeText) ...[
                      _buildConfirmButton(context),
                      const SizedBox(height: 10),
                      _buildCancelButton(context),
                    ] else
                      Row(
                        children: [
                          Expanded(flex: 4, child: _buildCancelButton(context)),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 6,
                            child: _buildConfirmButton(context),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IconButton(
                  key: const Key('revert_sale_close_button'),
                  tooltip: 'Close dialog',
                  onPressed: () => Navigator.of(context).pop(false),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: _cancelSurface,
                    foregroundColor: AppTheme.inkPrimary,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCancelButton(BuildContext context) {
    return FilledButton(
      key: const Key('cancel_revert_button'),
      onPressed: () => Navigator.of(context).pop(false),
      style: FilledButton.styleFrom(
        backgroundColor: _cancelSurface,
        foregroundColor: AppTheme.inkPrimary,
        elevation: 0,
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: const Text(
        'Cancel',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildConfirmButton(BuildContext context) {
    return FilledButton.icon(
      key: const Key('confirm_revert_button'),
      onPressed: () => Navigator.of(context).pop(true),
      style: FilledButton.styleFrom(
        backgroundColor: _revertActionRed,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: const Icon(Icons.replay_rounded, size: 19),
      label: const Text(
        'Confirm Revert',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}
