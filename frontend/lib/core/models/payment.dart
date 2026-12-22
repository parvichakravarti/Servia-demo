double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

/// Demo payment row from `demo_payments`. No real money is ever moved.
class DemoPayment {
  final String id;
  final String? bookingId;
  final double amount;
  final String method;
  final String status;
  final String reference;
  final String createdAt;
  final String? note;

  const DemoPayment({
    required this.id,
    this.bookingId,
    required this.amount,
    required this.method,
    required this.status,
    required this.reference,
    this.createdAt = '',
    this.note,
  });

  bool get isSuccess => status == 'SUCCESS';
  bool get isWalletTopUp => (bookingId ?? '').startsWith('wallet:');

  factory DemoPayment.fromMap(Map<String, Object?> m) => DemoPayment(
        id: '${m['id'] ?? ''}',
        bookingId: m['booking_id']?.toString(),
        amount: _d(m['amount']),
        method: '${m['method'] ?? ''}',
        status: '${m['status'] ?? ''}',
        reference: '${m['reference'] ?? ''}',
        createdAt: '${m['created_at'] ?? ''}',
        note: m['note']?.toString(),
      );
}

/// Refund request row from `demo_refunds`.
class RefundRequest {
  final String id;
  final String paymentId;
  final double amount;
  final String reason;
  final String status;
  final String? adminNote;
  final String createdAt;
  final String updatedAt;

  const RefundRequest({
    required this.id,
    required this.paymentId,
    required this.amount,
    this.reason = '',
    this.status = 'PENDING',
    this.adminNote,
    this.createdAt = '',
    this.updatedAt = '',
  });

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';

  factory RefundRequest.fromMap(Map<String, Object?> m) => RefundRequest(
        id: '${m['id'] ?? ''}',
        paymentId: '${m['payment_id'] ?? ''}',
        amount: _d(m['amount']),
        reason: '${m['reason'] ?? ''}',
        status: '${m['status'] ?? 'PENDING'}',
        adminNote: m['admin_note']?.toString(),
        createdAt: '${m['created_at'] ?? ''}',
        updatedAt: '${m['updated_at'] ?? ''}',
      );
}
