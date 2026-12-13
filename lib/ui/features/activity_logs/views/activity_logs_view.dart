import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/services/export_service.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/activity_logs_view_model.dart';
import 'widgets/delete_activity_logs_dialog.dart';

/// Offline Activity Logs screen with clean card-based audit entries, date/time
/// and category filters, quick PDF/TXT/Excel export + delete toolbar, and a
/// docked bottom search bar.
class ActivityLogsView extends StatefulWidget {
  /// Creates an [ActivityLogsView].
  const ActivityLogsView({super.key, required this.viewModel});

  final ActivityLogsViewModel viewModel;

  @override
  State<ActivityLogsView> createState() => _ActivityLogsViewState();
}

class _ActivityLogsViewState extends State<ActivityLogsView> {
  static const Color _bgSurface = Color(0xFFF4F7FB);
  static const Color _primaryBlue = Color(0xFF0F52D6);
  static const Color _inkDark = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF475569);
  static const Color _borderSoft = Color(0xFFE2E8F0);

  late final TextEditingController _searchController;
  bool _showFilters = true;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.viewModel.searchQuery,
    );
    widget.viewModel.loadLogs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _export(ExportFormat format) async {
    final result = await widget.viewModel.exportLogs(format);
    if (!mounted || result == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          content: Text('Exported ${result.fileName}'),
        ),
      );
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
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Deleted $deletedCount ${deletedCount == 1 ? 'log' : 'logs'} and recorded deletion in Activity Logs',
          ),
        ),
      );
  }

  void _clearSearch() {
    _searchController.clear();
    widget.viewModel.setSearchQuery('');
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _clearAllFilters() {
    _searchController.clear();
    widget.viewModel.clearAllFilters();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final vm = widget.viewModel;
          final logs = vm.visibleLogs;

          return PopScope(
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) {
                ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
              }
            },
            child: GestureDetector(
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              child: Scaffold(
                backgroundColor: _bgSurface,
                body: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        children: [
                          _LogsHeaderBar(
                            countLabel: vm.formattedLogCount,
                            entryCount: logs.length,
                            onBack: () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    2,
                                    16,
                                    8,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _ExportQuickBar(
                                        isExporting: vm.isExporting,
                                        isDeleting: vm.isDeleting,
                                        hasVisibleLogs: logs.isNotEmpty,
                                        hasAnyLogs: vm.allLogs.isNotEmpty,
                                        onExport: _export,
                                        onDelete: _openDeleteDialog,
                                      ),
                                      if (_showFilters) ...[
                                        const SizedBox(height: 10),
                                        _DateTimeFilterCard(
                                          fromDate: vm.fromDate,
                                          toDate: vm.toDate,
                                          fromTime: vm.fromTime,
                                          toTime: vm.toTime,
                                          isTodaySelected: vm.isTodaySelected,
                                          hasDateTimeFilters:
                                              vm.hasDateTimeFilters,
                                          onToggleToday: vm.toggleTodayFilter,
                                          onPickFromDate: _pickFromDate,
                                          onPickToDate: _pickToDate,
                                          onPickFromTime: _pickFromTime,
                                          onPickToTime: _pickToTime,
                                          onClearDateTime:
                                              vm.clearDateTimeFilters,
                                        ),
                                        const SizedBox(height: 10),
                                        _CategoryFilterStrip(
                                          selectedCategory: vm.selectedCategory,
                                          onSelected: vm.setCategoryFilter,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: vm.isLoading
                                      ? const StoreLoadingState(
                                          message: 'Loading activity logs...',
                                          subtitle:
                                              'Reading offline audit history',
                                        )
                                      : logs.isEmpty
                                      ? _EmptyLogsState(
                                          hasAnyLogs: vm.allLogs.isNotEmpty,
                                          onClearFilters: _clearAllFilters,
                                        )
                                      : ListView.separated(
                                          key: const Key('activity_logs_list'),
                                          keyboardDismissBehavior:
                                              ScrollViewKeyboardDismissBehavior
                                                  .onDrag,
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            4,
                                            16,
                                            16,
                                          ),
                                          itemCount: logs.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(height: 10),
                                          itemBuilder: (context, index) =>
                                              _LogEntryCard(
                                                log: logs[index],
                                                timestampLabel: vm
                                                    .formatTimestamp(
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
                        ],
                      ),
                    ),
                  ),
                ),
                bottomNavigationBar: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: _BottomSearchDock(
                    controller: _searchController,
                    hasActiveFilters: vm.hasActiveFilters,
                    filtersVisible: _showFilters,
                    onSearchChanged: vm.setSearchQuery,
                    onClearSearch: _clearSearch,
                    onToggleFilters: () =>
                        setState(() => _showFilters = !_showFilters),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LogsHeaderBar extends StatelessWidget {
  const _LogsHeaderBar({
    required this.countLabel,
    required this.entryCount,
    required this.onBack,
  });

  final String countLabel;
  final int entryCount;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final entryWord = entryCount == 1 ? 'Entry' : 'Entries';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(
              side: BorderSide(color: _ActivityLogsViewState._borderSoft),
            ),
            elevation: 1,
            shadowColor: Colors.black.withValues(alpha: 0.08),
            child: IconButton(
              key: const Key('activity_logs_back_button'),
              onPressed: onBack,
              tooltip: 'Back',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: _ActivityLogsViewState._inkDark,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Activity Logs',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  color: _ActivityLogsViewState._inkDark,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _ActivityLogsViewState._borderSoft),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: _ActivityLogsViewState._primaryBlue,
                ),
                const SizedBox(width: 6),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: countLabel,
                        style: textTheme.labelLarge?.copyWith(
                          color: _ActivityLogsViewState._inkDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: ' $entryWord',
                        style: textTheme.labelMedium?.copyWith(
                          color: _ActivityLogsViewState._inkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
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

class _ExportQuickBar extends StatelessWidget {
  const _ExportQuickBar({
    required this.isExporting,
    required this.isDeleting,
    required this.hasVisibleLogs,
    required this.hasAnyLogs,
    required this.onExport,
    required this.onDelete,
  });

  final bool isExporting;
  final bool isDeleting;
  final bool hasVisibleLogs;
  final bool hasAnyLogs;
  final Future<void> Function(ExportFormat format) onExport;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 20;

    final pdfButton = _ActionToolbarButton(
      buttonKey: const Key('quick_export_pdf_button'),
      label: 'PDF',
      icon: Icons.picture_as_pdf_rounded,
      iconColor: const Color(0xFF1D63D8),
      onTap: (!isExporting && hasVisibleLogs)
          ? () => onExport(ExportFormat.pdf)
          : null,
    );
    final txtButton = _ActionToolbarButton(
      buttonKey: const Key('quick_export_txt_button'),
      label: 'TXT',
      icon: Icons.description_rounded,
      iconColor: const Color(0xFF7C3AED),
      onTap: (!isExporting && hasVisibleLogs)
          ? () => onExport(ExportFormat.txt)
          : null,
    );
    final excelButton = _ActionToolbarButton(
      buttonKey: const Key('quick_export_excel_button'),
      label: 'Excel',
      icon: Icons.table_chart_rounded,
      iconColor: const Color(0xFF059669),
      onTap: (!isExporting && hasVisibleLogs)
          ? () => onExport(ExportFormat.excel)
          : null,
    );
    final deleteButton = _ActionToolbarButton(
      buttonKey: const Key('activity_logs_delete_button'),
      label: 'Delete',
      icon: Icons.delete_rounded,
      iconColor: const Color(0xFFB91C1C),
      textColor: const Color(0xFFB91C1C),
      fillColor: const Color(0xFFFEF2F2),
      borderColor: const Color(0xFFFECACA),
      onTap: (!isDeleting && hasAnyLogs) ? onDelete : null,
    );

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ActivityLogsViewState._borderSoft),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (isLargeText || constraints.maxWidth < 330) {
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [pdfButton, txtButton, excelButton, deleteButton],
            );
          }
          return Row(
            children: [
              Expanded(child: pdfButton),
              const SizedBox(width: 6),
              Expanded(child: txtButton),
              const SizedBox(width: 6),
              Expanded(child: excelButton),
              const SizedBox(width: 6),
              Expanded(child: deleteButton),
            ],
          );
        },
      ),
    );
  }
}

class _ActionToolbarButton extends StatelessWidget {
  const _ActionToolbarButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.textColor = _ActivityLogsViewState._inkDark,
    this.fillColor = const Color(0xFFF8FAFC),
    this.borderColor = _ActivityLogsViewState._borderSoft,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color textColor;
  final Color fillColor;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: enabled ? fillColor : const Color(0xFFF1F5F9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: enabled ? borderColor : _ActivityLogsViewState._borderSoft,
        ),
      ),
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: enabled ? iconColor : const Color(0xFF94A3B8),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: enabled ? textColor : const Color(0xFF64748B),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateTimeFilterCard extends StatelessWidget {
  const _DateTimeFilterCard({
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ActivityLogsViewState._borderSoft),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterPillButton(
              buttonKey: const Key('logs_filter_today_chip'),
              label: 'Today',
              isActive: isTodaySelected,
              onTap: onToggleToday,
            ),
            const SizedBox(width: 6),
            _FilterPillButton(
              buttonKey: const Key('logs_filter_from_date_button'),
              icon: Icons.calendar_today_outlined,
              label: fromDate == null
                  ? 'From Date'
                  : 'From: ${ActivityLogsViewModel.formatDate(fromDate!)}',
              isActive: fromDate != null,
              onTap: onPickFromDate,
            ),
            const SizedBox(width: 6),
            _FilterPillButton(
              buttonKey: const Key('logs_filter_to_date_button'),
              icon: Icons.calendar_today_outlined,
              label: toDate == null
                  ? 'To Date'
                  : 'To: ${ActivityLogsViewModel.formatDate(toDate!)}',
              isActive: toDate != null,
              onTap: onPickToDate,
            ),
            const SizedBox(width: 6),
            _FilterPillButton(
              buttonKey: const Key('logs_filter_from_time_button'),
              icon: Icons.access_time_rounded,
              label: fromTime == null
                  ? 'From Time'
                  : 'From: ${ActivityLogsViewModel.formatTime(fromTime!)}',
              isActive: fromTime != null,
              onTap: onPickFromTime,
            ),
            const SizedBox(width: 6),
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
              const SizedBox(width: 6),
              TextButton.icon(
                key: const Key('logs_filter_clear_button'),
                onPressed: onClearDateTime,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB91C1C),
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                label: const Text(
                  'Clear',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterPillButton extends StatelessWidget {
  const _FilterPillButton({
    required this.buttonKey,
    this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData? icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBg = _ActivityLogsViewState._primaryBlue.withValues(
      alpha: 0.09,
    );
    final fg = isActive
        ? _ActivityLogsViewState._primaryBlue
        : _ActivityLogsViewState._inkDark;

    return OutlinedButton(
      key: buttonKey,
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: isActive ? activeBg : Colors.white,
        foregroundColor: fg,
        side: BorderSide(
          color: isActive
              ? _ActivityLogsViewState._primaryBlue
              : _ActivityLogsViewState._borderSoft,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 16,
              color: isActive
                  ? _ActivityLogsViewState._primaryBlue
                  : _ActivityLogsViewState._inkMuted,
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterStrip extends StatelessWidget {
  const _CategoryFilterStrip({
    required this.selectedCategory,
    required this.onSelected,
  });

  final ActivityCategory? selectedCategory;
  final ValueChanged<ActivityCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildCategoryChip(
            label: 'All',
            selected: selectedCategory == null,
            onTap: () => onSelected(null),
          ),
          const SizedBox(width: 8),
          for (final category in ActivityCategory.values) ...[
            _buildCategoryChip(
              label: ActivityLogsViewModel.categoryLabel(category),
              selected: selectedCategory == category,
              onTap: () => onSelected(category),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : _ActivityLogsViewState._inkDark,
          fontWeight: FontWeight.w700,
        ),
      ),
      selected: selected,
      showCheckmark: selected,
      checkmarkColor: Colors.white,
      selectedColor: _ActivityLogsViewState._primaryBlue,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      side: BorderSide(
        color: selected
            ? _ActivityLogsViewState._primaryBlue
            : _ActivityLogsViewState._borderSoft,
      ),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: (_) => onTap(),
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

  static ({IconData icon, Color fg, Color bg}) _styleFor(
    ActivityCategory category,
  ) {
    switch (category) {
      case ActivityCategory.navigation:
        return (
          icon: Icons.explore_rounded,
          fg: const Color(0xFF0D47C5),
          bg: const Color(0xFFEAF1FF),
        );
      case ActivityCategory.sale:
        return (
          icon: Icons.shopping_bag_rounded,
          fg: const Color(0xFF047857),
          bg: const Color(0xFFE6F7EF),
        );
      case ActivityCategory.selection:
        return (
          icon: Icons.check_box_outlined,
          fg: const Color(0xFF6D28D9),
          bg: const Color(0xFFF3EBFF),
        );
      case ActivityCategory.reversal:
        return (
          icon: Icons.undo_rounded,
          fg: const Color(0xFFB91C1C),
          bg: const Color(0xFFFEECEE),
        );
      case ActivityCategory.scan:
        return (
          icon: Icons.qr_code_scanner_rounded,
          fg: const Color(0xFF0369A1),
          bg: const Color(0xFFE0F2FE),
        );
      case ActivityCategory.search:
        return (
          icon: Icons.search_rounded,
          fg: const Color(0xFF92400E),
          bg: const Color(0xFFFEF3C7),
        );
      case ActivityCategory.catalog:
        return (
          icon: Icons.menu_book_rounded,
          fg: const Color(0xFF3730A3),
          bg: const Color(0xFFE0E7FF),
        );
      case ActivityCategory.category:
        return (
          icon: Icons.category_rounded,
          fg: const Color(0xFF0F766E),
          bg: const Color(0xFFCCFBF1),
        );
      case ActivityCategory.export:
        return (
          icon: Icons.download_rounded,
          fg: const Color(0xFF075985),
          bg: const Color(0xFFE0F2FE),
        );
      case ActivityCategory.camera:
        return (
          icon: Icons.camera_alt_rounded,
          fg: const Color(0xFF334155),
          bg: const Color(0xFFF1F5F9),
        );
      case ActivityCategory.profile:
        return (
          icon: Icons.person_rounded,
          fg: const Color(0xFF4338CA),
          bg: const Color(0xFFEEF2FF),
        );
      case ActivityCategory.audit:
        return (
          icon: Icons.gpp_good_rounded,
          fg: const Color(0xFFBE123C),
          bg: const Color(0xFFFFE4E6),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final visual = _styleFor(log.category);
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: visual.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        categoryLabel,
        style: textTheme.labelSmall?.copyWith(
          color: visual.fg,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    final stamp = Text(
      timestampLabel,
      style: textTheme.labelSmall?.copyWith(
        color: _ActivityLogsViewState._inkMuted,
        fontWeight: FontWeight.w600,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EEF5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: visual.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(visual.icon, color: visual.fg, size: 22),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLargeText) ...[
                  badge,
                  const SizedBox(height: 4),
                  stamp,
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      badge,
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          timestampLabel,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: _ActivityLogsViewState._inkMuted,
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
                    color: _ActivityLogsViewState._inkDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (log.details.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    log.details,
                    style: textTheme.bodySmall?.copyWith(
                      color: _ActivityLogsViewState._inkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (log.reason.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: _ActivityLogsViewState._primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Why: ',
                                style: textTheme.bodySmall?.copyWith(
                                  color: _ActivityLogsViewState._primaryBlue,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextSpan(
                                text: log.reason,
                                style: textTheme.bodySmall?.copyWith(
                                  color: _ActivityLogsViewState._inkDark,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomSearchDock extends StatelessWidget {
  const _BottomSearchDock({
    required this.controller,
    required this.hasActiveFilters,
    required this.filtersVisible,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onToggleFilters,
  });

  final TextEditingController controller;
  final bool hasActiveFilters;
  final bool filtersVisible;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onToggleFilters;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE6ECF3))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 828),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: Color(0xFF64748B),
                            size: 21,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              key: const Key('activity_logs_search_input'),
                              controller: controller,
                              onChanged: onSearchChanged,
                              textInputAction: TextInputAction.search,
                              decoration: const InputDecoration(
                                hintText: 'Search in logs...',
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          if (controller.text.isNotEmpty)
                            Semantics(
                              label: 'Clear log search',
                              button: true,
                              child: IconButton(
                                key: const Key(
                                  'activity_logs_clear_search_button',
                                ),
                                onPressed: onClearSearch,
                                tooltip: 'Clear log search',
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 20,
                                  color: _ActivityLogsViewState._inkMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Material(
                        color: filtersVisible
                            ? const Color(0xFFEAF1FF)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        child: IconButton(
                          key: const Key('activity_logs_filter_toggle_button'),
                          onPressed: onToggleFilters,
                          tooltip: filtersVisible
                              ? 'Hide log filters'
                              : 'Show log filters',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.tune_rounded,
                            color: filtersVisible
                                ? _ActivityLogsViewState._primaryBlue
                                : _ActivityLogsViewState._inkDark,
                          ),
                        ),
                      ),
                      if (hasActiveFilters)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IgnorePointer(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: _ActivityLogsViewState._primaryBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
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
              color: _ActivityLogsViewState._inkMuted.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 12),
            Text(
              hasAnyLogs
                  ? 'No logs match the selected filters'
                  : 'No activity logs yet',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: _ActivityLogsViewState._inkDark,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasAnyLogs
                  ? 'Try expanding or clearing the search, date, time, or category filter.'
                  : 'Scans, searches, selections, sales, and reversals are logged automatically offline.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: _ActivityLogsViewState._inkMuted),
            ),
            if (hasAnyLogs) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('empty_filtered_logs_clear_button'),
                onPressed: onClearFilters,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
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
