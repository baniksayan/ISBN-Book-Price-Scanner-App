import 'package:flutter/material.dart';

import '../../../../data/services/export_service.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/activity_logs_view_model.dart';
import 'widgets/delete_activity_logs_dialog.dart';

/// Offline Activity Logs screen displaying what, when, and why for every user
/// action, with date/time filtering, offline exports (PDF/TXT/Excel), and
/// audited bulk log deletion.
class ActivityLogsView extends StatefulWidget {
  /// Creates an [ActivityLogsView].
  const ActivityLogsView({super.key, required this.viewModel});

  final ActivityLogsViewModel viewModel;

  @override
  State<ActivityLogsView> createState() => _ActivityLogsViewState();
}

class _ActivityLogsViewState extends State<ActivityLogsView> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.loadLogs();
  }

  Future<void> _export(ExportFormat format) async {
    final result = await widget.viewModel.exportLogs(format);
    if (!mounted || result == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Exported ${result.fileName}')));
  }

  Future<void> _pickFromDate() async {
    final vm = widget.viewModel;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: vm.fromDate ?? vm.toDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
      helpText: 'Filter from date',
    );
    if (picked == null || !mounted) return;
    vm.setFromDate(picked);
  }

  Future<void> _pickToDate() async {
    final vm = widget.viewModel;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: vm.toDate ?? vm.fromDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
      helpText: 'Filter to date',
    );
    if (picked == null || !mounted) return;
    vm.setToDate(picked);
  }

  Future<void> _pickFromTime() async {
    final vm = widget.viewModel;
    final picked = await showTimePicker(
      context: context,
      initialTime: vm.fromTime ?? const TimeOfDay(hour: 0, minute: 0),
      helpText: 'Filter from time',
    );
    if (picked == null || !mounted) return;
    vm.setFromTime(picked);
  }

  Future<void> _pickToTime() async {
    final vm = widget.viewModel;
    final picked = await showTimePicker(
      context: context,
      initialTime: vm.toTime ?? const TimeOfDay(hour: 23, minute: 59),
      helpText: 'Filter to time',
    );
    if (picked == null || !mounted) return;
    vm.setToTime(picked);
  }

  Future<void> _openDeleteDialog() async {
    final vm = widget.viewModel;
    if (vm.allLogs.isEmpty || vm.isDeleting) return;

    final confirmedCriteria = await showDialog<ActivityLogFilter>(
      context: context,
      builder: (_) => DeleteActivityLogsDialog(
        initialFilter: vm.filter,
        countMatching: vm.countMatching,
      ),
    );
    if (confirmedCriteria == null || !mounted) return;

    final deletedCount = await vm.deleteLogs(confirmedCriteria);
    if (!mounted || deletedCount <= 0) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Deleted $deletedCount ${deletedCount == 1 ? 'log' : 'logs'} and recorded deletion in Activity Logs',
          ),
          action: vm.hasActiveFilters
              ? SnackBarAction(label: 'Show All', onPressed: vm.clearAllFilters)
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final logs = vm.visibleLogs;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Activity Logs'),
            actions: [
              IconButton(
                key: const Key('activity_logs_delete_appbar_button'),
                tooltip: 'Delete activity logs',
                onPressed: (!vm.isDeleting && vm.allLogs.isNotEmpty)
                    ? _openDeleteDialog
                    : null,
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  color: AppTheme.dangerRed,
                ),
              ),
              PopupMenuButton<ExportFormat>(
                key: const Key('activity_logs_export_menu'),
                enabled: !vm.isExporting && logs.isNotEmpty,
                tooltip: 'Export activity logs',
                icon: vm.isExporting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded),
                onSelected: _export,
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    key: Key('export_logs_pdf'),
                    value: ExportFormat.pdf,
                    child: Row(
                      children: [
                        Icon(Icons.picture_as_pdf_rounded, size: 18),
                        SizedBox(width: 10),
                        Text('Export as PDF'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    key: Key('export_logs_txt'),
                    value: ExportFormat.txt,
                    child: Row(
                      children: [
                        Icon(Icons.description_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Export as TXT'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    key: Key('export_logs_excel'),
                    value: ExportFormat.excel,
                    child: Row(
                      children: [
                        Icon(Icons.table_chart_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Export as Excel (.xlsx)'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ExportQuickBar(
                            isExporting: vm.isExporting,
                            isDeleting: vm.isDeleting,
                            hasVisibleLogs: logs.isNotEmpty,
                            hasAnyLogs: vm.allLogs.isNotEmpty,
                            countLabel: vm.formattedLogCount,
                            onExport: _export,
                            onDelete: _openDeleteDialog,
                          ),
                          const SizedBox(height: 8),
                          _DateTimeFilterStrip(
                            fromDate: vm.fromDate,
                            toDate: vm.toDate,
                            fromTime: vm.fromTime,
                            toTime: vm.toTime,
                            isTodaySelected: vm.isTodaySelected,
                            hasDateTimeFilters: vm.hasDateTimeFilters,
                            onToggleToday: vm.toggleTodayFilter,
                            onPickFromDate: _pickFromDate,
                            onPickToDate: _pickToDate,
                            onPickFromTime: _pickFromTime,
                            onPickToTime: _pickToTime,
                            onClearDateTime: vm.clearDateTimeFilters,
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('All'),
                                  selected: vm.selectedCategory == null,
                                  onSelected: (_) => vm.setCategoryFilter(null),
                                ),
                                const SizedBox(width: 8),
                                for (final category
                                    in ActivityCategory.values) ...[
                                  ChoiceChip(
                                    label: Text(
                                      ActivityLogsViewModel.categoryLabel(
                                        category,
                                      ),
                                    ),
                                    selected: vm.selectedCategory == category,
                                    onSelected: (_) =>
                                        vm.setCategoryFilter(category),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: vm.isLoading
                          ? const StoreLoadingState(
                              message: 'Loading activity logs...',
                              subtitle: 'Reading offline audit history',
                            )
                          : logs.isEmpty
                          ? _EmptyLogsState(
                              hasAnyLogs: vm.allLogs.isNotEmpty,
                              onClearFilters: vm.clearAllFilters,
                            )
                          : ListView.separated(
                              key: const Key('activity_logs_list'),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: logs.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) => _LogEntryCard(
                                log: logs[index],
                                timestampLabel: vm.formatTimestamp(
                                  logs[index].timestamp,
                                ),
                                categoryLabel:
                                    ActivityLogsViewModel.categoryLabel(
                                      logs[index].category,
                                    ),
                              ),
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

class _DateTimeFilterStrip extends StatelessWidget {
  const _DateTimeFilterStrip({
    required this.fromDate,
    required this.toDate,
    required this.fromTime,
    required this.toTime,
    required this.isTodaySelected,
    required this.hasDateTimeFilters,
    required this.onToggleToday,
    required this.onPickFromDate,
    required this.onPickToDate,
    required this.onPickFromTime,
    required this.onPickToTime,
    required this.onClearDateTime,
  });

  final DateTime? fromDate;
  final DateTime? toDate;
  final TimeOfDay? fromTime;
  final TimeOfDay? toTime;
  final bool isTodaySelected;
  final bool hasDateTimeFilters;
  final VoidCallback onToggleToday;
  final VoidCallback onPickFromDate;
  final VoidCallback onPickToDate;
  final VoidCallback onPickFromTime;
  final VoidCallback onPickToTime;
  final VoidCallback onClearDateTime;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            key: const Key('logs_filter_today_chip'),
            label: const Text('Today'),
            selected: isTodaySelected,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => onToggleToday(),
          ),
          const SizedBox(width: 8),
          _FilterPillButton(
            buttonKey: const Key('logs_filter_from_date_button'),
            icon: Icons.calendar_today_outlined,
            label: fromDate == null
                ? 'From Date'
                : 'From: ${ActivityLogsViewModel.formatDate(fromDate!)}',
            isActive: fromDate != null,
            onTap: onPickFromDate,
          ),
          const SizedBox(width: 8),
          _FilterPillButton(
            buttonKey: const Key('logs_filter_to_date_button'),
            icon: Icons.event_outlined,
            label: toDate == null
                ? 'To Date'
                : 'To: ${ActivityLogsViewModel.formatDate(toDate!)}',
            isActive: toDate != null,
            onTap: onPickToDate,
          ),
          const SizedBox(width: 8),
          _FilterPillButton(
            buttonKey: const Key('logs_filter_from_time_button'),
            icon: Icons.schedule_rounded,
            label: fromTime == null
                ? 'From Time'
                : 'From: ${ActivityLogsViewModel.formatTime(fromTime!)}',
            isActive: fromTime != null,
            onTap: onPickFromTime,
          ),
          const SizedBox(width: 8),
          _FilterPillButton(
            buttonKey: const Key('logs_filter_to_time_button'),
            icon: Icons.access_time_filled_rounded,
            label: toTime == null
                ? 'To Time'
                : 'To: ${ActivityLogsViewModel.formatTime(toTime!)}',
            isActive: toTime != null,
            onTap: onPickToTime,
          ),
          if (hasDateTimeFilters) ...[
            const SizedBox(width: 8),
            TextButton.icon(
              key: const Key('logs_filter_clear_button'),
              onPressed: onClearDateTime,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.dangerRed,
                minimumSize: const Size(48, 48),
              ),
              icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
              label: const Text(
                'Clear',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterPillButton extends StatelessWidget {
  const _FilterPillButton({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: isActive
            ? AppTheme.accentTeal.withValues(alpha: 0.1)
            : AppTheme.cardWhite,
        foregroundColor: isActive ? AppTheme.accentTeal : AppTheme.inkPrimary,
        side: BorderSide(
          color: isActive
              ? AppTheme.accentTeal
              : Colors.black.withValues(alpha: 0.2),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    );
  }
}

class _ExportQuickBar extends StatelessWidget {
  const _ExportQuickBar({
    required this.isExporting,
    required this.isDeleting,
    required this.hasVisibleLogs,
    required this.hasAnyLogs,
    required this.countLabel,
    required this.onExport,
    required this.onDelete,
  });

  final bool isExporting;
  final bool isDeleting;
  final bool hasVisibleLogs;
  final bool hasAnyLogs;
  final String countLabel;
  final Future<void> Function(ExportFormat format) onExport;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          '$countLabel ${countLabel == '1' ? 'entry' : 'entries'}',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: AppTheme.inkSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('quick_export_pdf_button'),
              onPressed: (!isExporting && hasVisibleLogs)
                  ? () => onExport(ExportFormat.pdf)
                  : null,
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
              label: const Text('PDF'),
            ),
            OutlinedButton.icon(
              key: const Key('quick_export_txt_button'),
              onPressed: (!isExporting && hasVisibleLogs)
                  ? () => onExport(ExportFormat.txt)
                  : null,
              icon: const Icon(Icons.description_outlined, size: 16),
              label: const Text('TXT'),
            ),
            OutlinedButton.icon(
              key: const Key('quick_export_excel_button'),
              onPressed: (!isExporting && hasVisibleLogs)
                  ? () => onExport(ExportFormat.excel)
                  : null,
              icon: const Icon(Icons.table_chart_outlined, size: 16),
              label: const Text('Excel'),
            ),
            OutlinedButton.icon(
              key: const Key('activity_logs_delete_button'),
              onPressed: (!isDeleting && hasAnyLogs) ? onDelete : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.dangerRed,
                side: BorderSide(
                  color: hasAnyLogs
                      ? AppTheme.dangerRed.withValues(alpha: 0.5)
                      : Colors.black.withValues(alpha: 0.12),
                ),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 16),
              label: const Text('Delete'),
            ),
          ],
        ),
      ],
    );
  }
}

class _LogEntryCard extends StatelessWidget {
  const _LogEntryCard({
    required this.log,
    required this.timestampLabel,
    required this.categoryLabel,
  });

  final ActivityLog log;
  final String timestampLabel;
  final String categoryLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isAudit = log.category == ActivityCategory.audit;
    final badgeColor = isAudit ? AppTheme.dangerRed : AppTheme.accentTeal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    categoryLabel,
                    style: textTheme.labelSmall?.copyWith(
                      color: badgeColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    timestampLabel,
                    textAlign: TextAlign.end,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppTheme.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              log.action,
              style: textTheme.titleSmall?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (log.details.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                log.details,
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.inkPrimary,
                ),
              ),
            ],
            if (log.reason.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Why: ${log.reason}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.inkSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyLogsState extends StatelessWidget {
  const _EmptyLogsState({
    required this.hasAnyLogs,
    required this.onClearFilters,
  });

  final bool hasAnyLogs;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasAnyLogs ? Icons.filter_alt_off_rounded : Icons.history_rounded,
              size: 44,
              color: AppTheme.inkSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              hasAnyLogs
                  ? 'No logs match the selected filters'
                  : 'No activity logs yet',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasAnyLogs
                  ? 'Try expanding or clearing the date, time, or category filter.'
                  : 'Scans, searches, selections, sales, and reversals are logged automatically offline.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppTheme.inkSecondary),
            ),
            if (hasAnyLogs) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('empty_filtered_logs_clear_button'),
                onPressed: onClearFilters,
                icon: const Icon(Icons.clear_all_rounded, size: 18),
                label: const Text('Clear Filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
