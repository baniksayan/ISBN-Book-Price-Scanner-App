import 'package:flutter/material.dart';

import '../../../../domain/models/sale_record.dart';
import '../../../core/app_theme.dart';
import '../view_models/todays_sales_view_model.dart';
import 'widgets/sale_entry_cards.dart';

/// Dedicated full-screen page displaying the complete organized list of sold
/// product entries & book-wise totals when the user taps "See More".
class AllSalesEntriesView extends StatefulWidget {
  /// Creates an [AllSalesEntriesView].
  const AllSalesEntriesView({
    super.key,
    required this.viewModel,
    this.initialMode = SalesBreakdownMode.bills,
    this.onViewBillPad,
    this.onEditPrice,
    this.onUndoSale,
  });

  final TodaysSalesViewModel viewModel;
  final SalesBreakdownMode initialMode;
  final Future<void> Function(SaleRecord record)? onViewBillPad;
  final Future<void> Function(SaleRecord record)? onEditPrice;
  final Future<void> Function(SaleRecord record)? onUndoSale;

  @override
  State<AllSalesEntriesView> createState() => _AllSalesEntriesViewState();
}

class _AllSalesEntriesViewState extends State<AllSalesEntriesView> {
  final TextEditingController _searchController = TextEditingController();
  late SalesBreakdownMode _mode;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final normalized = _query.trim().toLowerCase();

        final filteredBills = normalized.isEmpty
            ? vm.sales
            : vm.sales
                  .where(
                    (r) =>
                        r.title.toLowerCase().contains(normalized) ||
                        r.author.toLowerCase().contains(normalized) ||
                        r.isbn.toLowerCase().contains(normalized),
                  )
                  .toList(growable: false);

        final breakdown = vm.scopedAnalytics.bookBreakdown;
        final filteredBooks = normalized.isEmpty
            ? breakdown
            : breakdown
                  .where(
                    (b) =>
                        b.title.toLowerCase().contains(normalized) ||
                        b.author.toLowerCase().contains(normalized) ||
                        b.catalogKey.toLowerCase().contains(normalized),
                  )
                  .toList(growable: false);

        final count = _mode == SalesBreakdownMode.bills
            ? filteredBills.length
            : filteredBooks.length;

        return Scaffold(
          appBar: AppBar(title: Text('All Sales • ${vm.activeScopeLabel}')),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.accentTeal,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${vm.formattedTotalUnits} ${vm.totalUnitsSold == 1 ? 'Book Sold' : 'Books Sold'}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                Text(
                                  vm.formattedTotalRevenue,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('all_sales_search_input'),
                            controller: _searchController,
                            onChanged: (v) => setState(() => _query = v),
                            decoration: InputDecoration(
                              hintText: 'Search sold book, author, or ISBN...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _query.isNotEmpty
                                  ? Semantics(
                                      label: 'Clear search',
                                      button: true,
                                      child: IconButton(
                                        tooltip: 'Clear search',
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _query = '');
                                        },
                                        icon: const Icon(Icons.close_rounded),
                                      ),
                                    )
                                  : null,
                              filled: true,
                              fillColor: AppTheme.cardWhite,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<SalesBreakdownMode>(
                            key: const Key('all_sales_mode_toggle'),
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment<SalesBreakdownMode>(
                                value: SalesBreakdownMode.bills,
                                label: Text(
                                  'Bills (${vm.formatCount(vm.sales.length)})',
                                ),
                              ),
                              ButtonSegment<SalesBreakdownMode>(
                                value: SalesBreakdownMode.byBook,
                                label: Text(
                                  'By Book (${vm.formatCount(breakdown.length)})',
                                ),
                              ),
                            ],
                            selected: {_mode},
                            onSelectionChanged: (sel) =>
                                setState(() => _mode = sel.first),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: count == 0
                          ? Center(
                              child: Text(
                                'No matching sales entries.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: AppTheme.inkSecondary),
                              ),
                            )
                          : ListView.separated(
                              key: const Key('all_sales_full_list'),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: count,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                if (_mode == SalesBreakdownMode.byBook) {
                                  final stat = filteredBooks[index];
                                  return BookSalesSummaryCard(
                                    stat: stat,
                                    copiesLabel: vm.formatCount(
                                      stat.copiesSold,
                                    ),
                                    billsLabel: vm.formatCount(
                                      stat.transactionCount,
                                    ),
                                    revenueLabel: vm.formatBookStatRevenue(
                                      stat,
                                    ),
                                  );
                                }

                                final record = filteredBills[index];
                                final baselinePrice =
                                    record.baselineListedPrice;
                                final baseline =
                                    (record.hasManualPriceAdjustment &&
                                        baselinePrice != null &&
                                        record.effectiveUnitPrice != null &&
                                        (baselinePrice -
                                                    record.effectiveUnitPrice!)
                                                .abs() >
                                            0.009)
                                    ? vm.formatCurrencyAmount(
                                        baselinePrice * record.quantity,
                                        symbol: record.currencySymbol,
                                      )
                                    : null;
                                return SaleBillCard(
                                  record: record,
                                  qtyLabel: vm.formatCount(record.quantity),
                                  priceLabel: vm.formatRecordPrice(record),
                                  baselinePriceLabel: baseline,
                                  dateLabel: vm.formatDateLabel(record.soldAt),
                                  timeLabel: vm.formatSaleTime(record),
                                  onViewBillPad: widget.onViewBillPad != null
                                      ? () => widget.onViewBillPad!(record)
                                      : null,
                                  onEditPrice: widget.onEditPrice != null
                                      ? () => widget.onEditPrice!(record)
                                      : null,
                                  onUndo: widget.onUndoSale != null
                                      ? () => widget.onUndoSale!(record)
                                      : null,
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
