import 'package:flutter/material.dart';

import '../../../../domain/models/sale_record.dart';
import '../../../../domain/models/sales_analytics.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/todays_sales_view_model.dart';
import 'all_sales_entries_view.dart';
import 'widgets/edit_sale_price_dialog.dart';
import 'widgets/revert_sale_dialog.dart';
import 'widgets/sale_bill_pad_dialog.dart';
import 'widgets/sale_entry_cards.dart';
import 'widgets/sales_charts.dart';

/// Full Sales History & Book-Wise Analytics view with custom date range
/// filtering, editable bill prices & bill pad preview, non-duplicate unified
/// breakdown (capped to 3 preview items + "See More"), market-style daily chart,
/// sale reversal, and PDF report export.
class TodaysSalesView extends StatefulWidget {
  /// Creates a [TodaysSalesView].
  const TodaysSalesView({
    super.key,
    required this.viewModel,
    this.staffName,
    this.onConfirmUndoSale,
    this.onEditSalePrice,
    this.onExportPdf,
  });

  final TodaysSalesViewModel viewModel;
  final String? staffName;
  final Future<void> Function(SaleRecord record)? onConfirmUndoSale;
  final Future<void> Function(SaleRecord record, double newUnitPrice)?
  onEditSalePrice;
  final Future<void> Function()? onExportPdf;

  @override
  State<TodaysSalesView> createState() => _TodaysSalesViewState();
}

class _TodaysSalesViewState extends State<TodaysSalesView> {
  static const int _previewLimit = 3;

  SalesBreakdownMode _breakdownMode = SalesBreakdownMode.bills;

