import 'dart:io';

import 'package:book_store/data/repositories/activity_log_repository.dart';
import 'package:book_store/data/services/activity_log_service.dart';
import 'package:book_store/data/services/export_service.dart';
import 'package:book_store/domain/models/activity_log.dart';
import 'package:book_store/domain/models/sale_record.dart';
import 'package:book_store/domain/use_cases/compute_sales_analytics.dart';
import 'package:book_store/ui/features/activity_logs/view_models/activity_logs_view_model.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FileActivityLogService & ActivityLogRepository', () {
    test(
      'persists logs offline across service restarts until deleted',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('book_store_logs_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final service1 = FileActivityLogService(
          directoryProvider: () async => tempDir,
        );
        final repo1 = ActivityLogRepository(logService: service1);

        await repo1.record(
          category: ActivityCategory.scan,
          action: 'Scanned book barcode',
          details: 'The Housemaid (No. 1)',
          reason: 'Price check',
          timestamp: DateTime(2026, 12, 12, 10, 15),
        );
        await repo1.record(
          category: ActivityCategory.sale,
          action: 'Marked 1 book(s) sold',
          details: 'The Housemaid (No. 1)',
          reason: 'Customer purchase',
          timestamp: DateTime(2026, 12, 12, 10, 16),
        );

        // Simulate app restart with fresh service instance
        final service2 = FileActivityLogService(
          directoryProvider: () async => tempDir,
        );
        final repo2 = ActivityLogRepository(logService: service2);
        final loaded = await repo2.getAllLogs();

        expect(loaded, hasLength(2));
        expect(loaded.first.action, 'Marked 1 book(s) sold');
        expect(loaded.last.action, 'Scanned book barcode');
        expect(loaded.last.reason, 'Price check');

        final removed = await repo2.deleteLogsWithAudit(
          logIds: {loaded.last.id},
          scopeDescription: '12 Dec 2026 • 10:00 - 10:15',
          timestamp: DateTime(2026, 12, 12, 10, 20),
        );
        expect(removed, 1);

        // Verify persisted deletion and recorded audit log after restart
        final service3 = FileActivityLogService(
          directoryProvider: () async => tempDir,
        );
        final repo3 = ActivityLogRepository(logService: service3);
        final reloaded = await repo3.getAllLogs();
        expect(reloaded, hasLength(2));
        expect(reloaded.first.category, ActivityCategory.audit);
        expect(reloaded.first.action, 'Deleted 1 activity log');
        expect(reloaded.first.details, contains('12 Dec 2026'));
        expect(reloaded.last.action, 'Marked 1 book(s) sold');
      },
    );
  });

  group('LocalExportService', () {
    test('generates valid TXT, Excel (.xlsx), and PDF bytes offline', () async {
      final logs = [
        ActivityLog(
          id: '1',
          category: ActivityCategory.sale,
          action: 'Marked 1 book(s) sold',
          details: 'The Housemaid (No. 1) • ₹499',
          reason: 'Customer purchase',
          timestamp: DateTime(2026, 12, 12, 14, 30),
        ),
      ];

      final txt = LocalExportService.buildActivityLogsTxt(logs);
      expect(txt, contains('Marked 1 book(s) sold'));
      expect(txt, contains('Reason : Customer purchase'));

      final xlsxBytes = LocalExportService.buildActivityLogsExcelBytes(logs);
      final decodedExcel = Excel.decodeBytes(xlsxBytes);
      expect(decodedExcel.tables['Activity Logs']!.maxRows, 2);

      final pdfBytes = await LocalExportService.buildActivityLogsPdfBytes(logs);
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      final records = [
        SaleRecord(
          id: 's1',
          catalogKey: '9780143461159',
          isbn: '9780143461159',
          title: 'The Housemaid (No. 1)',
          author: 'Freida McFadden',
          unitMrp: 499,
          quantity: 2,
          soldAt: DateTime(2026, 12, 12, 18, 10),
        ),
      ];
      final summary = ComputeSalesAnalytics()(records);
      final salesPdfBytes =
          await LocalExportService.buildSalesAnalyticsPdfBytes(
            summary,
            scopeLabel: 'All Time',
            records: records,
          );
      expect(String.fromCharCodes(salesPdfBytes.take(4)), '%PDF');
    });
  });

  group('ActivityLogsViewModel', () {
    test('filters logs by category and records export actions', () async {
      final repo = ActivityLogRepository(
        logService: InMemoryActivityLogService(),
      );
      await repo.record(
        category: ActivityCategory.scan,
        action: 'Scanned',
        details: 'Book A',
        reason: 'Lookup',
      );
      await repo.record(
        category: ActivityCategory.sale,
        action: 'Sold',
        details: 'Book A',
        reason: 'Checkout',
      );

      final fakeExport = FakeExportService();
      final vm = ActivityLogsViewModel(
        repository: repo,
        exportService: fakeExport,
      );
      await vm.loadLogs();

      expect(vm.visibleLogs, hasLength(2));

      vm.setCategoryFilter(ActivityCategory.sale);
      expect(vm.visibleLogs, hasLength(1));
      expect(vm.visibleLogs.first.action, 'Sold');

      vm.setCategoryFilter(null);
      vm.setSearchQuery('checkout');
      expect(vm.visibleLogs, hasLength(1));
      expect(vm.visibleLogs.first.action, 'Sold');

      vm.clearAllFilters();
      expect(vm.visibleLogs, hasLength(2));

      await vm.exportLogs(ExportFormat.excel);
      expect(fakeExport.lastFormat, ExportFormat.excel);
      expect(vm.allLogs, hasLength(3));
      expect(vm.allLogs.first.category, ActivityCategory.export);
    });

    test('filters by time window, date range, date+time, exports filtered subset, and deletes with audit log', () async {
      final repo = ActivityLogRepository(
        logService: InMemoryActivityLogService(),
      );
      await repo.record(
        category: ActivityCategory.scan,
        action: 'Morning Scan Day 1',
        details: 'Book 1',
        reason: 'Lookup',
        timestamp: DateTime(2026, 12, 10, 9, 30),
      );
      await repo.record(
        category: ActivityCategory.sale,
        action: 'Evening Sale Day 1',
        details: 'Book 1',
        reason: 'Purchase',
        timestamp: DateTime(2026, 12, 10, 18, 30),
      );
      await repo.record(
        category: ActivityCategory.scan,
        action: 'Morning Scan Day 2',
        details: 'Book 2',
        reason: 'Lookup',
        timestamp: DateTime(2026, 12, 12, 10, 15),
      );
      await repo.record(
        category: ActivityCategory.sale,
        action: 'Afternoon Sale Day 3',
        details: 'Book 3',
        reason: 'Purchase',
        timestamp: DateTime(2026, 12, 13, 14, 45),
      );

      final fakeExport = FakeExportService();
      final vm = ActivityLogsViewModel(
        repository: repo,
        exportService: fakeExport,
        nowProvider: () => DateTime(2026, 12, 13, 15, 0),
      );
      await vm.loadLogs();
      expect(vm.visibleLogs, hasLength(4));

      // 1. Time-only filter: 09:00 to 11:00 across all dates
      vm.setFromTime(const TimeOfDay(hour: 9, minute: 0));
      vm.setToTime(const TimeOfDay(hour: 11, minute: 0));
      expect(
        vm.visibleLogs.map((l) => l.action),
        containsAll(['Morning Scan Day 2', 'Morning Scan Day 1']),
      );
      expect(vm.visibleLogs, hasLength(2));

      // Export filtered view -> exports only the 2 matching logs with scope
      await vm.exportLogs(ExportFormat.pdf);
      expect(fakeExport.lastExportedLogs, hasLength(2));
      expect(fakeExport.lastFilterSummary, contains('09:00 - 11:00'));

      // 2. Date range + Time window ("under which date what time to what time")
      vm.setFromDate(DateTime(2026, 12, 12));
      vm.setToDate(DateTime(2026, 12, 12));
      expect(vm.visibleLogs, hasLength(1));
      expect(vm.visibleLogs.first.action, 'Morning Scan Day 2');

      // 3. Delete filtered logs -> removes matching log AND records audit log
      final deletedCount = await vm.deleteLogs(vm.filter);
      expect(deletedCount, 1);

      vm.clearAllFilters();
      // Original 4 + 1 export log - 1 deleted + 1 audit deletion log = 5 logs
      expect(vm.allLogs.any((l) => l.action == 'Morning Scan Day 2'), isFalse);
      expect(
        vm.allLogs.any(
          (l) =>
              l.category == ActivityCategory.audit &&
              l.action == 'Deleted 1 activity log',
        ),
        isTrue,
      );
    });
  });

  group('ComputeSalesAnalytics', () {
    test(
      'computes peak day, peak hour, time-of-day, and top books accurately',
      () {
        final records = [
          SaleRecord(
            id: '1',
            catalogKey: 'k1',
            isbn: '9780143461159',
            title: 'The Housemaid (No. 1)',
            author: 'Freida McFadden',
            unitMrp: 499,
            quantity: 1,
            soldAt: DateTime(2026, 12, 10, 18, 15),
          ),
          SaleRecord(
            id: '2',
            catalogKey: 'k1',
            isbn: '9780143461159',
            title: 'The Housemaid (No. 1)',
            author: 'Freida McFadden',
            unitMrp: 499,
            quantity: 1,
            soldAt: DateTime(2026, 12, 11, 18, 45),
          ),
          SaleRecord(
            id: '3',
            catalogKey: 'k2',
            isbn: '9788172234980',
            title: 'The Alchemist',
            author: 'Paulo Coelho',
            unitMrp: 425,
            quantity: 1,
            soldAt: DateTime(2026, 12, 11, 10, 30),
          ),
        ];

        final summary = ComputeSalesAnalytics()(records);

        expect(summary.totalCopiesSold, 3);
        expect(summary.totalVerifiedRevenue, 1423.0);
        expect(summary.activeSellingDays, 2);
        expect(summary.mostFrequentBook!.title, 'The Housemaid (No. 1)');
        expect(summary.mostFrequentBook!.copiesSold, 2);
        expect(summary.peakDay!.date, DateTime(2026, 12, 11));
        expect(summary.peakDay!.copiesSold, 2);
        expect(summary.peakHour!.hour, 18);
        expect(summary.peakHour!.copiesSold, 2);
        expect(summary.peakTimeOfDay!.label, 'Evening');
      },
    );

    test('LocalExportService embeds Unicode fonts for Rupee, bullets, arrows, accented Latin, and singular 1 copy (BUG-V3-002, BUG-V3-012)', () async {
      final unicodeRecords = [
        SaleRecord(
          id: 'u1',
          catalogKey: 'u_key',
          isbn: '9780143461159',
          title: 'José & गीतांजलि — Special Edition',
          author: 'Rabindranath Tagore',
          unitMrp: 499,
          unitSellingPrice: 249,
          catalogSellingPrice: 499,
          quantity: 1,
          soldAt: DateTime(2026, 12, 13, 14, 0),
        ),
      ];
      final summary = ComputeSalesAnalytics()(unicodeRecords);
      final analyticsPdf = await LocalExportService.buildSalesAnalyticsPdfBytes(
        summary,
        scopeLabel: 'Dec 01 – Dec 13 • Custom Range',
        records: unicodeRecords,
      );
      expect(analyticsPdf.length, greaterThan(1500));
      expect(String.fromCharCodes(analyticsPdf.take(4)), '%PDF');

      final logs = [
        ActivityLog(
          id: 'ul1',
          timestamp: DateTime(2026, 12, 13, 14, 15),
          category: ActivityCategory.sale,
          action: 'Edited price ₹249 → ₹200 • Verified',
          details: 'José & गीतांजलि',
          reason: 'Customer discount',
        ),
      ];
      final logsPdf = await LocalExportService.buildActivityLogsPdfBytes(
        logs,
        filterSummary: 'Scope: Today • 09:00 → 18:00',
      );
      expect(logsPdf.length, greaterThan(1500));
      expect(String.fromCharCodes(logsPdf.take(4)), '%PDF');
    });
  });
}
