import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Escapes a single CSV cell (RFC 4180 style).
String csvCell(Object? value) {
  final s = '${value ?? ''}';
  if (s.contains(',') ||
      s.contains('"') ||
      s.contains('\n') ||
      s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String csvRow(List<Object?> cells) => cells.map(csvCell).join(',');

/// Shares a CSV payload as text. Falls back to copying it to the clipboard
/// when the platform share sheet is unavailable (e.g. desktop/tests).
Future<String> shareCsvText(String filename, String csv) async {
  try {
    await Share.share(csv, subject: filename);
    return 'CSV ready to share ($filename).';
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: csv));
    return 'CSV copied to clipboard ($filename).';
  }
}
