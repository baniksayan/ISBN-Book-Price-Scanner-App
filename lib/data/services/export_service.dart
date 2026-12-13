import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/models/activity_log.dart';
import '../../domain/models/sale_record.dart';
import '../../domain/models/sales_analytics.dart';
import '../../ui/core/formatters/indian_number_formatter.dart';

/// Format options supported by offline exports.
enum ExportFormat { pdf, txt, excel }

/// Result returned after generating and saving/sharing an offline export.
class ExportResult {
  /// Creates an [ExportResult].
  const ExportResult({
    required this.filePath,
    required this.fileName,
    required this.format,
    required this.byteCount,
  });

  final String filePath;
  final String fileName;
  final ExportFormat format;
  final int byteCount;
}

/// Contract for generating and sharing offline PDF, TXT, and Excel reports.
abstract interface class ExportService {
  /// Exports [logs] in [format] (PDF, TXT, or Excel `.xlsx`), optionally annotated with [filterSummary].
  Future<ExportResult> exportActivityLogs(
    List<ActivityLog> logs, {
    required ExportFormat format,
    String? filterSummary,
  });

  /// Exports [summary] and [records] strictly as PDF.
  Future<ExportResult> exportSalesAnalyticsPdf(
    SalesAnalyticsSummary summary, {
    required String scopeLabel,
    required List<SaleRecord> records,
  });
}

/// Pure builders + local file writer + share-sheet launcher (100% offline).
class LocalExportService implements ExportService {
  /// Creates a [LocalExportService].
  LocalExportService({
    Future<Directory> Function()? directoryProvider,
    Future<void> Function(String path, String subject)? shareFileCallback,
  }) : _directoryProvider = directoryProvider ?? getTemporaryDirectory,
       _shareFileCallback = shareFileCallback ?? _defaultShareFile;

  final Future<Directory> Function() _directoryProvider;
  final Future<void> Function(String path, String subject) _shareFileCallback;
  static Future<pw.ThemeData?>? _cachedPdfThemeFuture;

  static Future<ByteData?> _loadFontBytes(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (_) {
      final file = File(assetPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        return ByteData.sublistView(bytes);
      }
      return null;
    }
  }

  static Future<pw.ThemeData?> _loadPdfTheme() {
    return _cachedPdfThemeFuture ??= () async {
      final regularData = await _loadFontBytes(
        'assets/fonts/Roboto-Regular.ttf',
      );
      final boldData = await _loadFontBytes('assets/fonts/Roboto-Bold.ttf');
      if (regularData == null || boldData == null) {
        return null;
      }
      final italicData = await _loadFontBytes('assets/fonts/Roboto-Italic.ttf');
      final boldItalicData = await _loadFontBytes(
        'assets/fonts/Roboto-BoldItalic.ttf',
      );
      final workSansData = await _loadFontBytes(
        'assets/fonts/WorkSans-Regular.ttf',
      );
      final hindData = await _loadFontBytes('assets/fonts/Hind-Regular.ttf');

      final fallbacks = <pw.Font>[
        if (workSansData != null) pw.Font.ttf(workSansData),
        if (hindData != null) pw.Font.ttf(hindData),
      ];

      return pw.ThemeData.withFont(
        base: pw.Font.ttf(regularData),
        bold: pw.Font.ttf(boldData),
        italic: italicData != null ? pw.Font.ttf(italicData) : null,
        boldItalic: boldItalicData != null ? pw.Font.ttf(boldItalicData) : null,
        fontFallback: fallbacks,
      );
    }();
  }

