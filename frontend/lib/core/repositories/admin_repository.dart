import '../database/local/servia_database.dart';

/// Admin-only reporting, provider verification and platform settings.
abstract class AdminRepository {
  Future<Map<String, Object?>> stats();
  Future<List<Map<String, Object?>>> bookingStatusCounts();
  Future<List<Map<String, Object?>>> revenueByDay();
  Future<List<Map<String, Object?>>> topServices();
  Future<List<Map<String, Object?>>> loginHistory({int limit});
  Future<List<Map<String, Object?>>> users({String? role, String? q});
  Future<String?> setUserFlags({
    required int adminUserId,
    required int userId,
    bool? active,
    bool? blocked,
  });
  Future<List<Map<String, Object?>>> providers();
  Future<String?> setProviderVerification({
    required int userId,
    required String status,
    String? note,
    required int adminUserId,
  });
  Future<List<Map<String, Object?>>> providerDocuments(int userId);
  Future<void> reviewProviderDocument({
    required String docId,
    required String status,
    String? note,
  });
  Future<List<Map<String, Object?>>> auditLogs({int limit});
  Future<String?> getSetting(String key);
  Future<void> setSetting(String key, String value);
  Future<Map<String, dynamic>> exportData();
}

class SqliteAdminRepository implements AdminRepository {
  final ServiaDatabase _db;
  const SqliteAdminRepository(this._db);

  @override
  Future<Map<String, Object?>> stats() => _db.getAdminStats();
  @override
  Future<List<Map<String, Object?>>> bookingStatusCounts() =>
      _db.getBookingStatusCounts();
  @override
  Future<List<Map<String, Object?>>> revenueByDay() => _db.getRevenueByDay();
  @override
  Future<List<Map<String, Object?>>> topServices() => _db.getTopServices();
  @override
  Future<List<Map<String, Object?>>> loginHistory({int limit = 50}) =>
      _db.getLoginHistory(limit: limit);
  @override
  Future<List<Map<String, Object?>>> users({String? role, String? q}) =>
      _db.listUsers(role: role, q: q);
  @override
  Future<String?> setUserFlags({
    required int adminUserId,
    required int userId,
    bool? active,
    bool? blocked,
  }) =>
      _db.setUserFlags(
        adminUserId: adminUserId,
        userId: userId,
        active: active,
        blocked: blocked,
      );
  @override
  Future<List<Map<String, Object?>>> providers() =>
      _db.getAllProvidersWithProfile();
  @override
  Future<String?> setProviderVerification({
    required int userId,
    required String status,
    String? note,
    required int adminUserId,
  }) =>
      _db.setProviderVerification(
          userId: userId, status: status, note: note, adminUserId: adminUserId);
  @override
  Future<List<Map<String, Object?>>> providerDocuments(int userId) =>
      _db.getProviderDocuments(userId);
  @override
  Future<void> reviewProviderDocument({
    required String docId,
    required String status,
    String? note,
  }) =>
      _db.reviewProviderDocument(docId: docId, status: status, note: note);
  @override
  Future<List<Map<String, Object?>>> auditLogs({int limit = 100}) =>
      _db.getAuditLogs(limit: limit);
  @override
  Future<String?> getSetting(String key) => _db.getSetting(key);
  @override
  Future<void> setSetting(String key, String value) =>
      _db.setSetting(key, value);
  @override
  Future<Map<String, dynamic>> exportData() => _db.exportData();
}
