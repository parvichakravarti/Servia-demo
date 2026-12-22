double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

/// Loyalty points are earned at 1 point per Rs.10 of a completed booking.
class LoyaltyRules {
  static const int rupeesPerPoint = 10;
  static const int pointsPerReferral = 50;

  static int pointsForBooking(double totalAmount) {
    if (totalAmount <= 0) return 0;
    return (totalAmount / rupeesPerPoint).floor();
  }
}

class LoyaltyEntry {
  final String id;
  final int userId;
  final int points;
  final String type; // CREDIT or DEBIT
  final String note;
  final String createdAt;

  const LoyaltyEntry({
    required this.id,
    required this.userId,
    required this.points,
    required this.type,
    this.note = '',
    this.createdAt = '',
  });

  int get signedPoints => type == 'CREDIT' ? points : -points;

  factory LoyaltyEntry.fromMap(Map<String, Object?> m) => LoyaltyEntry(
        id: '${m['id'] ?? ''}',
        userId: _i(m['user_id']),
        points: _i(m['points']),
        type: '${m['type'] ?? 'CREDIT'}',
        note: '${m['note'] ?? ''}',
        createdAt: '${m['created_at'] ?? ''}',
      );
}

class Referral {
  final String id;
  final int referrerUserId;
  final String referredName;
  final String referredPhone;
  final String code;
  final String status;
  final double rewardAmount;

  const Referral({
    required this.id,
    required this.referrerUserId,
    required this.referredName,
    required this.referredPhone,
    required this.code,
    this.status = 'PENDING',
    this.rewardAmount = 100,
  });

  factory Referral.fromMap(Map<String, Object?> m) => Referral(
        id: '${m['id'] ?? ''}',
        referrerUserId: _i(m['referrer_user_id']),
        referredName: '${m['referred_name'] ?? ''}',
        referredPhone: '${m['referred_phone'] ?? ''}',
        code: '${m['code'] ?? ''}',
        status: '${m['status'] ?? 'PENDING'}',
        rewardAmount: _d(m['reward_amount']),
      );
}

class Membership {
  final String id;
  final int userId;
  final String planName;
  final String status;
  final double price;
  final String benefits;
  final String expiresAt;

  const Membership({
    required this.id,
    required this.userId,
    required this.planName,
    this.status = 'ACTIVE',
    this.price = 0,
    this.benefits = '',
    this.expiresAt = '',
  });

  bool get isActive => status == 'ACTIVE';

  factory Membership.fromMap(Map<String, Object?> m) => Membership(
        id: '${m['id'] ?? ''}',
        userId: _i(m['user_id']),
        planName: '${m['plan_name'] ?? ''}',
        status: '${m['status'] ?? 'ACTIVE'}',
        price: _d(m['price']),
        benefits: '${m['benefits'] ?? ''}',
        expiresAt: '${m['expires_at'] ?? ''}',
      );
}

class AmcPlan {
  final String id;
  final String name;
  final String description;
  final double price;
  final int durationMonths;
  final String servicesIncluded;

  const AmcPlan({
    required this.id,
    required this.name,
    this.description = '',
    required this.price,
    this.durationMonths = 12,
    this.servicesIncluded = '',
  });

  factory AmcPlan.fromMap(Map<String, Object?> m) => AmcPlan(
        id: '${m['id'] ?? ''}',
        name: '${m['name'] ?? ''}',
        description: '${m['description'] ?? ''}',
        price: _d(m['price']),
        durationMonths: _i(m['duration_months']),
        servicesIncluded: '${m['services_included'] ?? ''}',
      );
}

class AmcSubscription {
  final String id;
  final int userId;
  final String planId;
  final String planName;
  final String status;
  final String endDate;

  const AmcSubscription({
    required this.id,
    required this.userId,
    required this.planId,
    required this.planName,
    this.status = 'ACTIVE',
    this.endDate = '',
  });

  factory AmcSubscription.fromMap(Map<String, Object?> m) => AmcSubscription(
        id: '${m['id'] ?? ''}',
        userId: _i(m['user_id']),
        planId: '${m['plan_id'] ?? ''}',
        planName: '${m['plan_name'] ?? ''}',
        status: '${m['status'] ?? 'ACTIVE'}',
        endDate: '${m['end_date'] ?? ''}',
      );
}