  static Future<void> _defaultShareFile(String path, String subject) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], subject: subject),
    );
  }

  /// Generates plain-text content for activity [logs].
  static String buildActivityLogsTxt(
    List<ActivityLog> logs, {
    String? filterSummary,
  }) {
    final buffer = StringBuffer()
      ..writeln('BOOK STORE - OFFLINE ACTIVITY LOGS')
      ..writeln('Generated: ${_formatDateTime(DateTime.now())}')
      ..writeln(
        'Total Entries: ${IndianNumberFormatter.formatInt(logs.length)}',
      );
    if (filterSummary != null && filterSummary.trim().isNotEmpty) {
      buffer.writeln('Filter   : $filterSummary');
    }
    buffer.writeln('=' * 64);

    if (logs.isEmpty) {
      buffer.writeln('No activity logs recorded.');
      return buffer.toString();
    }

    for (var i = 0; i < logs.length; i++) {
      final log = logs[i];
      buffer
        ..writeln(
          '${i + 1}. [${log.category.name.toUpperCase()}] ${log.action}',
        )
        ..writeln('   When   : ${_formatDateTime(log.timestamp)}')
        ..writeln('   Details: ${log.details}')
        ..writeln('   Reason : ${log.reason}')
        ..writeln('-' * 64);
    }
    return buffer.toString();
  }

  /// Generates Excel `.xlsx` bytes for activity [logs].
  static Uint8List buildActivityLogsExcelBytes(List<ActivityLog> logs) {
    final excel = Excel.createExcel();
    const sheetName = 'Activity Logs';
    final defaultSheet = excel.getDefaultSheet();
    final sheet = excel[sheetName];
    if (defaultSheet != null && defaultSheet != sheetName) {
      excel.delete(defaultSheet);
    }

    sheet.appendRow([
      TextCellValue('No.'),
      TextCellValue('Timestamp'),
      TextCellValue('Category'),
      TextCellValue('Action (What)'),
      TextCellValue('Details'),
      TextCellValue('Reason (Why)'),
    ]);

    for (var i = 0; i < logs.length; i++) {
      final log = logs[i];
      sheet.appendRow([
        IntCellValue(i + 1),
        TextCellValue(_formatDateTime(log.timestamp)),
        TextCellValue(log.category.name.toUpperCase()),
        TextCellValue(log.action),
        TextCellValue(log.details),
        TextCellValue(log.reason),
      ]);
    }

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? const <int>[]);
  }

  /// Generates PDF document bytes for activity [logs].
  static Future<Uint8List> buildActivityLogsPdfBytes(
    List<ActivityLog> logs, {
    String? filterSummary,
  }) async {
    final pdfTheme = await _loadPdfTheme();
    final hasUnicode = pdfTheme != null;
    final pdf = pw.Document(theme: pdfTheme);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            hasUnicode
                ? 'Book Store • Offline Activity Logs'
                : 'Book Store - Offline Activity Logs',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF1F4E5F),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            hasUnicode
                ? 'Generated: ${_formatDateTime(DateTime.now())}  •  Entries: ${IndianNumberFormatter.formatInt(logs.length)}'
                : 'Generated: ${_formatDateTime(DateTime.now())}  |  Entries: ${IndianNumberFormatter.formatInt(logs.length)}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          if (filterSummary != null && filterSummary.trim().isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              'Filter: ${_formatPdfText(filterSummary, hasUnicode: hasUnicode)}',
              style: const pw.TextStyle(
                fontSize: 9.5,
                color: PdfColors.grey700,
              ),
            ),
          ],
          pw.SizedBox(height: 14),
          if (logs.isEmpty)
            pw.Text('No activity logs recorded.')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF1F4E5F),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellAlignment: pw.Alignment.centerLeft,
              columnWidths: const {
                0: pw.FlexColumnWidth(2.1),
                1: pw.FlexColumnWidth(1.3),
                2: pw.FlexColumnWidth(2.0),
                3: pw.FlexColumnWidth(2.8),
                4: pw.FlexColumnWidth(2.8),
              },
              headers: const ['When', 'Category', 'What', 'Details', 'Why'],
              data: [
                for (final log in logs)
                  [
                    _formatDateTime(log.timestamp),
                    log.category.name.toUpperCase(),
                    _formatPdfText(log.action, hasUnicode: hasUnicode),
                    _formatPdfText(log.details, hasUnicode: hasUnicode),
                    _formatPdfText(log.reason, hasUnicode: hasUnicode),
                  ],
              ],
            ),
        ],
      ),
    );

    return pdf.save();
  }

  /// Generates PDF document bytes for Sales Analytics ([summary] & [records]).
  static Future<Uint8List> buildSalesAnalyticsPdfBytes(
    SalesAnalyticsSummary summary, {
    required String scopeLabel,
    required List<SaleRecord> records,
  }) async {
    final pdfTheme = await _loadPdfTheme();
    final hasUnicode = pdfTheme != null;
    final pdf = pw.Document(theme: pdfTheme);
    final currencySymbol = hasUnicode ? '₹' : 'Rs. ';

    final formattedRevenue =
        '$currencySymbol${IndianNumberFormatter.formatNumber(summary.totalVerifiedRevenue)}';
    final formattedCopies = IndianNumberFormatter.formatInt(
      summary.totalCopiesSold,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            hasUnicode
                ? 'Book Store • Sales Analytics Report'
                : 'Book Store - Sales Analytics Report',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF1F4E5F),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            _formatPdfText(
              hasUnicode
                  ? 'Scope: $scopeLabel  •  Generated: ${_formatDateTime(DateTime.now())}'
                  : 'Scope: $scopeLabel  |  Generated: ${_formatDateTime(DateTime.now())}',
              hasUnicode: hasUnicode,
            ),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF3F6F7),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Summary & Key Insights',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF1F4E5F),
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  hasUnicode
                      ? 'Total Copies Sold: $formattedCopies  •  Verified Revenue: $formattedRevenue  •  Active Days: ${IndianNumberFormatter.formatInt(summary.activeSellingDays)}'
                      : 'Total Copies Sold: $formattedCopies  |  Verified Revenue: $formattedRevenue  |  Active Days: ${IndianNumberFormatter.formatInt(summary.activeSellingDays)}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                if (summary.unverifiedCopiesCount > 0)
                  pw.Text(
                    'Note: Revenue excludes ${IndianNumberFormatter.formatInt(summary.unverifiedCopiesCount)} unverified MRP ${_copyNoun(summary.unverifiedCopiesCount)}.',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.orange800,
                    ),
                  ),
                pw.SizedBox(height: 4),
                if (summary.mostFrequentBook != null)
                  pw.Text(
                    'Most Frequently Sold Book: ${_formatPdfText(summary.mostFrequentBook!.title, hasUnicode: hasUnicode)} (${_copyCountLabel(summary.mostFrequentBook!.copiesSold)})',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                if (summary.peakDay != null)
                  pw.Text(
                    'Peak Sales Day: ${_formatDate(summary.peakDay!.date)} (${_copyCountLabel(summary.peakDay!.copiesSold)})',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                if (summary.peakHour != null)
                  pw.Text(
                    'Peak Sales Hour: ${_formatHourRange(summary.peakHour!.hour)} (${_copyCountLabel(summary.peakHour!.copiesSold)})',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                if (summary.peakTimeOfDay != null)
                  pw.Text(
                    _formatPdfText(
                      'Best Time of Day: ${summary.peakTimeOfDay!.label} (${summary.peakTimeOfDay!.hourRangeLabel})',
                      hasUnicode: hasUnicode,
                    ),
                    style: const pw.TextStyle(fontSize: 10),
                  ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Book-Wise Sales Breakdown',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF1F4E5F),
            ),
          ),
          pw.SizedBox(height: 6),
          if (summary.bookBreakdown.isEmpty)
            pw.Text('No book sales recorded for this selection.')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF1F4E5F),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const ['Book Title', 'Author', 'Copies Sold', 'Revenue'],
              data: [
                for (final stat in summary.bookBreakdown)
                  [
                    _formatPdfText(stat.title, hasUnicode: hasUnicode),
                    _formatPdfText(stat.author, hasUnicode: hasUnicode),
                    IndianNumberFormatter.formatInt(stat.copiesSold),
                    stat.unverifiedCopies > 0 && stat.verifiedRevenue == 0
                        ? 'Not verified'
                        : '$currencySymbol${IndianNumberFormatter.formatNumber(stat.verifiedRevenue)}',
                  ],
              ],
            ),
          if (summary.dailyTrend.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              'Daily Sales Trend',
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(0xFF1F4E5F),
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF1F4E5F),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const ['Date', 'Copies Sold', 'Verified Revenue'],
              data: [
                for (final day in summary.dailyTrend)
                  [
                    _formatDate(day.date),
                    IndianNumberFormatter.formatInt(day.copiesSold),
                    '$currencySymbol${IndianNumberFormatter.formatNumber(day.verifiedRevenue)}',
                  ],
              ],
            ),
          ],
          if (records.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              'Sales Bills & Price Breakdown',
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(0xFF1F4E5F),
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF1F4E5F),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const [
                'Date & Time',
                'Book Title',
                'Qty',
                'MRP',
                'Sold Price',
                'Bill Total',
              ],
              data: [
                for (final r in records)
                  [
                    _formatDateTime(r.soldAt),
                    _formatPdfText(r.title, hasUnicode: hasUnicode),
                    IndianNumberFormatter.formatInt(r.quantity),
                    r.unitMrp != null
                        ? '$currencySymbol${IndianNumberFormatter.formatNumber(r.unitMrp!)}'
                        : '-',
                    r.effectiveUnitPrice != null
                        ? '$currencySymbol${IndianNumberFormatter.formatNumber(r.effectiveUnitPrice!)}'
                        : 'Not verified',
                    r.effectiveUnitPrice != null
                        ? '$currencySymbol${IndianNumberFormatter.formatNumber(r.lineTotal)}'
                        : 'Not verified',
                  ],
              ],
            ),
          ],
        ],
      ),
    );

    return pdf.save();
  }

  @override
  Future<ExportResult> exportActivityLogs(
    List<ActivityLog> logs, {
    required ExportFormat format,
    String? filterSummary,
  }) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final Uint8List bytes;
    final String ext;

    switch (format) {
      case ExportFormat.pdf:
        bytes = await buildActivityLogsPdfBytes(
          logs,
          filterSummary: filterSummary,
        );
        ext = 'pdf';
      case ExportFormat.txt:
        bytes = Uint8List.fromList(
          utf8.encode(buildActivityLogsTxt(logs, filterSummary: filterSummary)),
        );
        ext = 'txt';
      case ExportFormat.excel:
        bytes = buildActivityLogsExcelBytes(logs);
        ext = 'xlsx';
    }

    final fileName = 'book_store_activity_logs_$stamp.$ext';
    final path = await _writeBytes(fileName, bytes);
    await _shareFileCallback(path, 'Book Store Activity Logs');

    return ExportResult(
      filePath: path,
      fileName: fileName,
      format: format,
      byteCount: bytes.length,
    );
  }

  @override
  Future<ExportResult> exportSalesAnalyticsPdf(
    SalesAnalyticsSummary summary, {
    required String scopeLabel,
    required List<SaleRecord> records,
  }) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final bytes = await buildSalesAnalyticsPdfBytes(
      summary,
      scopeLabel: scopeLabel,
      records: records,
    );
    final fileName = 'book_store_sales_analytics_$stamp.pdf';
    final path = await _writeBytes(fileName, bytes);
    await _shareFileCallback(path, 'Book Store Sales Analytics');

    return ExportResult(
      filePath: path,
      fileName: fileName,
      format: ExportFormat.pdf,
      byteCount: bytes.length,
    );
  }

  Future<String> _writeBytes(String fileName, Uint8List bytes) async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static String _formatPdfText(String input, {required bool hasUnicode}) {
    if (hasUnicode) {
      // Strip non-printable ASCII control chars except tab/newline while preserving
      // full Unicode (Rupee symbol, bullets, arrows, accented Latin, Devanagari).
      return input.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '');
    }
    return input
        .replaceAll('₹', 'Rs. ')
        .replaceAll('•', '-')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('→', '->')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  }

  static String _copyNoun(int count) => count == 1 ? 'copy' : 'copies';

  static String _copyCountLabel(int count) =>
      '${IndianNumberFormatter.formatInt(count)} ${_copyNoun(count)}';

  static String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String _formatDateTime(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${_formatDate(d)} $hh:$mm';
  }

  static String _formatHourRange(int hour) {
    String fmt(int h) {
      final h12 = h % 12 == 0 ? 12 : h % 12;
      final suffix = h < 12 ? 'AM' : 'PM';
      return '$h12:00 $suffix';
    }

    return '${fmt(hour)} - ${fmt((hour + 1) % 24)}';
  }
}

