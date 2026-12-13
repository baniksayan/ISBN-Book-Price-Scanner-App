import '../../domain/models/activity_log.dart';
import '../services/activity_log_service.dart';

/// Repository managing offline user activity logs with chronological ordering.
class ActivityLogRepository {
  /// Creates an [ActivityLogRepository] backed by [logService].
  ActivityLogRepository({required this._logService});

  final ActivityLogService _logService;
  int _sequence = 0;

  /// Fetches all persisted logs (newest first).
  Future<List<ActivityLog>> getAllLogs() => _logService.fetchAllLogs();

  /// Records a structured offline activity log entry.
  Future<ActivityLog> record({
    required ActivityCategory category,
    required String action,
    required String details,
    required String reason,
    DateTime? timestamp,
  }) async {
    final now = timestamp ?? DateTime.now();
    final entry = ActivityLog(
      id: '${now.microsecondsSinceEpoch}_${_sequence++}',
      category: category,
      action: action,
      details: details,
      reason: reason,
      timestamp: now,
    );
    await _logService.appendLog(entry);
    return entry;
  }

  /// Deletes persisted logs in [logIds] and records an audit entry for the deletion.
  Future<int> deleteLogsWithAudit({
    required Set<String> logIds,
    required String scopeDescription,
    DateTime? timestamp,
  }) async {
    if (logIds.isEmpty) return 0;
    final deletedCount = await _logService.deleteLogsByIds(logIds);
    if (deletedCount > 0) {
      await record(
        category: ActivityCategory.audit,
        action:
            'Deleted $deletedCount activity ${deletedCount == 1 ? 'log' : 'logs'}',
        details: 'Scope: $scopeDescription',
        reason: 'User confirmed permanent deletion of activity logs',
        timestamp: timestamp,
      );
    }
    return deletedCount;
  }
}
