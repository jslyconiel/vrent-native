import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import '../models/audit_log.dart';

class AuditExportService {
  AuditExportService._();

  // Escape CSV values and reduce spreadsheet
  // formula injection risks.
  static String _escape(dynamic value) {
    var text = value?.toString() ?? '';

    final dangerous = RegExp(r'^\s*[=+\-@]');

    if (dangerous.hasMatch(text) ||
        text.startsWith('\t') ||
        text.startsWith('\r') ||
        text.startsWith('\n')) {
      text = "'$text";
    }

    text = text.replaceAll('"', '""');

    return '"$text"';
  }

  static String generateCsv(List<AuditLog> logs) {
    final rows = <List<dynamic>>[
      [
        'Audit ID',
        'Date and Time',
        'Administrator',
        'Administrator ID',
        'Administrator Role',
        'Action',
        'Category',
        'Target ID',
        'Target Type',
        'Description',
        'Previous Status',
        'New Status',
      ],
    ];

    for (final log in logs) {
      rows.add([
        log.id,
        log.createdAt?.toIso8601String() ?? '',
        log.actorName,
        log.actorId,
        log.actorRoleLabel,
        log.action,
        log.category,
        log.targetId,
        log.targetType,
        log.description,
        log.previousStatusLabel,
        log.newStatusLabel,
      ]);
    }

    return rows.map((row) => row.map(_escape).join(',')).join('\r\n');
  }

  static Future<void> export(List<AuditLog> logs) async {
    if (logs.isEmpty) {
      throw StateError('No audit records to export.');
    }

    final csv = generateCsv(logs);

    final bytes = Uint8List.fromList(utf8.encode('\uFEFF$csv'));

    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());

    await FileSaver.instance.saveFile(
      name: 'VRent_Audit_Logs_$timestamp',
      bytes: bytes,
      fileExtension: 'csv',
      mimeType: MimeType.csv,
    );
  }
}
