import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  static Future<void> sharePdf(String filename, pw.Document doc) async {
    await Printing.sharePdf(bytes: await doc.save(), filename: filename);
  }

  static Future<pw.Document> bookingInvoice(Map<String, Object?> b,
      {Map<String, Object?>? payment}) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
              pw.Header(
                  level: 0,
                  child: pw.Text('Servia - Booking Invoice (DEMO)',
                      style: pw.TextStyle(
                          fontSize: 20, fontWeight: pw.FontWeight.bold))),
              pw.Text(
                  'Invoice: INV-${(b['booking_number'] ?? b['id'] ?? '').toString()}'),
              pw.Text('Booking ID: ${(b['id'] ?? '').toString()}'),
              pw.Text('Date: ${(b['created_at'] ?? '').toString()}'),
              pw.SizedBox(height: 10),
              pw.Text(
                  'Customer: ${(b['customer_name'] ?? '').toString()}  ${(b['customer_phone'] ?? '').toString()}'),
              pw.Text('Address: ${(b['address_text'] ?? '').toString()}'),
              pw.Text(
                  'Provider: ${(b['provider_name'] ?? 'Unassigned').toString()}'),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(headers: [
                'Service',
                'Category',
                'Slot',
                'Status'
              ], data: [
                [
                  '${b['service_name']}',
                  '${b['category_name']}',
                  '${b['scheduled_date']} ${b['scheduled_slot']}',
                  '${b['status']}'
                ]
              ]),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(headers: [
                'Item',
                'Amount'
              ], data: [
                ['Service price', 'Rs ${(b['price'] ?? 0)}'],
                ['Discount', '- Rs ${(b['discount_amount'] ?? 0)}'],
                ['Tax (demo)', 'Rs ${(b['tax_amount'] ?? 0)}'],
                ['Total', 'Rs ${(b['total_amount'] ?? 0)}'],
              ]),
              pw.SizedBox(height: 10),
              pw.Text(
                  'Payment method: ${(b['payment_method'] ?? payment?['method'] ?? 'N/A').toString()}'),
              pw.Text(
                  'Payment status: ${(b['payment_status'] ?? payment?['status'] ?? 'N/A').toString()}'),
              pw.Text(
                  'Payment ref: ${(payment?['reference'] ?? 'N/A').toString()}'),
              pw.SizedBox(height: 20),
              pw.Text(
                  'NOTE: This is a DEMO invoice/receipt. No real payment was collected.',
                  style: pw.TextStyle(
                      color: PdfColors.red, fontWeight: pw.FontWeight.bold)),
            ]));
    return doc;
  }

  static Future<pw.Document> simpleReport(
      String title, List<String> headers, List<List<String>> rows,
      {String note = 'DEMO report generated locally.'}) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (ctx) => [
              pw.Header(
                  level: 0,
                  child: pw.Text(title,
                      style: pw.TextStyle(
                          fontSize: 18, fontWeight: pw.FontWeight.bold))),
              pw.Text('Generated: ${DateTime.now()}'),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(headers: headers, data: rows),
              pw.SizedBox(height: 12),
              pw.Text(note,
                  style: const pw.TextStyle(color: PdfColors.grey700)),
            ]));
    return doc;
  }
}
