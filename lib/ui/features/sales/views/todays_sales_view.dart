import 'package:flutter/material.dart';

import '../../../../domain/models/sale_record.dart';
import '../../../../domain/models/sales_analytics.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/todays_sales_view_model.dart';
import 'widgets/revert_sale_dialog.dart';
import 'widgets/sales_charts.dart';

/// Full Sales History & Book-Wise Analytics view with date filtering,
/// modern chart visualizations, confirmation-gated sale revert, and PDF export.
class TodaysSalesView extends StatelessWidget {
  /// Creates a [TodaysSalesView].
  const TodaysSalesView({
    super.key,
    required this.viewModel,
    this.onConfirmUndoSale,
    this.onExportPdf,
  });

  final TodaysSalesViewModel viewModel;
  final Future<void> Function(SaleRecord record)? onConfirmUndoSale;
  final Future<void> Function()? onExportPdf;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: viewModel.selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) {
      viewModel.selectDate(picked);
    }
  }

  Future<void> _handleRevertTap(BuildContext context, SaleRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RevertSaleDialog(
        bookTitle: record.title,
        quantityLabel: viewModel.formatCount(record.quantity),
      ),
    );

    if (confirmed == true && onConfirmUndoSale != null) {
      await onConfirmUndoSale!(record);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        if (viewModel.isLoading) {
          return const StoreLoadingState(
            message: 'Loading Sales & Analytics...',
            subtitle: 'Preparing book-wise insights and daily history',
            semanticsLabel: 'Loading Sales & Analytics',
          );
        }

        final sales = viewModel.sales;
        final scoped = viewModel.scopedAnalytics;
        final overall = viewModel.overallAnalytics;

        return SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: ListView(
                key: const Key('todays_sales_list'),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _FilterAndExportBar(
                    viewModel: viewModel,
                    onPickDate: () => _pickDate(context),
                    onExportPdf: onExportPdf,
                  ),
                  const SizedBox(height: 12),
                  _SummaryCard(viewModel: viewModel),
                  const SizedBox(height: 16),
                  if (sales.isEmpty && overall.totalCopiesSold == 0)
                    const _EmptySalesCard(
                      title: 'No sales recorded yet',
                      subtitle: 'Select books on Dashboard or Stock tab to record sales and unlock analytics.',
                    )
                  else ...[
                    if (sales.isEmpty)
                      _EmptySalesCard(
                        title: 'No sales on ${viewModel.activeScopeLabel}',
                        subtitle: 'Pick another date or switch to All Time to inspect historical sales.',
                      )
                    else ...[
                      _SectionHeading(
                        title:
                            'Book-Wise Sales (${scoped.bookBreakdown.length})',
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < scoped.bookBreakdown.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _BookWiseStatCard(
                          stat: scoped.bookBreakdown[i],
                          copiesLabel: viewModel.formatCount(
                            scoped.bookBreakdown[i].copiesSold,
                          ),
                          revenueLabel: viewModel.formatBookStatRevenue(
                            scoped.bookBreakdown[i],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      _SectionHeading(
                        title:
                            'Sales Transactions (${viewModel.formatCount(sales.length)})',
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < sales.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _SaleRecordCard(
                          record: sales[i],
                          qtyLabel: viewModel.formatCount(sales[i].quantity),
                          priceLabel: viewModel.formatRecordPrice(sales[i]),
                          dateLabel: viewModel.formatDateLabel(sales[i].soldAt),
                          timeLabel: viewModel.formatSaleTime(sales[i]),
                          onUndo: onConfirmUndoSale != null
                              ? () => _handleRevertTap(context, sales[i])
                              : null,
                        ),
                      ],
                    ],
                    if (overall.totalCopiesSold > 0) ...[
                      const SizedBox(height: 20),
                      const _SectionHeading(title: 'Advanced Sales Insights'),
                      const SizedBox(height: 10),
                      _InsightsGrid(overall: overall, viewModel: viewModel),
                      const SizedBox(height: 14),
                      SalesTrendWaveChart(points: overall.dailyTrend),
                      const SizedBox(height: 14),
                      TimeOfDaySalesChart(
                        buckets: overall.timeOfDayBuckets,
                        peakHourLabel: overall.peakHour != null
                            ? viewModel.formatHourSlot(overall.peakHour!.hour)
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TopBooksChart(topBooks: overall.bookBreakdown),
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

class _FilterAndExportBar extends StatelessWidget {
  const _FilterAndExportBar({
    required this.viewModel,
    required this.onPickDate,
    this.onExportPdf,
  });

  final TodaysSalesViewModel viewModel;
  final VoidCallback onPickDate;
  final Future<void> Function()? onExportPdf;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('sales_scope_today'),
              label: const Text('Today'),
              selected: viewModel.scope == SalesDateScope.today,
              onSelected: (_) => viewModel.selectToday(),
            ),
            ChoiceChip(
              key: const Key('sales_scope_all'),
              label: const Text('All Time'),
              selected: viewModel.scope == SalesDateScope.allHistory,
              onSelected: (_) => viewModel.selectAllHistory(),
            ),
            ActionChip(
              key: const Key('sales_pick_date_button'),
              avatar: const Icon(Icons.calendar_today_rounded, size: 16),
              label: Text(
                viewModel.scope == SalesDateScope.selectedDate
                    ? viewModel.formatDateLabel(viewModel.selectedDate)
                    : 'Pick Date',
              ),
              onPressed: onPickDate,
            ),
          ],
        ),
        if (onExportPdf != null)
          FilledButton.tonalIcon(
            key: const Key('export_sales_pdf_button'),
            onPressed: viewModel.isExporting ? null : onExportPdf,
            icon: viewModel.isExporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_rounded, size: 18),
            label: const Text('Export PDF'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accentTeal.withValues(alpha: 0.12),
              foregroundColor: AppTheme.accentTeal,
            ),
          ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: AppTheme.inkSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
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
                          viewModel.activeScopeLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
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
                        viewModel.formattedTotalUnits,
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

class _InsightsGrid extends StatelessWidget {
  const _InsightsGrid({required this.overall, required this.viewModel});

  final SalesAnalyticsSummary overall;
  final TodaysSalesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      if (overall.mostFrequentBook != null)
        _InsightCard(
          icon: Icons.auto_stories_rounded,
          title: 'Most Frequently Sold',
          value: overall.mostFrequentBook!.title,
          subtitle:
              '${viewModel.formatCount(overall.mostFrequentBook!.copiesSold)} copies sold',
        ),
      if (overall.bestRevenueBook != null)
        _InsightCard(
          icon: Icons.workspace_premium_rounded,
          title: 'Top Performing Over Time',
          value: overall.bestRevenueBook!.title,
          subtitle: viewModel.formatBookStatRevenue(overall.bestRevenueBook!),
        ),
      if (overall.peakDay != null)
        _InsightCard(
          icon: Icons.event_available_rounded,
          title: 'Peak Sales Day',
          value: viewModel.formatDateLabel(overall.peakDay!.date),
          subtitle:
              '${viewModel.formatCount(overall.peakDay!.copiesSold)} copies sold',
        ),
      if (overall.peakHour != null)
        _InsightCard(
          icon: Icons.schedule_rounded,
          title: 'Peak Sales Hour',
          value: viewModel.formatHourSlot(overall.peakHour!.hour),
          subtitle: overall.peakTimeOfDay != null
              ? 'Best period: ${overall.peakTimeOfDay!.label}'
              : '${viewModel.formatCount(overall.peakHour!.copiesSold)} copies',
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        if (columns == 1) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                cards[i],
              ],
            ],
          );
        }

        final tileWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final card in cards) SizedBox(width: tileWidth, child: card),
          ],
        );
      },
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.accentTeal.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppTheme.accentTeal, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppTheme.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: AppTheme.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.accentTeal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookWiseStatCard extends StatelessWidget {
  const _BookWiseStatCard({
    required this.stat,
    required this.copiesLabel,
    required this.revenueLabel,
  });

  final BookSalesStat stat;
  final String copiesLabel;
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
                      stat.author,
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

class _EmptySalesCard extends StatelessWidget {
  const _EmptySalesCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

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
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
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
    required this.qtyLabel,
    required this.priceLabel,
    required this.dateLabel,
    required this.timeLabel,
    this.onUndo,
  });

  final SaleRecord record;
  final String qtyLabel;
  final String priceLabel;
  final String dateLabel;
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
            _MetaBadge(label: 'Qty $qtyLabel'),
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
            tooltip: 'Revert sale for ${record.title}',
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
