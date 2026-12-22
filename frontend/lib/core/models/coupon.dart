double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

/// Coupon row from `coupons_v2`.
class Coupon {
  final String id;
  final String code;
  final String title;
  final String description;
  final String discountType; // FLAT or PERCENT
  final double discountValue;
  final double minBookingAmount;
  final double? maxDiscount;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? usageLimit;
  final int? perCustomerLimit;
  final int usedCount;
  final bool isActive;

  const Coupon({
    required this.id,
    required this.code,
    this.title = '',
    this.description = '',
    required this.discountType,
    required this.discountValue,
    this.minBookingAmount = 0,
    this.maxDiscount,
    this.startDate,
    this.endDate,
    this.usageLimit,
    this.perCustomerLimit,
    this.usedCount = 0,
    this.isActive = true,
  });

  factory Coupon.fromMap(Map<String, Object?> m) => Coupon(
        id: '${m['id'] ?? ''}',
        code: '${m['code'] ?? ''}',
        title: '${m['title'] ?? ''}',
        description: '${m['description'] ?? ''}',
        discountType: '${m['discount_type'] ?? 'FLAT'}',
        discountValue: _d(m['discount_value']),
        minBookingAmount: _d(m['min_booking_amount']),
        maxDiscount: (m['max_discount'] as num?)?.toDouble(),
        startDate: DateTime.tryParse('${m['start_date'] ?? ''}'),
        endDate: DateTime.tryParse('${m['end_date'] ?? ''}'),
        usageLimit: (m['usage_limit'] as num?)?.toInt(),
        perCustomerLimit: (m['per_customer_limit'] as num?)?.toInt(),
        usedCount: _i(m['used_count']),
        isActive: _i(m['is_active'] ?? 1) == 1,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'code': code,
        'title': title,
        'description': description,
        'discount_type': discountType,
        'discount_value': discountValue,
        'min_booking_amount': minBookingAmount,
        'max_discount': maxDiscount,
        'start_date': startDate?.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'usage_limit': usageLimit,
        'per_customer_limit': perCustomerLimit,
        'used_count': usedCount,
        'is_active': isActive ? 1 : 0,
      };

  /// Pure discount calculation shared by the UI preview and unit tests.
  double discountFor(double bookingAmount) {
    if (bookingAmount <= 0) return 0;
    double discount = discountType == 'PERCENT'
        ? bookingAmount * discountValue / 100
        : discountValue;
    final cap = maxDiscount;
    if (cap != null && discount > cap) discount = cap;
    if (discount > bookingAmount) discount = bookingAmount;
    if (discount < 0) discount = 0;
    return discount;
  }
}
