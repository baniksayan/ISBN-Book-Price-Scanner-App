import 'package:flutter/material.dart';

import '../../../../domain/models/sale_record.dart';
import '../../../core/app_theme.dart';
import '../view_models/todays_sales_view_model.dart';

/// Displays Today's Sales summary and individual sale entries.
class TodaysSalesView extends StatelessWidget {
  /// Creates a [TodaysSalesView].
  const TodaysSalesView({super.key, required this.viewModel, this.onUndoSale});

  final TodaysSalesViewModel viewModel;
  final Future<void> Function(SaleRecord record)? onUndoSale;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        if (viewModel.isLoading) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.accentTeal),
          );
        }

        final sales = viewModel.sales;

        return ListView(
          key: const Key('todays_sales_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _SummaryCard(viewModel: viewModel),
            const SizedBox(height: 16),
            if (sales.isEmpty)
              const _EmptySalesCard()
            else ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  'Sold Today (${sales.length})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppTheme.inkSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (var i = 0; i < sales.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _SaleRecordCard(
                  record: sales[i],
                  priceLabel: viewModel.formatRecordPrice(sales[i]),
                  timeLabel: viewModel.formatSaleTime(sales[i]),
                  onUndo: onUndoSale != null
                      ? () => onUndoSale!(sales[i])
                      : null,
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.viewModel});

  final TodaysSalesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.accentTeal,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Today's Sales",
                  style: textTheme.labelLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  viewModel.formattedTotalRevenue,
                  key: const Key('todays_sales_total_revenue'),
                  style: textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  '${viewModel.totalUnitsSold}',
                  key: const Key('todays_sales_total_units'),
                  style: textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  viewModel.totalUnitsSold == 1 ? 'Book' : 'Books',
                  style: textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySalesCard extends StatelessWidget {
  const _EmptySalesCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_rounded,
              size: 44,
              color: AppTheme.inkSecondary.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 14),
            Text(
              'No sales recorded today',
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Select books using checkboxes on the Main Dashboard to mark them sold.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppTheme.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleRecordCard extends StatelessWidget {
  const _SaleRecordCard({
    required this.record,
    required this.priceLabel,
    required this.timeLabel,
    this.onUndo,
  });

  final SaleRecord record;
  final String priceLabel;
  final String timeLabel;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppTheme.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${record.author} • Qty ${record.quantity} • $timeLabel',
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
            Text(
              priceLabel,
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.successGreen,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (onUndo != null) ...[
              const SizedBox(width: 4),
              IconButton(
                key: Key('undo_sale_${record.id}'),
                onPressed: onUndo,
                tooltip: 'Undo sale',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.undo_rounded,
                  size: 20,
                  color: AppTheme.inkSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
