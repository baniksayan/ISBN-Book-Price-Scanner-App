import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/models/activity_log.dart';

/// Contract for persisting offline user activity logs until app uninstall.
abstract interface class ActivityLogService {
  /// Returns all persisted [ActivityLog] entries (newest first).
  Future<List<ActivityLog>> fetchAllLogs();

  /// Appends a single [log] entry persistently.
  Future<void> appendLog(ActivityLog log);

  /// Deletes persisted logs whose IDs are in [logIds] and returns removed count.
  Future<int> deleteLogsByIds(Set<String> logIds);
}

/// File-backed [ActivityLogService] storing JSON-lines inside app support storage.
class FileActivityLogService implements ActivityLogService {
  /// Creates a [FileActivityLogService].
  FileActivityLogService({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String _fileName = 'activity_logs.jsonl';

  final Future<Directory> Function() _directoryProvider;
  Future<void> _writeQueue = Future<void>.value();

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  @override
  Future<List<ActivityLog>> fetchAllLogs() async {
    await _writeQueue;
    final file = await _resolveFile();
    if (!await file.exists()) return const [];

    final lines = await file.readAsLines();
    final logs = <ActivityLog>[];
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          logs.add(ActivityLog.fromJson(decoded));
        }
      } catch (_) {
        // Ignore malformed partial line if an interrupted write ever occurred.
      }
    }
    return logs.reversed.toList(growable: false);
  }

  @override
  Future<void> appendLog(ActivityLog log) {
    _writeQueue = _writeQueue
        .then((_) async {
          final file = await _resolveFile();
          await file.writeAsString(
            '${jsonEncode(log.toJson())}\n',
            mode: FileMode.append,
            flush: true,
          );
        })
        .catchError((_) {});
    return _writeQueue;
  }

  @override
  Future<int> deleteLogsByIds(Set<String> logIds) {
    if (logIds.isEmpty) return Future<int>.value(0);
    var removedCount = 0;
    _writeQueue = _writeQueue
        .then((_) async {
          final file = await _resolveFile();
          if (!await file.exists()) return;

          final lines = await file.readAsLines();
          final retainedLines = <String>[];
          for (final line in lines) {
            final trimmed = line.trim();
            if (trimmed.isEmpty) continue;
            try {
              final decoded = jsonDecode(trimmed);
              if (decoded is Map<String, dynamic>) {
                final id = decoded['id'] as String? ?? '';
                if (logIds.contains(id)) {
                  removedCount++;
                  continue;
                }
                retainedLines.add(trimmed);
              }
            } catch (_) {
              // Drop malformed partial lines during cleanup rewrite.
            }
          }

          if (removedCount == 0) return;

          final content = retainedLines.isEmpty
              ? ''
              : '${retainedLines.join('\n')}\n';
          final tempFile = File('${file.path}.tmp');
          await tempFile.writeAsString(content, flush: true);
          await tempFile.rename(file.path);
        })
        .catchError((_) {});
    return _writeQueue.then((_) => removedCount);
  }
}

/// In-memory [ActivityLogService] for unit and widget tests.
class InMemoryActivityLogService implements ActivityLogService {
  /// Creates an [InMemoryActivityLogService].
  InMemoryActivityLogService({List<ActivityLog>? initialLogs})
    : _logs = List.of(initialLogs ?? const []);

  final List<ActivityLog> _logs;

  @override
  Future<List<ActivityLog>> fetchAllLogs() async {
    return List.unmodifiable(_logs.reversed);
  }

  @override
  Future<void> appendLog(ActivityLog log) async {
    _logs.add(log);
  }

  @override
  Future<int> deleteLogsByIds(Set<String> logIds) async {
    if (logIds.isEmpty) return 0;
    final before = _logs.length;
    _logs.removeWhere((log) => logIds.contains(log.id));
    return before - _logs.length;
  }
}
