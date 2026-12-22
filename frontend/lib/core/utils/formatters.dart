import 'package:intl/intl.dart';

String fmtMoney(num v) => '₹${v.toStringAsFixed(v % 1 == 0 ? 0 : 2)}';
String fmtDate(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return DateFormat('dd MMM yyyy, hh:mm a').format(d);
}

String fmtDateShort(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return DateFormat('dd MMM yyyy').format(d);
}

String shortId(String id) =>
    id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();
String statusLabel(String s) => s.replaceAll('_', ' ');
