double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

/// Lifecycle status of a booking in `bookings_v2`.
class Booking {
  final String id;
  final String bookingNumber;
  final int? customerUserId;
  final String customerName;
  final String customerPhone;
  final int? providerUserId;
  final String? providerName;
  final String serviceId;
  final String serviceName;
  final String categoryName;
  final double price;
  final double discountAmount;
  final double taxAmount;
  final double totalAmount;
  final String addressText;
  final String scheduledDate;
  final String scheduledSlot;
  final String? instructions;
  final String status;
  final String paymentStatus;
  final String? paymentMethod;
  final String? couponCode;
  final String? otpCode;
  final int rescheduleCount;
  final String createdAt;

  const Booking({
    required this.id,
    required this.bookingNumber,
    this.customerUserId,
    required this.customerName,
    required this.customerPhone,
    this.providerUserId,
    this.providerName,
    required this.serviceId,
    required this.serviceName,
    required this.categoryName,
    required this.price,
    this.discountAmount = 0,
    this.taxAmount = 0,
    required this.totalAmount,
    this.addressText = '',
    required this.scheduledDate,
    required this.scheduledSlot,
    this.instructions,
    required this.status,
    this.paymentStatus = 'PENDING',
    this.paymentMethod,
    this.couponCode,
    this.otpCode,
    this.rescheduleCount = 0,
    this.createdAt = '',
  });

  static const terminalStatuses = {'COMPLETED', 'CANCELLED', 'REJECTED'};

  bool get isActive => !terminalStatuses.contains(status);
  bool get isCompleted => status == 'COMPLETED';
  bool get isPaid => paymentStatus == 'PAID';
  bool get canCancel => status != 'COMPLETED' && status != 'CANCELLED';
  bool get canReschedule =>
      !terminalStatuses.contains(status) && rescheduleCount < 2;

  factory Booking.fromMap(Map<String, Object?> m) => Booking(
        id: '${m['id'] ?? ''}',
        bookingNumber: '${m['booking_number'] ?? ''}',
        customerUserId: (m['customer_user_id'] as num?)?.toInt(),
        customerName: '${m['customer_name'] ?? ''}',
        customerPhone: '${m['customer_phone'] ?? ''}',
        providerUserId: (m['provider_user_id'] as num?)?.toInt(),
        providerName: m['provider_name']?.toString(),
        serviceId: '${m['service_id'] ?? ''}',
        serviceName: '${m['service_name'] ?? ''}',
        categoryName: '${m['category_name'] ?? ''}',
        price: _d(m['price']),
        discountAmount: _d(m['discount_amount']),
        taxAmount: _d(m['tax_amount']),
        totalAmount: _d(m['total_amount']),
        addressText: '${m['address_text'] ?? ''}',
        scheduledDate: '${m['scheduled_date'] ?? ''}',
        scheduledSlot: '${m['scheduled_slot'] ?? ''}',
        instructions: m['instructions']?.toString(),
        status: '${m['status'] ?? 'REQUESTED'}',
        paymentStatus: '${m['payment_status'] ?? 'PENDING'}',
        paymentMethod: m['payment_method']?.toString(),
        couponCode: m['coupon_code']?.toString(),
        otpCode: m['otp_code']?.toString(),
        rescheduleCount: _i(m['reschedule_count']),
        createdAt: '${m['created_at'] ?? ''}',
      );
}

/// Price, coupon discount, tax and total for a booking. Pure logic so the
/// checkout UI and unit tests use exactly the same calculation.
class BookingQuote {
  static const double defaultTaxRate = 0.18;

  final double price;
  final double discount;
  final double taxRate;

  const BookingQuote({
    required this.price,
    this.discount = 0,
    this.taxRate = defaultTaxRate,
  });

  double get taxableAmount {
    final v = price - discount;
    return v < 0 ? 0 : v;
  }

  double get tax {
    final v = taxableAmount * taxRate;
    return v < 0 ? 0 : v;
  }

  double get total {
    final v = taxableAmount + tax;
    return v < 0 ? 0 : v;
  }

  factory BookingQuote.calculate({
    required double price,
    double discount = 0,
    double taxRate = defaultTaxRate,
  }) {
    final safePrice = price < 0 ? 0.0 : price;
    var safeDiscount = discount < 0 ? 0.0 : discount;
    if (safeDiscount > safePrice) safeDiscount = safePrice;
    return BookingQuote(
        price: safePrice, discount: safeDiscount, taxRate: taxRate);
  }
}
