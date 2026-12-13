import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../domain/models/sale_record.dart';
import '../../../../core/app_theme.dart';
import '../../../../core/formatters/indian_number_formatter.dart';

/// Modal allowing manual adjustment of a sold book's billed unit selling price
/// (e.g. negotiated customer discount from ₹249 down to ₹200).
class EditSalePriceDialog extends StatefulWidget {
  /// Creates an [EditSalePriceDialog].
  const EditSalePriceDialog({super.key, required this.record});

  final SaleRecord record;

  @override
  State<EditSalePriceDialog> createState() => _EditSalePriceDialogState();
}

class _EditSalePriceDialogState extends State<EditSalePriceDialog> {
  static const Color _cancelFill = Color(0xFFEAEFF4);

  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.record.effectiveUnitPrice;
    _controller = TextEditingController(
      text: initial == null ? '' : _formatEditableNumber(initial),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static String _formatEditableNumber(double value) {
    if ((value - value.roundToDouble()).abs() < 0.001) {
      return value.round().toString();
    }
    return value.toStringAsFixed(2);
  }

  double? get _parsedPrice {
    final raw = _controller.text.trim().replaceAll(',', '');
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  void _submit() {
    final parsed = _parsedPrice;
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
      setState(() {
        _error = 'Enter a valid non-negative selling price.';
      });
      return;
    }
    Navigator.of(context).pop<double>(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final record = widget.record;
    final stackActions = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final parsed = _parsedPrice;
    final minFloor = record.unitMinSellingPrice;
    final isBelowFloor =
        parsed != null && minFloor != null && minFloor > 0 && parsed < minFloor;
    final newBillTotal = parsed != null && parsed >= 0
        ? parsed * record.quantity
        : null;

    final cancelButton = FilledButton(
      key: const Key('cancel_edit_sale_price_button'),
      onPressed: () => Navigator.of(context).pop(),
      style: FilledButton.styleFrom(
        backgroundColor: _cancelFill,
        foregroundColor: AppTheme.inkPrimary,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: const Text(
        'Cancel',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );

    final saveButton = FilledButton.icon(
      key: const Key('confirm_edit_sale_price_button'),
      onPressed: _submit,
      icon: const Icon(Icons.check_rounded, size: 18),
      label: const Text(
        'Update Price',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: AppTheme.accentTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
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
                          const Color(0xFFD5F1F2).withValues(alpha: 0.8),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Edit Selling Price',
                        style: textTheme.titleLarge?.copyWith(
                          color: AppTheme.inkPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      record.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.inkSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWarm,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          if (record.unitMrp != null)
                            _RefMetric(
                              label: 'Original MRP',
                              value: IndianNumberFormatter.formatCurrency(
                                record.unitMrp!,
                                symbol: record.currencySymbol,
                              ),
                            ),
                          if (record.baselineListedPrice != null)
                            _RefMetric(
                              label: 'Listed Price',
                              value: IndianNumberFormatter.formatCurrency(
                                record.baselineListedPrice!,
                                symbol: record.currencySymbol,
                              ),
                            ),
                          if (record.unitBuyingPrice != null)
                            _RefMetric(
                              label: 'Buying Cost',
                              value: IndianNumberFormatter.formatCurrency(
                                record.unitBuyingPrice!,
                                symbol: record.currencySymbol,
                              ),
                            ),
                          if (minFloor != null)
                            _RefMetric(
                              label: 'Min Floor',
                              value: IndianNumberFormatter.formatCurrency(
                                minFloor,
                                symbol: record.currencySymbol,
                              ),
                            ),
                          _RefMetric(
                            label: 'Qty',
                            value: IndianNumberFormatter.formatInt(
                              record.quantity,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Final Unit Selling Price *',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppTheme.accentTeal,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('edit_sale_price_input'),
                      controller: _controller,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      onSubmitted: (_) => _submit(),
                      onChanged: (_) => setState(() => _error = null),
                      decoration: InputDecoration(
                        prefixText: '${record.currencySymbol} ',
                        hintText: 'e.g. 200',
                        errorText: _error,
                        filled: true,
                        fillColor: const Color(0xFFFAFDFD),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.accentTeal,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    if (newBillTotal != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Updated Bill Total',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppTheme.inkSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            IndianNumberFormatter.formatCurrency(
                              newBillTotal,
                              symbol: record.currencySymbol,
                            ),
                            key: const Key('edit_sale_live_total'),
                            style: textTheme.titleMedium?.copyWith(
                              color: AppTheme.successGreenText,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (isBelowFloor) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF5E6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.highlightAmber.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: AppTheme.accentAmber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Below normal minimum price (${IndianNumberFormatter.formatCurrency(minFloor, symbol: record.currencySymbol)}). Saving applies your custom bill agreement.',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppTheme.inkPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (stackActions) ...[
                      SizedBox(width: double.infinity, child: saveButton),
                      const SizedBox(height: 10),
                      SizedBox(width: double.infinity, child: cancelButton),
                    ] else
                      Row(
                        children: [
                          Expanded(child: cancelButton),
                          const SizedBox(width: 12),
                          Expanded(child: saveButton),
                        ],
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IconButton(
                  key: const Key('edit_sale_price_close_button'),
                  onPressed: () => Navigator.of(context).pop(),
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

class _RefMetric extends StatelessWidget {
  const _RefMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: AppTheme.inkSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: textTheme.labelLarge?.copyWith(
            color: AppTheme.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
