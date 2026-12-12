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
            child: CircularProgressIndicator(
              color: AppTheme.accentTeal,
              semanticsLabel: "Loading Today's Sales",
            ),
          );
        }

        final sales = viewModel.sales;

        return SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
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
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Sold Today (${sales.length})',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: AppTheme.inkSecondary,
                                fontWeight: FontWeight.w700,
                              ),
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
              ),
            ),
          ),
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

    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.accentTeal,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          "Today's Sales",
                          style: textTheme.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                          ),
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
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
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
                          color: Colors.white.withValues(alpha: 0.88),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (viewModel.hasUnverifiedItems) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('todays_sales_unverified_note'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.highlightAmber.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.highlightAmber.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        viewModel.unverifiedSummaryNote,
                        style: textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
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
          maxLines: isLargeText ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: AppTheme.inkSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _MetaBadge(label: 'Qty ${record.quantity}'),
            Text(
              timeLabel,
              style: textTheme.labelSmall?.copyWith(
                color: AppTheme.inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );

    final priceWidget = Text(
      priceLabel,
      style: textTheme.titleMedium?.copyWith(
        color: hasVerifiedPrice
            ? AppTheme.successGreenText
            : AppTheme.accentAmber,
        fontWeight: FontWeight.w800,
      ),
    );

    final undoWidget = onUndo != null
        ? IconButton(
            key: Key('undo_sale_${record.id}'),
            onPressed: onUndo,
            tooltip: 'Undo sale for ${record.title}',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(
              Icons.undo_rounded,
              size: 20,
              color: AppTheme.inkSecondary,
            ),
          )
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
        child: isLargeText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MergeSemantics(child: infoColumn),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: priceWidget),
                      ?undoWidget,
                    ],
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: MergeSemantics(
                      child: Row(
                        children: [
                          Expanded(child: infoColumn),
                          const SizedBox(width: 12),
                          Flexible(flex: 0, child: priceWidget),
                        ],
                      ),
                    ),
                  ),
                  if (undoWidget != null) ...[
                    const SizedBox(width: 4),
                    undoWidget,
                  ],
                ],
              ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWarm,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppTheme.inkPrimary, fontWeight: FontWeight.w600),
      ),
    );
  }
}
