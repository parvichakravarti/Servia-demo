import '../database/local/servia_database.dart';
import '../models/app_user.dart';

/// Authentication and account-management contract used by the session layer.
abstract class AuthRepository {
  Future<bool> hasAdmin();

  Future<String?> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String role,
    String? username,
  });

  Future<String?> adminCreateUser({
    required int adminUserId,
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String role,
    String? username,
  });

  Future<AppUser?> login({
    required String usernameOrPhone,
    required String password,
    String? expectedRole,
  });

  Future<AppUser?> restoreSession(String token);

  Future<void> logout(String token);

  Future<String?> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  });

  Future<String?> adminResetPassword({
    required int adminUserId,
    required int targetUserId,
    required String newPassword,
  });
}

class SqliteAuthRepository implements AuthRepository {
  final ServiaDatabase _db;
  const SqliteAuthRepository(this._db);

  @override
  Future<bool> hasAdmin() => _db.hasAdmin();

  @override
  Future<String?> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String role,
    String? username,
  }) =>
      _db.createAccount(
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        role: role,
        username: username,
      );

  @override
  Future<String?> adminCreateUser({
    required int adminUserId,
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String role,
    String? username,
  }) =>
      _db.adminCreateUser(
        adminUserId: adminUserId,
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        role: role,
        username: username,
      );

  @override
  Future<AppUser?> login({
    required String usernameOrPhone,
    required String password,
    String? expectedRole,
  }) async {
    final row = await _db.login(
      phone: usernameOrPhone,
      password: password,
      expectedRole: expectedRole,
    );
    if (row == null) return null;
    return AppUser.fromMap(row);
  }

  @override
  Future<AppUser?> restoreSession(String token) async {
    final s = await _db.getSession(token);
    if (s == null) return null;
    return AppUser(
      id: (s['user_id'] as num).toInt(),
      fullName: '${s['full_name'] ?? ''}',
      phone: '${s['phone'] ?? ''}',
      email: '${s['email'] ?? ''}',
      role: '${s['user_role'] ?? ''}',
      username: '${s['username'] ?? ''}',
      isActive: (s['is_active'] as num?)?.toInt() != 0,
      isBlocked: (s['is_blocked'] as num?)?.toInt() == 1,
      profilePhoto: s['profile_photo']?.toString(),
      sessionToken: token,
    );
  }

  @override
  Future<void> logout(String token) => _db.logout(token);

  @override
  Future<String?> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) =>
      _db.changePassword(
        userId: userId,
        oldPassword: oldPassword,
        newPassword: newPassword,
      );

  @override
  Future<String?> adminResetPassword({
    required int adminUserId,
    required int targetUserId,
    required String newPassword,
  }) =>
      _db.adminResetPassword(
        adminUserId: adminUserId,
        targetUserId: targetUserId,
        newPassword: newPassword,
      );
}
