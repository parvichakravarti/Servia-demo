double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

class ProviderProfile {
  final int userId;
  final String displayName;
  final String phone;
  final int experienceYears;
  final String bio;
  final String serviceArea;
  final String verificationStatus;
  final bool isAvailable;
  final double rating;

  const ProviderProfile({
    required this.userId,
    required this.displayName,
    this.phone = '',
    this.experienceYears = 0,
    this.bio = '',
    this.serviceArea = '',
    this.verificationStatus = 'PENDING',
    this.isAvailable = false,
    this.rating = 0,
  });

  bool get isApproved => verificationStatus == 'APPROVED';
  bool get canReceiveJobs => isApproved && isAvailable;

  factory ProviderProfile.fromMap(Map<String, Object?> m) => ProviderProfile(
        userId: _i(m['user_id']),
        displayName: '${m['display_name'] ?? ''}',
        phone: '${m['phone'] ?? ''}',
        experienceYears: _i(m['experience_years']),
        bio: '${m['bio'] ?? ''}',
        serviceArea: '${m['service_area'] ?? ''}',
        verificationStatus: '${m['verification_status'] ?? 'PENDING'}',
        isAvailable: _i(m['is_available']) == 1,
        rating: _d(m['rating']),
      );
}

class Review {
  final String id;
  final String bookingId;
  final int? customerUserId;
  final String customerName;
  final int? providerUserId;
  final String providerName;
  final String serviceName;
  final int rating;
  final String comment;
  final String createdAt;

  const Review({
    required this.id,
    required this.bookingId,
    this.customerUserId,
    this.customerName = '',
    this.providerUserId,
    this.providerName = '',
    this.serviceName = '',
    required this.rating,
    this.comment = '',
    this.createdAt = '',
  });

  factory Review.fromMap(Map<String, Object?> m) => Review(
        id: '${m['id'] ?? ''}',
        bookingId: '${m['booking_id'] ?? ''}',
        customerUserId: (m['customer_user_id'] as num?)?.toInt(),
        customerName: '${m['customer_name'] ?? ''}',
        providerUserId: (m['provider_user_id'] as num?)?.toInt(),
        providerName: '${m['provider_name'] ?? ''}',
        serviceName: '${m['service_name'] ?? ''}',
        rating: _i(m['rating']),
        comment: '${m['comment'] ?? ''}',
        createdAt: '${m['created_at'] ?? ''}',
      );
}

/// Demo earning entry for a completed booking (15% platform fee).
class ProviderEarning {
  static const double commissionRate = 0.15;

  final String id;
  final int providerUserId;
  final String bookingId;
  final double amount;
  final double commissionAmount;
  final double netAmount;
  final String status;
  final String createdAt;

  const ProviderEarning({
    required this.id,
    required this.providerUserId,
    required this.bookingId,
    required this.amount,
    required this.commissionAmount,
    required this.netAmount,
    this.status = 'EARNED',
    this.createdAt = '',
  });

  factory ProviderEarning.fromMap(Map<String, Object?> m) => ProviderEarning(
        id: '${m['id'] ?? ''}',
        providerUserId: _i(m['provider_user_id']),
        bookingId: '${m['booking_id'] ?? ''}',
        amount: _d(m['amount']),
        commissionAmount: _d(m['commission_amount']),
        netAmount: _d(m['net_amount']),
        status: '${m['status'] ?? 'EARNED'}',
        createdAt: '${m['created_at'] ?? ''}',
      );
}