  Future<void> _pickDateRange(BuildContext context) async {
    final now = DateTime.now();
    final vm = widget.viewModel;
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: vm.rangeStart, end: vm.rangeEnd),
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Select Date Range (From – To)',
      saveText: 'Apply',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppTheme.accentTeal,
              onPrimary: Colors.white,
              secondaryContainer: AppTheme.accentTeal.withValues(alpha: 0.14),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      vm.selectDateRange(picked.start, picked.end);
    }
  }

  Future<void> _handleRevertTap(BuildContext context, SaleRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RevertSaleDialog(
        bookTitle: record.title,
        quantityLabel: widget.viewModel.formatCount(record.quantity),
      ),
    );

    if (confirmed == true && widget.onConfirmUndoSale != null) {
      await widget.onConfirmUndoSale!(record);
    }
  }

  Future<void> _handleEditPriceTap(
    BuildContext context,
    SaleRecord record,
  ) async {
    final updatedPrice = await showDialog<double>(
      context: context,
      builder: (_) => EditSalePriceDialog(record: record),
    );
    if (updatedPrice == null || !mounted) return;

    if (widget.onEditSalePrice != null) {
      await widget.onEditSalePrice!(record, updatedPrice);
    } else {
      await widget.viewModel.updateSalePrice(record, updatedPrice);
    }
  }

  Future<void> _handleViewBillPad(
    BuildContext context,
    SaleRecord record,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => SaleBillPadDialog(
        viewModel: widget.viewModel,
        recordId: record.id,
        staffName: widget.staffName,
        onEditPrice: (latestRecord) =>
            _handleEditPriceTap(dialogContext, latestRecord),
      ),
    );
  }

  Future<void> _openAllSalesEntries(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => AllSalesEntriesView(
          viewModel: widget.viewModel,
          initialMode: _breakdownMode,
          onViewBillPad: (record) => _handleViewBillPad(routeContext, record),
          onEditPrice: (record) => _handleEditPriceTap(routeContext, record),
          onUndoSale: widget.onConfirmUndoSale != null
              ? (record) => _handleRevertTap(routeContext, record)
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;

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
        final insights = viewModel.insightsAnalytics;
        final marketSeries = viewModel.marketChartSeries;

        final bookStats = scoped.bookBreakdown;
        final activeListLength = _breakdownMode == SalesBreakdownMode.bills
            ? sales.length
            : bookStats.length;
        final visibleCount = activeListLength > _previewLimit
            ? _previewLimit
            : activeListLength;
        final hasMoreEntries = activeListLength > _previewLimit;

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
                    onPickDateRange: () => _pickDateRange(context),
                    onExportPdf: widget.onExportPdf,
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
                        subtitle: 'Pick another date range or switch to All Time to inspect historical sales.',
                      )
                    else ...[
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          _SectionHeading(
                            title: _breakdownMode == SalesBreakdownMode.bills
                                ? 'Sold Bills (${viewModel.formatCount(sales.length)})'
                                : 'Book Totals (${viewModel.formatCount(bookStats.length)})',
                          ),
                          SegmentedButton<SalesBreakdownMode>(
                            key: const Key('sales_breakdown_mode_toggle'),
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment<SalesBreakdownMode>(
                                value: SalesBreakdownMode.bills,
                                label: Text(
                                  'Bills (${viewModel.formatCount(sales.length)})',
                                ),
                              ),
                              ButtonSegment<SalesBreakdownMode>(
                                value: SalesBreakdownMode.byBook,
                                label: Text(
                                  'By Book (${viewModel.formatCount(bookStats.length)})',
                                ),
                              ),
                            ],
                            selected: {_breakdownMode},
                            onSelectionChanged: (sel) =>
                                setState(() => _breakdownMode = sel.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_breakdownMode == SalesBreakdownMode.bills)
                        for (var i = 0; i < visibleCount; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          SaleBillCard(
                            record: sales[i],
                            qtyLabel: viewModel.formatCount(sales[i].quantity),
                            priceLabel: viewModel.formatRecordPrice(sales[i]),
                            baselinePriceLabel:
                                (sales[i].hasManualPriceAdjustment &&
                                    sales[i].baselineListedPrice != null &&
                                    sales[i].effectiveUnitPrice != null &&
                                    (sales[i].baselineListedPrice! -
                                                sales[i].effectiveUnitPrice!)
                                            .abs() >
                                        0.009)
                                ? viewModel.formatCurrencyAmount(
                                    sales[i].baselineListedPrice! *
                                        sales[i].quantity,
                                    symbol: sales[i].currencySymbol,
                                  )
                                : null,
                            dateLabel: viewModel.formatDateLabel(
                              sales[i].soldAt,
                            ),
                            timeLabel: viewModel.formatSaleTime(sales[i]),
                            onViewBillPad: () =>
                                _handleViewBillPad(context, sales[i]),
                            onEditPrice: () =>
                                _handleEditPriceTap(context, sales[i]),
                            onUndo: widget.onConfirmUndoSale != null
                                ? () => _handleRevertTap(context, sales[i])
                                : null,
                          ),
                        ]
                      else
                        for (var i = 0; i < visibleCount; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          BookSalesSummaryCard(
                            stat: bookStats[i],
                            copiesLabel: viewModel.formatCount(
                              bookStats[i].copiesSold,
                            ),
                            billsLabel: viewModel.formatCount(
                              bookStats[i].transactionCount,
                            ),
                            revenueLabel: viewModel.formatBookStatRevenue(
                              bookStats[i],
                            ),
                          ),
                        ],
                      if (hasMoreEntries) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          key: const Key('sales_see_more_button'),
                          onPressed: () => _openAllSalesEntries(context),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: AppTheme.accentTeal,
                            side: BorderSide(
                              color: AppTheme.accentTeal.withValues(alpha: 0.4),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.list_alt_rounded, size: 18),
                          label: Text(
                            'See More • View All ${viewModel.formatCount(activeListLength)} Entries',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
                    if (insights.totalCopiesSold > 0 ||
                        marketSeries.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const _SectionHeading(title: 'Advanced Sales Insights'),
                      const SizedBox(height: 10),
                      if (insights.totalCopiesSold > 0) ...[
                        _InsightsGrid(overall: insights, viewModel: viewModel),
                        const SizedBox(height: 14),
                      ],
                      SalesTrendWaveChart(
                        points: marketSeries,
                        subtitle: viewModel.marketChartSubtitle,
                        currencySymbol: insights.currencySymbol,
                      ),
                      if (insights.totalCopiesSold > 0) ...[
                        const SizedBox(height: 14),
                        TimeOfDaySalesChart(
                          buckets: insights.timeOfDayBuckets,
                          peakHourLabel: insights.peakHour != null
                              ? viewModel.formatHourSlot(
                                  insights.peakHour!.hour,
                                )
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TopBooksChart(topBooks: insights.bookBreakdown),
                      ],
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
    required this.onPickDateRange,
    this.onExportPdf,
  });

  final TodaysSalesViewModel viewModel;
  final VoidCallback onPickDateRange;
  final Future<void> Function()? onExportPdf;

  @override
  Widget build(BuildContext context) {
    final isRangeSelected =
        viewModel.scope == SalesDateScope.dateRange ||
        viewModel.scope == SalesDateScope.selectedDate;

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
            ChoiceChip(
              key: const Key('sales_pick_date_button'),
              avatar: Icon(
                Icons.date_range_rounded,
                size: 16,
                color: isRangeSelected ? Colors.white : AppTheme.accentTeal,
              ),
              label: Text(viewModel.dateRangeChipLabel),
              selected: isRangeSelected,
              onSelected: (_) => onPickDateRange(),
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
                            color: Colors.white.withValues(alpha: 0.9),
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
                          color: Colors.white.withValues(alpha: 0.9),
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
              '${viewModel.formatCount(overall.mostFrequentBook!.copiesSold)} ${overall.mostFrequentBook!.copiesSold == 1 ? 'copy' : 'copies'} sold',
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
              '${viewModel.formatCount(overall.peakDay!.copiesSold)} ${overall.peakDay!.copiesSold == 1 ? 'copy' : 'copies'} sold',
        ),
      if (overall.peakHour != null)
        _InsightCard(
          icon: Icons.schedule_rounded,
          title: 'Peak Sales Hour',
          value: viewModel.formatHourSlot(overall.peakHour!.hour),
          subtitle: overall.peakTimeOfDay != null
              ? 'Best period: ${overall.peakTimeOfDay!.label}'
              : '${viewModel.formatCount(overall.peakHour!.copiesSold)} ${overall.peakHour!.copiesSold == 1 ? 'copy' : 'copies'}',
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
