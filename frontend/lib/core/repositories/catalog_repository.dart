import '../database/local/servia_database.dart';
import '../models/coupon.dart';
import '../models/service.dart';

/// Categories, services, addresses, favourites and coupons.
abstract class CatalogRepository {
  Future<List<ServiceCategory>> categories({bool activeOnly = false});
  Future<List<ServiceItem>> services(
      {String? category, bool activeOnly = false, String? q});
  Future<void> upsertCategory(Map<String, Object?> row);
  Future<void> deleteCategory(String id);
  Future<void> upsertService(Map<String, Object?> row);
  Future<void> deleteService(String id);

  Future<List<Coupon>> coupons({bool activeOnly = false});
  Future<Map<String, Object?>> validateCoupon(
      String code, double bookingAmount, int? userId);
  Future<void> upsertCoupon(Map<String, Object?> row);
  Future<void> deleteCoupon(String id);

  Future<List<Map<String, Object?>>> addresses(int userId);
  Future<void> saveAddress(Map<String, Object?> row);
  Future<void> deleteAddress(String id);
  Future<void> setDefaultAddress(int userId, String id);

  Future<void> toggleFavorite({
    required int userId,
    required String itemType,
    required String itemId,
    String? name,
  });
  Future<List<Map<String, Object?>>> favorites(int userId, {String? type});
  Future<void> addRecentlyViewed(int userId, String serviceId);
  Future<List<Map<String, Object?>>> recentlyViewed(int userId);
}

class SqliteCatalogRepository implements CatalogRepository {
  final ServiaDatabase _db;
  const SqliteCatalogRepository(this._db);

  @override
  Future<List<ServiceCategory>> categories({bool activeOnly = false}) async {
    final rows = await _db.getCategories(activeOnly: activeOnly);
    return rows.map(ServiceCategory.fromMap).toList();
  }

  @override
  Future<List<ServiceItem>> services(
      {String? category, bool activeOnly = false, String? q}) async {
    final rows =
        await _db.getServices(category: category, activeOnly: activeOnly, q: q);
    return rows.map(ServiceItem.fromMap).toList();
  }

  @override
  Future<void> upsertCategory(Map<String, Object?> row) =>
      _db.upsertCategory(row);
  @override
  Future<void> deleteCategory(String id) => _db.deleteCategory(id);
  @override
  Future<void> upsertService(Map<String, Object?> row) =>
      _db.upsertService(row);
  @override
  Future<void> deleteService(String id) => _db.deleteService(id);

  @override
  Future<List<Coupon>> coupons({bool activeOnly = false}) async {
    final rows = await _db.getCoupons(activeOnly: activeOnly);
    return rows.map(Coupon.fromMap).toList();
  }

  @override
  Future<Map<String, Object?>> validateCoupon(
      String code, double bookingAmount, int? userId) async {
    final r = await _db.validateCoupon(code, bookingAmount, userId);
    return r ?? {'ok': 0, 'error': 'Invalid coupon code.'};
  }

  @override
  Future<void> upsertCoupon(Map<String, Object?> row) => _db.upsertCoupon(row);
  @override
  Future<void> deleteCoupon(String id) => _db.deleteCoupon(id);

  @override
  Future<List<Map<String, Object?>>> addresses(int userId) =>
      _db.getAddresses(userId);
  @override
  Future<void> saveAddress(Map<String, Object?> row) => _db.saveAddress(row);
  @override
  Future<void> deleteAddress(String id) => _db.deleteAddress(id);
  @override
  Future<void> setDefaultAddress(int userId, String id) =>
      _db.setDefaultAddress(userId, id);

  @override
  Future<void> toggleFavorite({
    required int userId,
    required String itemType,
    required String itemId,
    String? name,
  }) =>
      _db.toggleFavorite(
          userId: userId, itemType: itemType, itemId: itemId, name: name);
  @override
  Future<List<Map<String, Object?>>> favorites(int userId, {String? type}) =>
      _db.getFavorites(userId, type: type);
  @override
  Future<void> addRecentlyViewed(int userId, String serviceId) =>
      _db.addRecentlyViewed(userId, serviceId);
  @override
  Future<List<Map<String, Object?>>> recentlyViewed(int userId) =>
      _db.getRecentlyViewed(userId);
}
