import 'package:flutter/material.dart';

import '../../../../../domain/models/sale_record.dart';
import '../../../../../domain/models/sales_analytics.dart';
import '../../../../core/app_theme.dart';

/// Viewing mode inside the unified Sales Breakdown section to avoid duplicate lists.
enum SalesBreakdownMode { bills, byBook }

/// Card displaying an individual bill / sale transaction with Bill Pad preview,
/// manual selling price editing, and sale reversal actions.
class SaleBillCard extends StatelessWidget {
  /// Creates a [SaleBillCard].
  const SaleBillCard({
    super.key,
    required this.record,
    required this.qtyLabel,
    required this.priceLabel,
    this.baselinePriceLabel,
    required this.dateLabel,
    required this.timeLabel,
    this.onViewBillPad,
    this.onEditPrice,
    this.onUndo,
  });

  final SaleRecord record;
  final String qtyLabel;
  final String priceLabel;
  final String? baselinePriceLabel;
  final String dateLabel;
  final String timeLabel;
  final VoidCallback? onViewBillPad;
  final VoidCallback? onEditPrice;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasVerifiedPrice = record.effectiveUnitPrice != null;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          record.title,
          maxLines: isLargeText ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(
            color: AppTheme.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          record.author,
          maxLines: isLargeText ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: AppTheme.inkSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _MetaBadge(label: 'Qty $qtyLabel'),
            if (record.hasManualPriceAdjustment)
              const _MetaBadge(
                label: 'Edited Price',
                accentColor: AppTheme.accentTeal,
              ),
            Text(
              '$dateLabel • $timeLabel',
              style: textTheme.labelSmall?.copyWith(
                color: AppTheme.inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );

    final priceColumn = Column(
      crossAxisAlignment: isLargeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          priceLabel,
          key: Key('sale_price_${record.id}'),
          style: textTheme.titleMedium?.copyWith(
            color: hasVerifiedPrice
                ? AppTheme.successGreenText
                : AppTheme.accentAmber,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (baselinePriceLabel != null)
          Text(
            baselinePriceLabel!,
            style: textTheme.labelSmall?.copyWith(
              color: AppTheme.inkSecondary,
              decoration: TextDecoration.lineThrough,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );

    final actionButtons = <Widget>[
      if (onViewBillPad != null)
        IconButton(
          key: Key('bill_pad_${record.id}'),
          onPressed: onViewBillPad,
          tooltip: 'Open bill pad for ${record.title}',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(
            Icons.receipt_long_outlined,
            size: 20,
            color: AppTheme.accentTeal,
          ),
        ),
      if (onEditPrice != null)
        IconButton(
          key: Key('edit_sale_${record.id}'),
          onPressed: onEditPrice,
          tooltip: 'Edit selling price for ${record.title}',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(
            Icons.edit_outlined,
            size: 20,
            color: AppTheme.inkPrimary,
          ),
        ),
      if (onUndo != null)
        IconButton(
          key: Key('undo_sale_${record.id}'),
          onPressed: onUndo,
          tooltip: 'Revert sale for ${record.title}',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(
            Icons.undo_rounded,
            size: 20,
            color: AppTheme.inkSecondary,
          ),
        ),
    ];

    final headerContent = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isLargeText) ...[
            infoColumn,
            const SizedBox(height: 8),
            priceColumn,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: infoColumn),
                const SizedBox(width: 12),
                priceColumn,
              ],
            ),
        ],
      ),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onViewBillPad != null)
            Semantics(
              button: true,
              label: 'Open bill pad for ${record.title}',
              child: InkWell(onTap: onViewBillPad, child: headerContent),
            )
          else
            MergeSemantics(child: headerContent),
          if (actionButtons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: actionButtons,
              ),
            ),
        ],
      ),
    );
  }
}

/// Aggregated per-title sales breakdown card shown when viewing `By Book` mode.
class BookSalesSummaryCard extends StatelessWidget {
  /// Creates a [BookSalesSummaryCard].
  const BookSalesSummaryCard({
    super.key,
    required this.stat,
    required this.copiesLabel,
    required this.billsLabel,
    required this.revenueLabel,
  });

  final BookSalesStat stat;
  final String copiesLabel;
  final String billsLabel;
  final String revenueLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return MergeSemantics(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${stat.author} • $billsLabel ${stat.transactionCount == 1 ? 'bill' : 'bills'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$copiesLabel ${stat.copiesSold == 1 ? 'copy' : 'copies'}',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppTheme.accentTeal,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    revenueLabel,
                    style: textTheme.labelMedium?.copyWith(
                      color:
                          stat.unverifiedCopies > 0 && stat.verifiedRevenue == 0
                          ? AppTheme.accentAmber
                          : AppTheme.successGreenText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, this.accentColor});

  final String label;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final color = accentColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color != null
            ? color.withValues(alpha: 0.1)
            : AppTheme.surfaceWarm,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: color != null
              ? color.withValues(alpha: 0.35)
              : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color ?? AppTheme.inkPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
