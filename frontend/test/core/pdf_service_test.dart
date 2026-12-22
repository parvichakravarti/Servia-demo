import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/utils/pdf_service.dart';

void main() {
  test('booking invoice PDF generates bytes with demo labels', () async {
    final doc = await PdfService.bookingInvoice(
      {
        'id': 'bkg-1',
        'booking_number': 'SRV-1001',
        'created_at': '2026-12-20T10:00:00.000Z',
        'customer_name': 'Cara Customer',
        'customer_phone': '9000000003',
        'address_text': '12 Test Street, Gurgaon',
        'provider_name': 'Pro Provider',
        'service_name': 'AC Deep Cleaning & Service',
        'category_name': 'AC & Appliances',
        'scheduled_date': '2026-12-21',
        'scheduled_slot': '09:00 AM - 10:00 AM',
        'status': 'COMPLETED',
        'price': 599.0,
        'discount_amount': 50.0,
        'tax_amount': 98.82,
        'total_amount': 647.82,
        'payment_method': 'Demo UPI',
        'payment_status': 'PAID',
      },
      payment: {'reference': 'SERVIA-DEMO-ABCDEF12', 'status': 'SUCCESS'},
    );
    final bytes = await doc.save();
    expect(bytes.length, greaterThan(1000));
    // PDF files start with the %PDF magic header.
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('summary report PDF generates bytes for non-empty rows', () async {
    final doc = await PdfService.simpleReport(
      'Servia summary (demo)',
      const ['Metric', 'Value'],
      const [
        ['Customers', '1'],
        ['Bookings', '2'],
        ['Demo revenue', 'Rs 647.82'],
      ],
    );
    final bytes = await doc.save();
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
