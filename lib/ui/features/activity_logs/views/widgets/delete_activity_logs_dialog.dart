import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';
import '../../../../core/formatters/indian_number_formatter.dart';
import '../../view_models/activity_logs_view_model.dart';

/// Confirmation modal allowing the user to verify or refine the date/time
/// range and confirm permanent deletion of matching offline activity logs.
class DeleteActivityLogsDialog extends StatefulWidget {
  /// Creates a [DeleteActivityLogsDialog].
  const DeleteActivityLogsDialog({
    super.key,
    required this.initialFilter,
    required this.countMatching,
  });

  final ActivityLogFilter initialFilter;
  final int Function(ActivityLogFilter criteria) countMatching;

  @override
  State<DeleteActivityLogsDialog> createState() =>
      _DeleteActivityLogsDialogState();
}

class _DeleteActivityLogsDialogState extends State<DeleteActivityLogsDialog> {
  static const Color _deleteRed = Color(0xFFC81E1E);
  static const Color _cancelFill = Color(0xFFEAEFF4);
  static const Color _amberNoticeFill = Color(0xFFFFF5E6);

  late ActivityLogFilter _criteria;

  @override
  void initState() {
    super.initState();
    _criteria = widget.initialFilter;
  }

  Future<void> _pickFromDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _criteria.fromDate ?? _criteria.toDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
      helpText: 'Select start date',
    );
    if (picked == null || !mounted) return;
    final normalized = ActivityLogFilter.dateOnly(picked);
    setState(() {
      final currentTo = _criteria.toDate;
      final alignedTo =
          currentTo != null &&
              ActivityLogFilter.dateOnly(currentTo).isBefore(normalized)
          ? normalized
          : currentTo;
      _criteria = _criteria.copyWith(fromDate: normalized, toDate: alignedTo);
    });
  }

  Future<void> _pickToDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _criteria.toDate ?? _criteria.fromDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
      helpText: 'Select end date',
    );
    if (picked == null || !mounted) return;
    final normalized = ActivityLogFilter.dateOnly(picked);
    setState(() {
      final currentFrom = _criteria.fromDate;
      final alignedFrom =
          currentFrom != null &&
              ActivityLogFilter.dateOnly(currentFrom).isAfter(normalized)
          ? normalized
          : currentFrom;
      _criteria = _criteria.copyWith(fromDate: alignedFrom, toDate: normalized);
    });
  }

  Future<void> _pickFromTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _criteria.fromTime ?? const TimeOfDay(hour: 0, minute: 0),
      helpText: 'Select start time',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _criteria = _criteria.copyWith(fromTime: picked);
    });
  }

  Future<void> _pickToTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _criteria.toTime ?? const TimeOfDay(hour: 23, minute: 59),
      helpText: 'Select end time',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _criteria = _criteria.copyWith(toTime: picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stackActions = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final matchCount = widget.countMatching(_criteria);
    final formattedCount = IndianNumberFormatter.formatInt(matchCount);
    final scopeDescription = _criteria.describeScope(
      formatDate: ActivityLogsViewModel.formatDate,
      formatTime: ActivityLogsViewModel.formatTime,
      categoryLabel: ActivityLogsViewModel.categoryLabel,
    );

    final cancelButton = FilledButton(
      key: const Key('cancel_delete_logs_button'),
      onPressed: () => Navigator.of(context).pop(),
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
      key: const Key('confirm_delete_logs_button'),
      onPressed: matchCount > 0
          ? () => Navigator.of(context).pop<ActivityLogFilter>(_criteria)
          : null,
      icon: const Icon(Icons.delete_outline_rounded, size: 18),
      label: const Text(
        'Confirm Delete',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: _deleteRed,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                          const Color(0xFFFEE2E2).withValues(alpha: 0.72),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFEE2E2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.delete_sweep_rounded,
                          color: _deleteRed,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      child: Text.rich(
                        TextSpan(
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.inkPrimary,
                            letterSpacing: -0.3,
                          ),
                          children: const [
                            TextSpan(text: 'Delete '),
                            TextSpan(
                              text: 'Logs?',
                              style: TextStyle(color: _deleteRed),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Are you sure you want to permanently delete the selected activity logs?',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppTheme.inkSecondary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Date & Time Range',
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelLarge?.copyWith(
                              color: AppTheme.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_criteria.hasAnyFilter)
                          TextButton(
                            key: const Key('delete_dialog_clear_range_button'),
                            onPressed: () {
                              setState(() {
                                _criteria = const ActivityLogFilter();
                              });
                            },
                            child: const Text('All Logs'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: _RangePickerPill(
                            buttonKey: const Key(
                              'delete_dialog_from_date_button',
                            ),
                            icon: Icons.calendar_today_outlined,
                            label: _criteria.fromDate == null
                                ? 'From Date'
                                : ActivityLogsViewModel.formatDate(
                                    _criteria.fromDate!,
                                  ),
                            isActive: _criteria.fromDate != null,
                            onTap: _pickFromDate,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _RangePickerPill(
                            buttonKey: const Key(
                              'delete_dialog_to_date_button',
                            ),
                            icon: Icons.event_outlined,
                            label: _criteria.toDate == null
                                ? 'To Date'
                                : ActivityLogsViewModel.formatDate(
                                    _criteria.toDate!,
                                  ),
                            isActive: _criteria.toDate != null,
                            onTap: _pickToDate,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _RangePickerPill(
                            buttonKey: const Key(
                              'delete_dialog_from_time_button',
                            ),
                            icon: Icons.schedule_rounded,
                            label: _criteria.fromTime == null
                                ? 'From Time'
                                : ActivityLogsViewModel.formatTime(
                                    _criteria.fromTime!,
                                  ),
                            isActive: _criteria.fromTime != null,
                            onTap: _pickFromTime,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _RangePickerPill(
                            buttonKey: const Key(
                              'delete_dialog_to_time_button',
                            ),
                            icon: Icons.access_time_filled_rounded,
                            label: _criteria.toTime == null
                                ? 'To Time'
                                : ActivityLogsViewModel.formatTime(
                                    _criteria.toTime!,
                                  ),
                            isActive: _criteria.toTime != null,
                            onTap: _pickToTime,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _amberNoticeFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.highlightAmber.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.info_outline_rounded,
                              color: AppTheme.accentAmber,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppTheme.inkPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    children: [
                                      TextSpan(
                                        text:
                                            '$formattedCount ${matchCount == 1 ? 'log' : 'logs'} ',
                                        style: const TextStyle(
                                          color: AppTheme.dangerRed,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: 'will be permanently removed.',
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Scope: $scopeDescription',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppTheme.inkSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'This deletion will be recorded in Activity Logs.',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppTheme.inkPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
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
                  key: const Key('delete_logs_close_button'),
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

class _RangePickerPill extends StatelessWidget {
  const _RangePickerPill({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: buttonKey,
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        backgroundColor: isActive
            ? AppTheme.accentTeal.withValues(alpha: 0.1)
            : Colors.white,
        foregroundColor: isActive ? AppTheme.accentTeal : AppTheme.inkPrimary,
        side: BorderSide(
          color: isActive
              ? AppTheme.accentTeal
              : Colors.black.withValues(alpha: 0.2),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}
