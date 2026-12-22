import '../database/local/servia_database.dart';

/// Loyalty, referrals, memberships and AMC subscriptions.
abstract class BenefitsRepository {
  Future<int> loyaltyPoints(int userId);
  Future<void> addLoyaltyPoints({
    required int userId,
    required int points,
    required String type,
    String? note,
  });
  Future<List<Map<String, Object?>>> loyaltyHistory(int userId);

  Future<void> createReferral({
    required int referrerUserId,
    required String name,
    required String phone,
  });
  Future<List<Map<String, Object?>>> referrals(int userId);

  Future<void> createMembership({
    required int userId,
    required String planName,
    required double price,
    required String benefits,
  });
  Future<List<Map<String, Object?>>> memberships(int userId);

  Future<List<Map<String, Object?>>> amcPlans();
  Future<void> subscribeAmc({
    required int userId,
    required String planId,
    required String planName,
  });
  Future<List<Map<String, Object?>>> amcSubscriptions(int userId);
}

class SqliteBenefitsRepository implements BenefitsRepository {
  final ServiaDatabase _db;
  const SqliteBenefitsRepository(this._db);

  @override
  Future<int> loyaltyPoints(int userId) => _db.getLoyaltyPoints(userId);
  @override
  Future<void> addLoyaltyPoints({
    required int userId,
    required int points,
    required String type,
    String? note,
  }) =>
      _db.addLoyaltyPoints(
          userId: userId, points: points, type: type, note: note);
  @override
  Future<List<Map<String, Object?>>> loyaltyHistory(int userId) =>
      _db.getLoyaltyHistory(userId);

  @override
  Future<void> createReferral({
    required int referrerUserId,
    required String name,
    required String phone,
  }) =>
      _db.createReferral(
          referrerUserId: referrerUserId, name: name, phone: phone);
  @override
  Future<List<Map<String, Object?>>> referrals(int userId) =>
      _db.getReferrals(userId);

  @override
  Future<void> createMembership({
    required int userId,
    required String planName,
    required double price,
    required String benefits,
  }) =>
      _db.createMembership(
          userId: userId, planName: planName, price: price, benefits: benefits);
  @override
  Future<List<Map<String, Object?>>> memberships(int userId) =>
      _db.getMemberships(userId);

  @override
  Future<List<Map<String, Object?>>> amcPlans() => _db.getAmcPlans();
  @override
  Future<void> subscribeAmc({
    required int userId,
    required String planId,
    required String planName,
  }) =>
      _db.subscribeAmc(userId: userId, planId: planId, planName: planName);
  @override
  Future<List<Map<String, Object?>>> amcSubscriptions(int userId) =>
      _db.getAmcSubscriptions(userId);
}