/// Test double for [ExportService] recording exports without invoking platform shares.
class FakeExportService implements ExportService {
  final List<ExportResult> recordedExports = [];
  ExportFormat? lastFormat;
  List<ActivityLog> lastExportedLogs = const [];
  String? lastFilterSummary;

  @override
  Future<ExportResult> exportActivityLogs(
    List<ActivityLog> logs, {
    required ExportFormat format,
    String? filterSummary,
  }) async {
    lastFormat = format;
    lastExportedLogs = List.unmodifiable(logs);
    lastFilterSummary = filterSummary;
    final ext = format == ExportFormat.excel ? 'xlsx' : format.name;
    final result = ExportResult(
      filePath: '/tmp/test_logs.$ext',
      fileName: 'test_logs.$ext',
      format: format,
      byteCount: logs.length * 64 + 128,
    );
    recordedExports.add(result);
    return result;
  }

  @override
  Future<ExportResult> exportSalesAnalyticsPdf(
    SalesAnalyticsSummary summary, {
    required String scopeLabel,
    required List<SaleRecord> records,
  }) async {
    lastFormat = ExportFormat.pdf;
    final result = ExportResult(
      filePath: '/tmp/test_sales_analytics.pdf',
      fileName: 'test_sales_analytics.pdf',
      format: ExportFormat.pdf,
      byteCount: records.length * 64 + 256,
    );
    recordedExports.add(result);
    return result;
  }
}
