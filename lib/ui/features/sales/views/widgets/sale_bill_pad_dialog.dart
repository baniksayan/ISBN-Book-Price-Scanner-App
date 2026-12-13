import 'package:flutter/material.dart';

import '../../../../../domain/models/sale_record.dart';
import '../../../../core/app_constants.dart';
import '../../../../core/app_theme.dart';
import '../../view_models/todays_sales_view_model.dart';

/// Customer-ready Bill Pad / Receipt preview bound reactively to [viewModel]
/// so any manual selling price edit reflects immediately on the bill pad.
class SaleBillPadDialog extends StatelessWidget {
  /// Creates a [SaleBillPadDialog].
  const SaleBillPadDialog({
    super.key,
    required this.viewModel,
    required this.recordId,
    this.staffName,
    this.onEditPrice,
  });

  final TodaysSalesViewModel viewModel;
  final String recordId;
  final String? staffName;
  final Future<void> Function(SaleRecord record)? onEditPrice;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        SaleRecord? record;
        for (final item in viewModel.allSales) {
          if (item.id == recordId) {
            record = item;
            break;
          }
        }
        if (record == null) {
          return const SizedBox.shrink();
        }
        final activeRecord = record;
        final textTheme = Theme.of(context).textTheme;
        final stackActions = MediaQuery.textScalerOf(context).scale(16) >= 24;
        final effectiveUnit = activeRecord.effectiveUnitPrice;
        final mrp = activeRecord.unitMrp;
        final savings =
            (mrp != null && effectiveUnit != null && mrp > effectiveUnit)
            ? (mrp - effectiveUnit) * activeRecord.quantity
            : null;
        final billNumber = activeRecord.id.length > 6
            ? activeRecord.id
                  .substring(activeRecord.id.length - 6)
                  .toUpperCase()
            : activeRecord.id.toUpperCase();

        final closeButton = FilledButton(
          key: const Key('close_bill_pad_button'),
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFEAEFF4),
            foregroundColor: AppTheme.inkPrimary,
            elevation: 0,
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text(
            'Close',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        );

        final editButton = onEditPrice != null
            ? FilledButton.icon(
                key: const Key('bill_pad_edit_price_button'),
                onPressed: () => onEditPrice!(activeRecord),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text(
                  'Edit Price',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              )
            : null;

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              color: AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(26),
              clipBehavior: Clip.antiAlias,
              elevation: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                    color: AppTheme.accentTeal,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.receipt_long_rounded,
                          color: AppTheme.highlightAmber,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  '${AppConstants.appName} • Bill Pad',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                'Bill #$billNumber • ${viewModel.formatDateLabel(activeRecord.soldAt)} ${viewModel.formatSaleTime(activeRecord)}',
                                style: textTheme.labelSmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('bill_pad_close_icon'),
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Close bill pad',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            activeRecord.title,
                            style: textTheme.titleMedium?.copyWith(
                              color: AppTheme.inkPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${activeRecord.author} • ISBN ${activeRecord.isbn.isNotEmpty ? activeRecord.isbn : activeRecord.catalogKey}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                          if (staffName != null &&
                              staffName!.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Handled by: ${staffName!.trim()}',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppTheme.accentTeal,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (activeRecord.hasManualPriceAdjustment) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentTeal.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    activeRecord.effectiveUnitPrice == 0
                                        ? 'Complimentary • Edited Price'
                                        : 'Edited Price',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppTheme.accentTeal,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          if (mrp != null)
                            _BillLineRow(
                              label: 'Original MRP',
                              value: viewModel.formatCurrencyAmount(
                                mrp,
                                symbol: activeRecord.currencySymbol,
                              ),
                            ),
                          if (activeRecord.catalogSellingPrice != null &&
                              activeRecord.hasManualPriceAdjustment)
                            _BillLineRow(
                              label: 'Catalog Selling Price',
                              value: viewModel.formatCurrencyAmount(
                                activeRecord.catalogSellingPrice!,
                                symbol: activeRecord.currencySymbol,
                              ),
                            ),
                          _BillLineRow(
                            label: 'Billed Selling Price',
                            value: effectiveUnit != null
                                ? viewModel.formatCurrencyAmount(
                                    effectiveUnit,
                                    symbol: activeRecord.currencySymbol,
                                  )
                                : 'Not verified',
                            valueKey: const Key('bill_pad_selling_price'),
                            highlightValue: true,
                          ),
                          _BillLineRow(
                            label: 'Quantity',
                            value: viewModel.formatCount(activeRecord.quantity),
                          ),
                          if (savings != null && savings > 0)
                            _BillLineRow(
                              label: 'Customer Savings',
                              value: viewModel.formatCurrencyAmount(
                                savings,
                                symbol: activeRecord.currencySymbol,
                              ),
                            ),
                          const SizedBox(height: 8),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total Bill Amount',
                                style: textTheme.titleSmall?.copyWith(
                                  color: AppTheme.inkPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                viewModel.formatRecordPrice(activeRecord),
                                key: const Key('bill_pad_total_amount'),
                                style: textTheme.headlineSmall?.copyWith(
                                  color: AppTheme.successGreenText,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (activeRecord.hasManualPriceAdjustment &&
                              effectiveUnit != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accentTeal.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                activeRecord.catalogSellingPrice != null
                                    ? 'Custom bill price updated from ${viewModel.formatCurrencyAmount(activeRecord.catalogSellingPrice!, symbol: activeRecord.currencySymbol)} to ${viewModel.formatCurrencyAmount(effectiveUnit, symbol: activeRecord.currencySymbol)}.'
                                    : 'Edited bill price set to ${viewModel.formatCurrencyAmount(effectiveUnit, symbol: activeRecord.currencySymbol)}.',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppTheme.accentTeal,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          if (editButton == null)
                            closeButton
                          else if (stackActions) ...[
                            editButton,
                            const SizedBox(height: 10),
                            closeButton,
                          ] else
                            Row(
                              children: [
                                Expanded(child: closeButton),
                                const SizedBox(width: 12),
                                Expanded(child: editButton),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BillLineRow extends StatelessWidget {
  const _BillLineRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.highlightValue = false,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final bool highlightValue;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: AppTheme.inkSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            key: valueKey,
            style: textTheme.bodyMedium?.copyWith(
              color: highlightValue ? AppTheme.accentTeal : AppTheme.inkPrimary,
              fontWeight: highlightValue ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
