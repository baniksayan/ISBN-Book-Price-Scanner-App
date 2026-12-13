import 'package:flutter/material.dart';

import '../../../../data/repositories/activity_log_repository.dart';
import '../../../../data/services/export_service.dart';
import '../../../../domain/models/activity_log.dart';
import '../../../core/formatters/indian_number_formatter.dart';

/// Immutable filter criteria supporting date range, time-of-day window, and category.
@immutable
class ActivityLogFilter {
  /// Creates an [ActivityLogFilter].
  const ActivityLogFilter({
    this.fromDate,
    this.toDate,
    this.fromTime,
    this.toTime,
    this.category,
  });

  final DateTime? fromDate;
  final DateTime? toDate;
  final TimeOfDay? fromTime;
  final TimeOfDay? toTime;
  final ActivityCategory? category;

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  bool get hasDateFilter => fromDate != null || toDate != null;
  bool get hasTimeFilter => fromTime != null || toTime != null;
  bool get hasDateTimeFilter => hasDateFilter || hasTimeFilter;
  bool get hasAnyFilter => hasDateTimeFilter || category != null;

  /// Returns `true` when [log] satisfies every active criterion.
  bool matches(ActivityLog log) {
    if (category != null && log.category != category) {
      return false;
    }

    final logDay = dateOnly(log.timestamp);
    if (fromDate != null && logDay.isBefore(dateOnly(fromDate!))) {
      return false;
    }
    if (toDate != null && logDay.isAfter(dateOnly(toDate!))) {
      return false;
    }

    final logMinutes = log.timestamp.hour * 60 + log.timestamp.minute;
    final startMinutes = fromTime == null
        ? null
        : fromTime!.hour * 60 + fromTime!.minute;
    final endMinutes = toTime == null
        ? null
        : toTime!.hour * 60 + toTime!.minute;

    if (startMinutes != null && endMinutes != null) {
      if (startMinutes <= endMinutes) {
        if (logMinutes < startMinutes || logMinutes > endMinutes) {
          return false;
        }
      } else {
        // Overnight window (e.g. 22:00 to 02:00).
        if (logMinutes < startMinutes && logMinutes > endMinutes) {
          return false;
        }
      }
    } else if (startMinutes != null && logMinutes < startMinutes) {
      return false;
    } else if (endMinutes != null && logMinutes > endMinutes) {
      return false;
    }

    return true;
  }

  /// Returns a copy of this filter with requested fields replaced or cleared.
  ActivityLogFilter copyWith({
    DateTime? fromDate,
    DateTime? toDate,
    TimeOfDay? fromTime,
    TimeOfDay? toTime,
    ActivityCategory? category,
    bool clearFromDate = false,
    bool clearToDate = false,
    bool clearFromTime = false,
    bool clearToTime = false,
    bool clearCategory = false,
  }) {
    return ActivityLogFilter(
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
      fromTime: clearFromTime ? null : (fromTime ?? this.fromTime),
      toTime: clearToTime ? null : (toTime ?? this.toTime),
      category: clearCategory ? null : (category ?? this.category),
    );
  }

  /// Human-readable description of the active filter scope.
  String describeScope({
    required String Function(DateTime) formatDate,
    required String Function(TimeOfDay) formatTime,
    required String Function(ActivityCategory) categoryLabel,
  }) {
    final String datePart;
    if (fromDate == null && toDate == null) {
      datePart = 'All Dates';
    } else if (fromDate != null &&
        toDate != null &&
        dateOnly(fromDate!) == dateOnly(toDate!)) {
      datePart = formatDate(fromDate!);
    } else if (fromDate != null && toDate != null) {
      datePart = '${formatDate(fromDate!)} - ${formatDate(toDate!)}';
    } else if (fromDate != null) {
      datePart = 'From ${formatDate(fromDate!)}';
    } else {
      datePart = 'Up to ${formatDate(toDate!)}';
    }

    final String timePart;
    if (fromTime == null && toTime == null) {
      timePart = 'All Times';
    } else if (fromTime != null && toTime != null) {
      timePart = '${formatTime(fromTime!)} - ${formatTime(toTime!)}';
    } else if (fromTime != null) {
      timePart = 'From ${formatTime(fromTime!)}';
    } else {
      timePart = 'Until ${formatTime(toTime!)}';
    }

    final catPart = category == null
        ? 'All Categories'
        : categoryLabel(category!);

    return '$datePart • $timePart • $catPart';
  }

  @override
  bool operator ==(Object other) {
    return other is ActivityLogFilter &&
        _sameDate(fromDate, other.fromDate) &&
        _sameDate(toDate, other.toDate) &&
        fromTime == other.fromTime &&
        toTime == other.toTime &&
        category == other.category;
  }

  @override
  int get hashCode => Object.hash(
    fromDate == null ? null : dateOnly(fromDate!),
    toDate == null ? null : dateOnly(toDate!),
    fromTime,
    toTime,
    category,
  );

