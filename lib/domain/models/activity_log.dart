/// Functional category of a recorded offline user activity log.
enum ActivityCategory {
  navigation,
  scan,
  search,
  selection,
  sale,
  reversal,
  catalog,
  category,
  profile,
  export,
  camera,
  audit,
}

/// Immutable offline activity log capturing what happened, when, and why.
class ActivityLog {
  /// Creates an [ActivityLog].
  const ActivityLog({
    required this.id,
    required this.category,
    required this.action,
    required this.details,
    required this.reason,
    required this.timestamp,
  });

  /// Parses an [ActivityLog] from persisted JSON.
  factory ActivityLog.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['category'] as String? ?? 'navigation';
    final category = ActivityCategory.values.firstWhere(
      (c) => c.name == rawCategory,
      orElse: () => ActivityCategory.navigation,
    );

    return ActivityLog(
      id: json['id'] as String? ?? '',
      category: category,
      action: json['action'] as String? ?? '',
      details: json['details'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  final String id;
  final ActivityCategory category;

  /// What action was performed (e.g., `'Marked book sold'`).
  final String action;

  /// Affected item or state (e.g., `'The Housemaid (No. 1) • Qty 1'`).
  final String details;

  /// Why the action was performed (e.g., `'User confirmed sale from Stock tab'`).
  final String reason;

  /// Exact local timestamp when the action occurred.
  final DateTime timestamp;

  /// Serializes this entry to JSON for local storage.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'category': category.name,
      'action': action,
      'details': details,
      'reason': reason,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}