  static bool _sameDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return dateOnly(a) == dateOnly(b);
  }
}

/// ViewModel managing offline Activity Logs viewing, date/time filtering,
/// offline exports, and audited log deletion.
class ActivityLogsViewModel extends ChangeNotifier {
  /// Creates an [ActivityLogsViewModel].
  ActivityLogsViewModel({
    required this._repository,
    ExportService? exportService,
    DateTime Function()? nowProvider,
  }) : _exportService = exportService ?? LocalExportService(),
       _nowProvider = nowProvider ?? DateTime.now;

  final ActivityLogRepository _repository;
  final ExportService _exportService;
  final DateTime Function() _nowProvider;

  List<ActivityLog> _allLogs = const [];
  ActivityLogFilter _filter = const ActivityLogFilter();
  String _searchQuery = '';
  bool _isLoading = false;
  bool _isExporting = false;
  bool _isDeleting = false;

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// All persisted activity logs (newest first).
  List<ActivityLog> get allLogs => List.unmodifiable(_allLogs);

  /// Current active filter criteria.
  ActivityLogFilter get filter => _filter;

  /// Current free-text search query inside logs.
  String get searchQuery => _searchQuery;

  /// Logs filtered by active category, date range, time window, and search text.
  List<ActivityLog> get visibleLogs {
    final trimmedQuery = _searchQuery.trim().toLowerCase();
    if (!_filter.hasAnyFilter && trimmedQuery.isEmpty) {
      return List.unmodifiable(_allLogs);
    }
    return _allLogs
        .where((log) {
          if (!_filter.matches(log)) return false;
          if (trimmedQuery.isEmpty) return true;
          return log.action.toLowerCase().contains(trimmedQuery) ||
              log.details.toLowerCase().contains(trimmedQuery) ||
              log.reason.toLowerCase().contains(trimmedQuery) ||
              categoryLabel(log.category).toLowerCase().contains(trimmedQuery);
        })
        .toList(growable: false);
  }

  /// Active category filter (`null` = all categories).
  ActivityCategory? get selectedCategory => _filter.category;

  DateTime? get fromDate => _filter.fromDate;
  DateTime? get toDate => _filter.toDate;
  TimeOfDay? get fromTime => _filter.fromTime;
  TimeOfDay? get toTime => _filter.toTime;

  bool get hasActiveFilters =>
      _filter.hasAnyFilter || _searchQuery.trim().isNotEmpty;
  bool get hasDateTimeFilters => _filter.hasDateTimeFilter;

  bool get isTodaySelected {
    if (_filter.fromDate == null || _filter.toDate == null) return false;
    final today = ActivityLogFilter.dateOnly(_nowProvider());
    return ActivityLogFilter.dateOnly(_filter.fromDate!) == today &&
        ActivityLogFilter.dateOnly(_filter.toDate!) == today;
  }

  bool get isLoading => _isLoading;
  bool get isExporting => _isExporting;
  bool get isDeleting => _isDeleting;

  String get formattedLogCount =>
      IndianNumberFormatter.formatInt(visibleLogs.length);

  String get filterSummaryLabel => _filter.describeScope(
    formatDate: formatDate,
    formatTime: formatTime,
    categoryLabel: categoryLabel,
  );

  /// Returns how many currently loaded logs match [criteria].
  int countMatching(ActivityLogFilter criteria) {
    return _allLogs.where(criteria.matches).length;
  }

  /// Loads all locally saved logs.
  Future<void> loadLogs() async {
    _isLoading = true;
    notifyListeners();

    try {
      _allLogs = await _repository.getAllLogs();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Filters logs live by free-text [query] across action, details, reason, and category.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Sets the category filter (`null` shows all).
  void setCategoryFilter(ActivityCategory? category) {
    _filter = category == null
        ? _filter.copyWith(clearCategory: true)
        : _filter.copyWith(category: category);
    notifyListeners();
  }

  /// Sets the inclusive start date filter and aligns `toDate` if earlier.
  void setFromDate(DateTime? date) {
    if (date == null) {
      _filter = _filter.copyWith(clearFromDate: true);
    } else {
      final normalized = ActivityLogFilter.dateOnly(date);
      final currentTo = _filter.toDate;
      final alignedTo =
          currentTo != null &&
              ActivityLogFilter.dateOnly(currentTo).isBefore(normalized)
          ? normalized
          : currentTo;
      _filter = _filter.copyWith(fromDate: normalized, toDate: alignedTo);
    }
    notifyListeners();
  }

  /// Sets the inclusive end date filter and aligns `fromDate` if later.
  void setToDate(DateTime? date) {
    if (date == null) {
      _filter = _filter.copyWith(clearToDate: true);
    } else {
      final normalized = ActivityLogFilter.dateOnly(date);
      final currentFrom = _filter.fromDate;
      final alignedFrom =
          currentFrom != null &&
              ActivityLogFilter.dateOnly(currentFrom).isAfter(normalized)
          ? normalized
          : currentFrom;
      _filter = _filter.copyWith(fromDate: alignedFrom, toDate: normalized);
    }
    notifyListeners();
  }

  /// Toggles filtering for today's calendar date.
  void toggleTodayFilter() {
    if (isTodaySelected) {
      _filter = _filter.copyWith(clearFromDate: true, clearToDate: true);
    } else {
      final today = ActivityLogFilter.dateOnly(_nowProvider());
      _filter = _filter.copyWith(fromDate: today, toDate: today);
    }
    notifyListeners();
  }

  /// Sets the inclusive start time-of-day filter.
  void setFromTime(TimeOfDay? time) {
    _filter = time == null
        ? _filter.copyWith(clearFromTime: true)
        : _filter.copyWith(fromTime: time);
    notifyListeners();
  }

  /// Sets the inclusive end time-of-day filter.
  void setToTime(TimeOfDay? time) {
    _filter = time == null
        ? _filter.copyWith(clearToTime: true)
        : _filter.copyWith(toTime: time);
    notifyListeners();
  }

  /// Clears only the date and time range filters, keeping category filter intact.
  void clearDateTimeFilters() {
    _filter = _filter.copyWith(
      clearFromDate: true,
      clearToDate: true,
      clearFromTime: true,
      clearToTime: true,
    );
    notifyListeners();
  }

  /// Clears all active date, time, category, and search filters.
  void clearAllFilters() {
    _filter = const ActivityLogFilter();
    _searchQuery = '';
    notifyListeners();
  }

  /// Exports currently visible (filtered) logs to PDF, TXT, or Excel `.xlsx` offline.
  Future<ExportResult?> exportLogs(ExportFormat format) async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();

    try {
      final logsToExport = visibleLogs;
      final scope = _filter.hasAnyFilter ? filterSummaryLabel : null;
      final result = await _exportService.exportActivityLogs(
        logsToExport,
        format: format,
        filterSummary: scope,
      );
      await _repository.record(
        category: ActivityCategory.export,
        action: 'Exported activity logs (${format.name.toUpperCase()})',
        details: scope == null
            ? '${logsToExport.length} entries -> ${result.fileName}'
            : '${logsToExport.length} entries ($scope) -> ${result.fileName}',
        reason: 'User exported offline audit logs from Activity Logs screen',
      );
      _allLogs = await _repository.getAllLogs();
      return result;
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  /// Permanently deletes all logs matching [criteria] and records the deletion
  /// event itself in the offline Activity Logs.
  Future<int> deleteLogs(ActivityLogFilter criteria) async {
    if (_isDeleting) return 0;
    final matchingIds = _allLogs
        .where(criteria.matches)
        .map((log) => log.id)
        .toSet();
    if (matchingIds.isEmpty) return 0;

    _isDeleting = true;
    notifyListeners();

    try {
      final scope = criteria.describeScope(
        formatDate: formatDate,
        formatTime: formatTime,
        categoryLabel: categoryLabel,
      );
      final deletedCount = await _repository.deleteLogsWithAudit(
        logIds: matchingIds,
        scopeDescription: scope,
      );
      _allLogs = await _repository.getAllLogs();
      return deletedCount;
    } finally {
      _isDeleting = false;
      notifyListeners();
    }
  }

  /// Formats a date cleanly as `DD MMM YYYY`.
  static String formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    return '$d ${_months[dt.month - 1]} ${dt.year}';
  }

  /// Formats a [TimeOfDay] in 24-hour `HH:MM` notation for compact clarity.
  static String formatTime(TimeOfDay time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Formats a timestamp cleanly as `DD MMM YYYY • HH:MM`.
  String formatTimestamp(DateTime dt) {
    return '${formatDate(dt)} • ${formatTime(TimeOfDay.fromDateTime(dt))}';
  }

  /// Human-readable category label shared across filter chips, scopes, and cards.
  static String categoryLabel(ActivityCategory category) {
    switch (category) {
      case ActivityCategory.navigation:
        return 'Navigation';
      case ActivityCategory.scan:
        return 'Scan';
      case ActivityCategory.search:
        return 'Search';
      case ActivityCategory.selection:
        return 'Selection';
      case ActivityCategory.sale:
        return 'Sale';
      case ActivityCategory.reversal:
        return 'Reversal';
      case ActivityCategory.catalog:
        return 'Catalog';
      case ActivityCategory.category:
        return 'Categories';
      case ActivityCategory.profile:
        return 'Profile';
      case ActivityCategory.export:
        return 'Export';
      case ActivityCategory.camera:
        return 'Camera';
      case ActivityCategory.audit:
        return 'Audit';
    }
  }
}
