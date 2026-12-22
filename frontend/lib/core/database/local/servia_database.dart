import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

part 'servia_database_growth.dart';
part 'servia_database_ops.dart';

class ServiaDatabase {
  ServiaDatabase._();
  static final instance = ServiaDatabase._();
  Database? _db;
  final _uuid = const Uuid();

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final dbPath = kIsWeb
        ? 'servia_local.db'
        : p.join(await getDatabasesPath(), 'servia_local.db');
    return openDatabase(
      dbPath,
      version: 5,
      onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) async {
        await _createBase(d);
        await _runAssetMigration(d, 'assets/database/V2__servia_workflows.sql');
        await _runAssetMigration(d, 'assets/database/V3__servia_complete.sql');
        await _runAssetMigration(d, 'assets/database/V4__servia_growth.sql');
        await _seed(d);
      },
      onUpgrade: (d, old, neu) async {
        if (old < 2) await _createUsersTable(d);
        if (old < 3) {
          await _runAssetMigration(
              d, 'assets/database/V2__servia_workflows.sql');
        }
        if (old < 4) {
          await _runAssetMigration(
              d, 'assets/database/V3__servia_complete.sql');
          await _seed(d);
        }
        if (old < 5) {
          await _runAssetMigration(
              d, 'assets/database/V4__servia_growth.sql');
        }
      },
    );
  }

  Future<void> _createBase(Database d) async {
    await d.execute(
        'CREATE TABLE IF NOT EXISTS bookings(id TEXT PRIMARY KEY, service_name TEXT, category TEXT, price REAL, slot TEXT, address TEXT, status TEXT, sync_status TEXT, created_at TEXT)');
    await d.execute(
        'CREATE TABLE IF NOT EXISTS outbox(id TEXT PRIMARY KEY, event_type TEXT, payload TEXT, created_at TEXT, attempts INTEGER DEFAULT 0)');
    await d.execute(
        'CREATE TABLE IF NOT EXISTS saved_addresses(id TEXT PRIMARY KEY, label TEXT, address TEXT, is_default INTEGER DEFAULT 0)');
    await d.execute(
        'CREATE TABLE IF NOT EXISTS favorites(service_id TEXT PRIMARY KEY)');
    await _createUsersTable(d);
  }

  Future<void> _createUsersTable(Database d) async {
    await d.execute('''CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      full_name TEXT NOT NULL,
      phone TEXT NOT NULL UNIQUE,
      email TEXT,
      password_hash TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'customer',
      created_at TEXT NOT NULL
    )''');
  }

  Future<void> _runAssetMigration(Database d, String asset) async {
    final sql = await rootBundle.loadString(asset);
    final lines = <String>[];
    for (final raw in sql.split('\n')) {
      final t = raw.trim();
      if (t.startsWith('--') || t.isEmpty) continue;
      lines.add(raw);
    }
    for (final statement in lines.join('\n').split(';')) {
      final trimmed = statement.trim();
      if (trimmed.isEmpty) continue;
      try {
        await d.execute(trimmed);
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('duplicate column') ||
            msg.contains('already exists')) {
          continue;
        }
        rethrow;
      }
    }
  }

  String _now() => DateTime.now().toIso8601String();
  String newId() => _uuid.v4();
  String bookingNumber() {
    final n = DateTime.now().millisecondsSinceEpoch % 1000000;
    return 'SRV-${n.toString().padLeft(6, '0')}';
  }

  String _salt([int len = 16]) {
    final r = Random.secure();
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return List.generate(len, (_) => chars[r.nextInt(chars.length)]).join();
  }

  String hashPassword(String password, String salt) {
    // Iterative SHA-256 with per-user salt (local hardening). Not a replacement for server-side Argon2/bcrypt.
    var bytes = utf8.encode('$salt:$password');
    Digest digest = sha256.convert(bytes);
    for (var i = 0; i < 5000; i++) {
      digest = sha256.convert(<int>[...digest.bytes, ...utf8.encode(salt)]);
    }
    return digest.toString();
  }

  bool verifyPassword(String password, String salt, String hash) {
    if (salt.isEmpty) {
      // legacy unsalted sha256 from earlier versions
      return sha256.convert(utf8.encode(password)).toString() == hash;
    }
    return hashPassword(password, salt) == hash;
  }

  Future<void> _audit(int? actorUserId, String? actorRole, String action,
      String entityType, String? entityId, String details) async {
    final db = await database;
    await db.insert('audit_logs_v2', {
      'id': newId(),
      'actor_user_id': actorUserId,
      'actor_role': actorRole,
      'action': action,
      'entity_type': entityType,
      'entity_id': entityId,
      'details': details,
      'created_at': _now(),
    });
  }

  Future<void> _notify(
      {int? userId,
      String? role,
      required String title,
      required String body,
      String type = 'general',
      String? data}) async {
    final db = await database;
    // Respect per-user notification preferences for targeted notifications.
    // Users without an explicit preference receive every type (default on).
    if (userId != null) {
      try {
        final pref = await db.query('notification_preferences',
            where: 'user_id = ? AND type = ?',
            whereArgs: [userId, type],
            limit: 1);
        if (pref.isNotEmpty && (pref.first['enabled'] as num?)?.toInt() == 0) {
          return;
        }
      } catch (_) {
        // Preferences table may not exist on very old DBs mid-migration.
      }
    }
    await db.insert('notifications_v2', {
      'id': newId(),
      'user_id': userId,
      'role': role,
      'title': title,
      'body': body,
      'type': type,
      'is_read': 0,
      'data': data,
      'created_at': _now(),
    });
  }

  Future<bool> _isAdmin(DatabaseExecutor db, int userId) async {
    final rows = await db.query('users',
        where: 'id = ? AND role = ? AND is_active = 1 AND is_blocked = 0',
        whereArgs: [userId, 'admin'],
        limit: 1);
    return rows.isNotEmpty;
  }

  /// Adds a system event line to a booking's chat thread (created lazily).
  /// Used for quotes, disputes and other milestone events.
  Future<void> _addSystemChatMessage(String bookingId, String text) async {
    try {
      final db = await database;
      final booking = await getBookingById(bookingId);
      if (booking == null) return;
      final customerId = (booking['customer_user_id'] as num?)?.toInt();
      final providerId = (booking['provider_user_id'] as num?)?.toInt();
      if (customerId == null || providerId == null) return;
      final conv = await getOrCreateConversation(
          bookingId: bookingId,
          customerUserId: customerId,
          providerUserId: providerId);
      await db.insert('chat_messages', {
        'id': newId(),
        'conversation_id': conv['id'],
        'sender_user_id': null,
        'sender_role': 'system',
        'message': text,
        'message_type': 'system',
        'is_read': 1,
        'created_at': _now(),
      });
    } catch (_) {
      // System chat lines are best-effort and must never break the workflow.
    }
  }

  Future<void> _seed(Database d) async {
    // No demo user accounts are seeded. Every account (customer, provider or the
    // first administrator) must be created explicitly from the login screen.
    final catCount = Sqflite.firstIntValue(
            await d.rawQuery('SELECT COUNT(*) FROM service_categories')) ??
        0;
    if (catCount == 0) {
      final now = _now();
      final cats = [
        {
          'id': 'cat-ac',
          'name': 'AC & Appliances',
          'description': 'Cooling and appliance care',
          'icon': 'ac_unit',
          'sort_order': 1
        },
        {
          'id': 'cat-clean',
          'name': 'Cleaning & Pest',
          'description': 'Home cleaning and pest control',
          'icon': 'cleaning_services',
          'sort_order': 2
        },
        {
          'id': 'cat-elec',
          'name': 'Electrician & Plumbing',
          'description': 'Repairs and installations',
          'icon': 'electrical_services',
          'sort_order': 3
        },
        {
          'id': 'cat-beauty',
          'name': 'Salon & Beauty',
          'description': 'At-home grooming',
          'icon': 'spa',
          'sort_order': 4
        },
        {
          'id': 'cat-paint',
          'name': 'Painting & Carpentry',
          'description': 'Home improvement',
          'icon': 'format_paint',
          'sort_order': 5
        },
      ];
      for (final c in cats) {
        await d.insert(
            'service_categories', {...c, 'is_active': 1, 'created_at': now});
      }
      final svcs = [
        {
          'id': 'svc-ac',
          'category_id': 'cat-ac',
          'category_name': 'AC & Appliances',
          'name': 'AC Deep Cleaning & Service',
          'description':
              'Deep indoor-unit cleaning, filter wash, cooling inspection and basic performance check.',
          'price': 599.0,
          'duration_minutes': 45,
          'warranty': '30 days',
          'inclusions': 'Filter wash,coil cleaning,performance check',
          'exclusions': 'Spare parts,gas refill',
          'rating': 4.9,
          'review_count': 1420
        },
        {
          'id': 'svc-ro',
          'category_id': 'cat-ac',
          'category_name': 'AC & Appliances',
          'name': 'RO Water Purifier Service',
          'description':
              'Filter inspection, cleaning and purifier health check.',
          'price': 449.0,
          'duration_minutes': 40,
          'warranty': '30 days',
          'inclusions': 'Filter check,cleaning',
          'exclusions': 'Replacement filters',
          'rating': 4.7,
          'review_count': 740
        },
        {
          'id': 'svc-sofa',
          'category_id': 'cat-clean',
          'category_name': 'Cleaning & Pest',
          'name': 'Sofa & Carpet Deep Cleaning',
          'description':
              'Professional shampoo cleaning for sofas, carpets and fabric upholstery.',
          'price': 899.0,
          'duration_minutes': 90,
          'warranty': '7 days',
          'inclusions': 'Shampoo cleaning,vacuuming',
          'exclusions': 'Stain removal guarantee',
          'rating': 4.8,
          'review_count': 980
        },
        {
          'id': 'svc-pest',
          'category_id': 'cat-clean',
          'category_name': 'Cleaning & Pest',
          'name': 'Full Home Pest Control',
          'description':
              'Home treatment by trained professionals with service guidance.',
          'price': 1199.0,
          'duration_minutes': 60,
          'warranty': '30 days',
          'inclusions': 'Spray treatment,guidance',
          'exclusions': 'Severe infestation structural work',
          'rating': 4.9,
          'review_count': 512
        },
        {
          'id': 'svc-elec',
          'category_id': 'cat-elec',
          'category_name': 'Electrician & Plumbing',
          'name': 'Expert Electrician',
          'description':
              'Verified electrician for wiring, switches, fans and fixture installation.',
          'price': 249.0,
          'duration_minutes': 30,
          'warranty': '15 days',
          'inclusions': 'Inspection,minor fix',
          'exclusions': 'Parts cost',
          'rating': 4.9,
          'review_count': 2310
        },
        {
          'id': 'svc-plumb',
          'category_id': 'cat-elec',
          'category_name': 'Electrician & Plumbing',
          'name': 'Plumbing & Leakage Repair',
          'description':
              'Tap, pipe, drainage and leakage inspection with upfront estimate.',
          'price': 299.0,
          'duration_minutes': 30,
          'warranty': '15 days',
          'inclusions': 'Inspection,minor repair',
          'exclusions': 'Major pipe replacement',
          'rating': 4.8,
          'review_count': 860
        },
        {
          'id': 'svc-salon',
          'category_id': 'cat-beauty',
          'category_name': 'Salon & Beauty',
          'name': 'Salon at Home for Women',
          'description': 'Professional beauty services at home.',
          'price': 699.0,
          'duration_minutes': 60,
          'warranty': 'N/A',
          'inclusions': 'Selected salon service',
          'exclusions': 'Premium products add-on',
          'rating': 4.8,
          'review_count': 640
        },
        {
          'id': 'svc-paint',
          'category_id': 'cat-paint',
          'category_name': 'Painting & Carpentry',
          'name': 'Wall Painting Consultation',
          'description': 'Painting estimate and wall inspection.',
          'price': 199.0,
          'duration_minutes': 45,
          'warranty': 'N/A',
          'inclusions': 'Inspection,estimate',
          'exclusions': 'Actual painting cost',
          'rating': 4.6,
          'review_count': 210
        },
      ];
      for (final s in svcs) {
        await d.insert('services', {
          ...s,
          'availability': 'Available',
          'is_active': 1,
          'created_at': now,
          'updated_at': now
        });
      }
      await d.insert('coupons_v2', {
        'id': newId(),
        'code': 'WELCOME50',
        'title': 'Welcome Offer',
        'description': 'Flat 50 off on first booking',
        'discount_type': 'FLAT',
        'discount_value': 50.0,
        'min_booking_amount': 299.0,
        'max_discount': 50.0,
        'start_date': now,
        'end_date':
            DateTime.now().add(const Duration(days: 365)).toIso8601String(),
        'usage_limit': 1000,
        'per_customer_limit': 1,
        'used_count': 0,
        'is_active': 1,
        'created_at': now
      });
      await d.insert('coupons_v2', {
        'id': newId(),
        'code': 'SERVIA10',
        'title': '10% off',
        'description': '10% off up to 200',
        'discount_type': 'PERCENT',
        'discount_value': 10.0,
        'min_booking_amount': 499.0,
        'max_discount': 200.0,
        'start_date': now,
        'end_date':
            DateTime.now().add(const Duration(days: 365)).toIso8601String(),
        'usage_limit': 5000,
        'per_customer_limit': 5,
        'used_count': 0,
        'is_active': 1,
        'created_at': now
      });
      await d.insert('amc_plans', {
        'id': newId(),
        'name': 'Basic Home Care AMC',
        'description': '2 AC services + 1 plumbing visit',
        'price': 2499.0,
        'duration_months': 12,
        'services_included': 'AC service, plumbing inspection',
        'is_active': 1,
        'created_at': now
      });
      await d.insert('app_settings_v2',
          {'key': 'demo_mode', 'value': 'true', 'updated_at': now});
      await d.insert('app_settings_v2', {
        'key': 'support_email',
        'value': 'support@servia.local',
        'updated_at': now
      });
    }
  }

  // ---------- AUTH ----------
  Future<bool> hasAdmin() async {
    final db = await database;
    return (await db.query('users',
            where: 'role = ?', whereArgs: ['admin'], limit: 1))
        .isNotEmpty;
  }

  Future<String?> createAccount(
      {required String fullName,
      required String phone,
      required String email,
      required String password,
      required String role,
      String? username}) {
    return _createAccount(
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        role: role,
        username: username,
        bypassAdminCheck: false);
  }

  Future<String?> adminCreateUser(
      {required int adminUserId,
      required String fullName,
      required String phone,
      required String email,
      required String password,
      required String role,
      String? username}) async {
    final db = await database;
    final actor = await db.query('users',
        where: 'id = ? AND role = ?',
        whereArgs: [adminUserId, 'admin'],
        limit: 1);
    if (actor.isEmpty) return 'Only an administrator can create users.';
    return _createAccount(
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        role: role,
        username: username,
        bypassAdminCheck: true);
  }

  Future<String?> _createAccount(
      {required String fullName,
      required String phone,
      required String email,
      required String password,
      required String role,
      String? username,
      required bool bypassAdminCheck}) async {
    final db = await database;
    if (!const ['customer', 'provider', 'admin'].contains(role)) {
      return 'Unsupported account type.';
    }
    if (fullName.trim().length < 2) return 'Please enter your full name.';
    if (phone.trim().length < 10) return 'Please enter a valid phone number.';
    if (password.length < 6) return 'Password must be at least 6 characters.';
    final uname = (username == null || username.trim().isEmpty)
        ? phone.trim()
        : username.trim().toLowerCase();
    if (uname.length < 3) return 'Username must be at least 3 characters.';
    if (uname.contains(' ')) return 'Username cannot contain spaces.';
    final existingU = await db.query('users',
        where: 'username = ?', whereArgs: [uname], limit: 1);
    if (existingU.isNotEmpty) {
      return 'Username already exists. Please choose another.';
    }
    final existingP = await db.query('users',
        where: 'phone = ?', whereArgs: [phone.trim()], limit: 1);
    if (existingP.isNotEmpty) {
      return 'An account with this phone number already exists.';
    }
    if (!bypassAdminCheck && role == 'admin' && await hasAdmin()) {
      return 'An administrator account already exists. Only the first administrator can be created here.';
    }
    final salt = _salt();
    final now = _now();
    final userUuid = newId();
    try {
      final id = await db.insert('users', {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'email': email.trim().isEmpty ? null : email.trim(),
        'password_hash': hashPassword(password, salt),
        'password_salt': salt,
        'role': role,
        'username': uname,
        'uuid': userUuid,
        'is_active': 1,
        'is_blocked': 0,
        'created_at': now,
        'updated_at': now,
      });
      if (role == 'customer') {
        await db.insert('customers', {
          'user_id': id,
          'uuid': userUuid,
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'email': email.trim(),
          'city': 'Gurgaon',
          'created_at': now
        });
        await db.insert('addresses', {
          'id': newId(),
          'user_id': id,
          'label': 'Home',
          'line1': 'Gurgaon',
          'city': 'Gurgaon',
          'state': 'Haryana',
          'pincode': '',
          'is_default': 1,
          'created_at': now,
          'updated_at': now
        });
      } else if (role == 'provider') {
        await db.insert('provider_profiles', {
          'user_id': id,
          'display_name': fullName.trim(),
          'phone': phone.trim(),
          'experience_years': 0,
          'bio': '',
          'service_area': 'Gurgaon',
          'verification_status': 'PENDING',
          'is_available': 0,
          'rating': 0,
          'created_at': now
        });
      }
      await _audit(id, role, 'account_created', 'user', '$id',
          'Account created for $uname');
      return null;
    } catch (e) {
      return 'Unable to create account: $e';
    }
  }

  Future<Map<String, Object?>?> login(
      {required String phone,
      required String password,
      String? expectedRole}) async {
    final db = await database;
    final key = phone.trim().toLowerCase();
    final rows = await db.query('users',
        where: 'username = ? OR phone = ?',
        whereArgs: [key, phone.trim()],
        limit: 1);
    if (rows.isEmpty) {
      await _loginHistory(null, key, null, false, 'Account not found');
      return null;
    }
    final user = rows.first;
    final ok = verifyPassword(
        password,
        (user['password_salt'] ?? '').toString(),
        (user['password_hash'] ?? '').toString());
    if (!ok) {
      await _loginHistory(user['id'] as int?, key, user['role']?.toString(),
          false, 'Invalid password');
      return null;
    }
    final actualRole = '${user['role']}';
    if (expectedRole != null &&
        expectedRole.isNotEmpty &&
        actualRole != expectedRole) {
      await _loginHistory(user['id'] as int?, key, actualRole, false,
          'Role mismatch: tried $expectedRole');
      final label = actualRole.isEmpty
          ? actualRole
          : '${actualRole[0].toUpperCase()}${actualRole.substring(1)}';
      throw Exception(
          'This account is registered as $label. Please use the $label login instead.');
    }
    if ((user['is_blocked'] as int? ?? 0) == 1) {
      await _loginHistory(
          user['id'] as int?, key, user['role']?.toString(), false, 'Blocked');
      throw Exception('Your account is blocked. Contact support.');
    }
    if ((user['is_active'] as int? ?? 1) == 0) {
      await _loginHistory(
          user['id'] as int?, key, user['role']?.toString(), false, 'Inactive');
      throw Exception('Your account is inactive.');
    }
    final now = _now();
    final sessionId = newId();
    final token = newId();
    final expires =
        DateTime.now().add(const Duration(days: 7)).toIso8601String();
    await db.insert('sessions', {
      'id': sessionId,
      'user_id': user['id'],
      'token': token,
      'role': user['role'],
      'created_at': now,
      'expires_at': expires,
      'is_active': 1,
      'device_info': kIsWeb ? 'web' : 'device'
    });
    await db.update('users', {'last_login_at': now, 'updated_at': now},
        where: 'id = ?', whereArgs: [user['id']]);
    await _loginHistory(user['id'] as int?, key, user['role']?.toString(), true,
        'Login success');
    final fresh = await db.query('users',
        where: 'id = ?', whereArgs: [user['id']], limit: 1);
    return {...fresh.first, 'session_token': token, 'session_id': sessionId};
  }

  Future<void> _loginHistory(int? userId, String username, String? role,
      bool success, String message) async {
    await (await database).insert('login_history', {
      'id': newId(),
      'user_id': userId,
      'username': username,
      'role': role,
      'success': success ? 1 : 0,
      'message': message,
      'created_at': _now()
    });
  }

  Future<Map<String, Object?>?> getSession(String token) async {
    final db = await database;
    final rows = await db.rawQuery(
        '''SELECT s.*, u.full_name, u.phone, u.email, u.role as user_role, u.username, u.is_active, u.is_blocked, u.profile_photo
      FROM sessions s JOIN users u ON u.id = s.user_id WHERE s.token = ? AND s.is_active = 1 LIMIT 1''',
        [token]);
    if (rows.isEmpty) return null;
    final s = rows.first;
    if (DateTime.tryParse('${s['expires_at']}')?.isBefore(DateTime.now()) ??
        true) {
      await db.update('sessions', {'is_active': 0},
          where: 'id = ?', whereArgs: [s['id']]);
      return null;
    }
    if ((s['is_blocked'] as int? ?? 0) == 1 ||
        (s['is_active'] as int? ?? 1) == 0) {
      return null;
    }
    return s;
  }

  Future<void> logout(String token) async {
    await (await database).update('sessions', {'is_active': 0},
        where: 'token = ?', whereArgs: [token]);
  }

  Future<String?> changePassword(
      {required int userId,
      required String oldPassword,
      required String newPassword}) async {
    final db = await database;
    final rows =
        await db.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    if (rows.isEmpty) return 'User not found.';
    final user = rows.first;
    final ok = verifyPassword(
        oldPassword,
        (user['password_salt'] ?? '').toString(),
        (user['password_hash'] ?? '').toString());
    if (!ok) return 'Current password is incorrect.';
    final salt = _salt();
    await db.update(
        'users',
        {
          'password_hash': hashPassword(newPassword, salt),
          'password_salt': salt,
          'updated_at': _now()
        },
        where: 'id = ?',
        whereArgs: [userId]);
    await _audit(userId, '${user['role']}', 'password_changed', 'user',
        '$userId', 'Password changed');
    return null;
  }

  Future<void> updateProfile(
      {required int userId,
      required String fullName,
      required String email,
      String? phone,
      String? profilePhoto}) async {
    final db = await database;
    final data = <String, Object?>{
      'full_name': fullName.trim(),
      'email': email.trim(),
      'updated_at': _now()
    };
    if (phone != null && phone.trim().isNotEmpty) data['phone'] = phone.trim();
    if (profilePhoto != null) data['profile_photo'] = profilePhoto;
    await db.update('users', data, where: 'id = ?', whereArgs: [userId]);
    await db.update(
        'customers',
        {
          'full_name': fullName.trim(),
          'email': email.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim()
        },
        where: 'user_id = ?',
        whereArgs: [userId]);
    await db.update(
        'provider_profiles',
        {
          'display_name': fullName.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim()
        },
        where: 'user_id = ?',
        whereArgs: [userId]);
  }

  Future<List<Map<String, Object?>>> listUsers(
      {String? role, String? q}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (role != null && role.isNotEmpty) {
      where.add('role = ?');
      args.add(role);
    }
    if (q != null && q.trim().isNotEmpty) {
      where.add(
          '(full_name LIKE ? OR phone LIKE ? OR username LIKE ? OR email LIKE ?)');
      final like = '%${q.trim()}%';
      args.addAll([like, like, like, like]);
    }
    return db.query('users',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'created_at DESC');
  }

  Future<String?> setUserFlags(
      {required int adminUserId,
      required int userId,
      bool? active,
      bool? blocked}) async {
    final db = await database;
    final actor = await db.query('users',
        where: 'id = ? AND role = ? AND is_active = 1 AND is_blocked = 0',
        whereArgs: [adminUserId, 'admin'],
        limit: 1);
    if (actor.isEmpty) return 'Only an administrator can change user status.';
    if (actor.first['id'] == userId) {
      return 'You cannot block or deactivate your own admin account.';
    }
    final data = <String, Object?>{'updated_at': _now()};
    if (active != null) data['is_active'] = active ? 1 : 0;
    if (blocked != null) data['is_blocked'] = blocked ? 1 : 0;
    await db.update('users', data, where: 'id = ?', whereArgs: [userId]);
    if (blocked == true || active == false) {
      await db.update('sessions', {'is_active': 0},
          where: 'user_id = ?', whereArgs: [userId]);
    }
    await _audit(adminUserId, 'admin', 'user_flags_updated', 'user', '$userId',
        'active=$active blocked=$blocked');
    return null;
  }

  // ---------- SERVICES / CATEGORIES ----------
  Future<List<Map<String, Object?>>> getCategories(
      {bool activeOnly = false}) async {
    final db = await database;
    return db.query('service_categories',
        where: activeOnly ? 'is_active = 1' : null,
        orderBy: 'sort_order ASC, name ASC');
  }

  Future<List<Map<String, Object?>>> getServices(
      {String? category, bool activeOnly = false, String? q}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (category != null && category.isNotEmpty && category != 'All Services') {
      where.add('category_name = ?');
      args.add(category);
    }
    if (activeOnly) where.add('is_active = 1');
    if (q != null && q.trim().isNotEmpty) {
      where.add('(name LIKE ? OR description LIKE ? OR category_name LIKE ?)');
      final like = '%${q.trim()}%';
      args.addAll([like, like, like]);
    }
    return db.query('services',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'rating DESC, name ASC');
  }

  Future<Map<String, Object?>?> getServiceById(String id) async {
    final rows = await (await database)
        .query('services', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> upsertCategory(Map<String, Object?> row) async {
    final db = await database;
    final existing = await db.query('service_categories',
        where: 'id = ?', whereArgs: [row['id']], limit: 1);
    if (existing.isEmpty) {
      await db.insert('service_categories', row);
    } else {
      await db.update('service_categories', row,
          where: 'id = ?', whereArgs: [row['id']]);
    }
  }

  Future<void> deleteCategory(String id) async => (await database)
      .delete('service_categories', where: 'id = ?', whereArgs: [id]);
  Future<void> upsertService(Map<String, Object?> row) async {
    final db = await database;
    final existing = await db.query('services',
        where: 'id = ?', whereArgs: [row['id']], limit: 1);
    if (existing.isEmpty) {
      await db.insert('services', row);
    } else {
      await db.update('services', row, where: 'id = ?', whereArgs: [row['id']]);
    }
  }

  Future<void> deleteService(String id) async =>
      (await database).delete('services', where: 'id = ?', whereArgs: [id]);

  // ---------- ADDRESSES ----------
  Future<List<Map<String, Object?>>> getAddresses(int userId) async =>
      (await database).query('addresses',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'is_default DESC, created_at DESC');
  Future<void> saveAddress(Map<String, Object?> row) async {
    final db = await database;
    if ((row['is_default'] as int? ?? 0) == 1) {
      await db.update('addresses', {'is_default': 0},
          where: 'user_id = ?', whereArgs: [row['user_id']]);
    }
    final exists = await db.query('addresses',
        where: 'id = ?', whereArgs: [row['id']], limit: 1);
    if (exists.isEmpty) {
      await db.insert('addresses', row);
    } else {
      await db
          .update('addresses', row, where: 'id = ?', whereArgs: [row['id']]);
    }
  }

  Future<void> deleteAddress(String id) async =>
      (await database).delete('addresses', where: 'id = ?', whereArgs: [id]);
  Future<void> setDefaultAddress(int userId, String id) async {
    final db = await database;
    await db.update('addresses', {'is_default': 0},
        where: 'user_id = ?', whereArgs: [userId]);
    await db.update('addresses', {'is_default': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  // ---------- BOOKINGS ----------
  Future<String> createBookingV2({
    required int? customerUserId,
    required String customerName,
    required String customerPhone,
    required String serviceId,
    required String serviceName,
    required String categoryName,
    required double price,
    required double discountAmount,
    required double taxAmount,
    required double totalAmount,
    String? addressId,
    required String addressText,
    required String scheduledDate,
    required String scheduledSlot,
    String? instructions,
    String? couponCode,
    String? paymentMethod,
  }) async {
    final db = await database;
    final id = newId();
    final now = _now();
    final bno = bookingNumber();
    await db.transaction((txn) async {
      await txn.insert('bookings_v2', {
        'id': id,
        'booking_number': bno,
        'customer_user_id': customerUserId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'provider_user_id': null,
        'provider_name': null,
        'service_id': serviceId,
        'service_name': serviceName,
        'category_name': categoryName,
        'price': price,
        'discount_amount': discountAmount,
        'tax_amount': taxAmount,
        'total_amount': totalAmount,
        'address_id': addressId,
        'address_text': addressText,
        'scheduled_date': scheduledDate,
        'scheduled_slot': scheduledSlot,
        'instructions': instructions,
        'status': 'REQUESTED',
        'payment_status':
            paymentMethod == 'Cash on Service' ? 'PENDING' : 'PENDING',
        'payment_method': paymentMethod,
        'coupon_code': couponCode,
        'otp_code': (1000 + Random().nextInt(9000)).toString(),
        'cancel_reason': null,
        'reject_reason': null,
        'reschedule_count': 0,
        'created_at': now,
        'updated_at': now,
      });
      // also keep legacy table for backward compat
      await txn.insert('bookings', {
        'id': id,
        'service_name': serviceName,
        'category': categoryName,
        'price': totalAmount,
        'slot': '$scheduledDate $scheduledSlot',
        'address': addressText,
        'status': 'REQUESTED',
        'sync_status': 'LOCAL',
        'created_at': now,
      });
      await txn.insert('booking_status_history', {
        'id': newId(),
        'booking_id': id,
        'status': 'REQUESTED',
        'note': 'Booking created',
        'actor_role': 'customer',
        'created_at': now
      });
    });
    await _notify(
        userId: customerUserId,
        role: 'customer',
        title: 'Booking requested',
        body: '$serviceName booked for $scheduledDate $scheduledSlot.',
        type: 'booking',
        data: id);
    await _notify(
        role: 'admin',
        title: 'New booking',
        body: '$customerName requested $serviceName ($bno).',
        type: 'booking',
        data: id);
    // auto-assign best provider
    await autoAssignProvider(id);
    return id;
  }

  Future<List<Map<String, Object?>>> getBookings(
      {int? customerUserId, int? providerUserId, String? status}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (customerUserId != null) {
      where.add('customer_user_id = ?');
      args.add(customerUserId);
    }
    if (providerUserId != null) {
      where.add('provider_user_id = ?');
      args.add(providerUserId);
    }
    if (status != null && status.isNotEmpty) {
      where.add('status = ?');
      args.add(status);
    }
    return db.query('bookings_v2',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'created_at DESC');
  }

  Future<Map<String, Object?>?> getBookingById(String id) async {
    final rows = await (await database)
        .query('bookings_v2', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  static const allowedTransitions = <String, Set<String>>{
    'REQUESTED': {'ASSIGNED', 'ACCEPTED', 'CANCELLED', 'REJECTED'},
    'ASSIGNED': {'ACCEPTED', 'REJECTED', 'CANCELLED', 'REQUESTED'},
    'ACCEPTED': {'ARRIVED', 'CANCELLED', 'REJECTED'},
    'ARRIVED': {'IN_PROGRESS', 'CANCELLED'},
    'IN_PROGRESS': {'COMPLETED', 'CANCELLED'},
    'COMPLETED': {},
    'CANCELLED': {},
    'REJECTED': {'REQUESTED', 'ASSIGNED', 'CANCELLED'},
  };

  Future<String?> updateBookingStatusV2(
      {required String bookingId,
      required String status,
      String? note,
      String actorRole = 'system',
      int? actorUserId}) async {
    final db = await database;
    final row = await getBookingById(bookingId);
    if (row == null) return 'Booking not found.';
    final current = '${row['status']}';
    final allowed = allowedTransitions[current] ?? <String>{};
    if (!allowed.contains(status)) {
      return 'Cannot change status from $current to $status.';
    }
    if (current == status) return null;
    final now = _now();
    final total = (row['total_amount'] as num?)?.toDouble() ?? 0;
    final earnedPoints = status == 'COMPLETED' ? (total / 10).floor() : 0;
    final customerId = row['customer_user_id'] as int?;
    await db.transaction((txn) async {
      await txn.update(
          'bookings_v2',
          {
            'status': status,
            'updated_at': now,
            if (note != null && status == 'CANCELLED') 'cancel_reason': note,
            if (note != null && status == 'REJECTED') 'reject_reason': note
          },
          where: 'id = ?',
          whereArgs: [bookingId]);
      await txn.update('bookings', {'status': status},
          where: 'id = ?', whereArgs: [bookingId]);
      await txn.insert('booking_status_history', {
        'id': newId(),
        'booking_id': bookingId,
        'status': status,
        'note': note,
        'actor_role': actorRole,
        'created_at': now
      });
      if (status == 'COMPLETED') {
        final providerId = row['provider_user_id'] as int?;
        if (providerId != null) {
          final commission = total * 0.15;
          final net = total - commission;
          await txn.insert('provider_earnings', {
            'id': newId(),
            'provider_user_id': providerId,
            'booking_id': bookingId,
            'amount': total,
            'commission_amount': commission,
            'net_amount': net,
            'status': 'EARNED',
            'created_at': now
          });
        }
        // Reward the customer with loyalty points (1 point per ₹10 spent).
        if (customerId != null && earnedPoints > 0) {
          await txn.insert('loyalty_points', {
            'id': newId(),
            'user_id': customerId,
            'points': earnedPoints,
            'type': 'CREDIT',
            'note':
                'Earned for completed booking ${row['booking_number'] ?? bookingId}',
            'created_at': now
          });
        }
      }
    });
    await _audit(actorUserId, actorRole, 'booking_status_$status', 'booking',
        bookingId, note ?? 'Status changed to $status');
    final provId = row['provider_user_id'] as int?;
    await _notify(
        userId: customerId,
        role: 'customer',
        title: 'Booking $status',
        body: 'Booking ${row['booking_number']} is now $status.'
            '${earnedPoints > 0 ? ' You earned $earnedPoints loyalty points.' : ''}',
        type: status == 'COMPLETED' ? 'payment' : 'booking',
        data: bookingId);
    if (provId != null) {
      await _notify(
          userId: provId,
          role: 'provider',
          title: 'Booking $status',
          body: 'Booking ${row['booking_number']} is now $status.',
          type: 'booking',
          data: bookingId);
    }
    return null;
  }

  Future<String?> cancelBooking(String bookingId,
      {required String reason,
      required String actorRole,
      int? actorUserId}) async {
    final row = await getBookingById(bookingId);
    if (row == null) return 'Booking not found.';
    final status = '${row['status']}';
    if (status == 'COMPLETED') return 'Completed bookings cannot be cancelled.';
    if (status == 'CANCELLED') return 'Booking is already cancelled.';
    return updateBookingStatusV2(
        bookingId: bookingId,
        status: 'CANCELLED',
        note: reason,
        actorRole: actorRole,
        actorUserId: actorUserId);
  }

  Future<String?> rescheduleBooking(
      {required String bookingId,
      required String newDate,
      required String newSlot,
      required String actorRole,
      int? actorUserId}) async {
    final db = await database;
    final row = await getBookingById(bookingId);
    if (row == null) return 'Booking not found.';
    final status = '${row['status']}';
    if (['COMPLETED', 'CANCELLED'].contains(status)) {
      return 'Cannot reschedule a $status booking.';
    }
    final count = (row['reschedule_count'] as int? ?? 0);
    if (count >= 2) return 'Reschedule limit reached (max 2).';
    await db.update(
        'bookings_v2',
        {
          'scheduled_date': newDate,
          'scheduled_slot': newSlot,
          'reschedule_count': count + 1,
          'updated_at': _now(),
          'status': row['provider_user_id'] == null ? 'REQUESTED' : 'ASSIGNED'
        },
        where: 'id = ?',
        whereArgs: [bookingId]);
    await db.insert('booking_status_history', {
      'id': newId(),
      'booking_id': bookingId,
      'status': '${row['status']}',
      'note': 'Rescheduled to $newDate $newSlot',
      'actor_role': actorRole,
      'created_at': _now()
    });
    await _audit(actorUserId, actorRole, 'booking_rescheduled', 'booking',
        bookingId, 'Rescheduled to $newDate $newSlot');
    return null;
  }

  Future<List<Map<String, Object?>>> bookingTimeline(String bookingId) async =>
      (await database).query('booking_status_history',
          where: 'booking_id = ?',
          whereArgs: [bookingId],
          orderBy: 'created_at ASC');

  // ---------- ASSIGNMENT (scored dispatch) ----------
  /// Picks the best eligible provider for a booking using the dispatch score
  /// (skill match, service area, simulated distance/ETA, rating, workload,
  /// availability and schedule-clash penalty). Returns the chosen candidate
  /// map or null when no approved + online provider is available.
  Future<Map<String, Object?>?> autoAssignProvider(String bookingId,
      {int? excludeProviderUserId}) async {
    final db = await database;
    final booking = await getBookingById(bookingId);
    if (booking == null) return null;
    final ranked = await _rankDispatchCandidates(bookingId,
        excludeProviderUserId: excludeProviderUserId);
    final candidates =
        (ranked['candidates'] as List?)?.cast<Map<String, Object?>>() ??
            const <Map<String, Object?>>[];
    Map<String, Object?>? chosen;
    for (final c in candidates) {
      if (c['eligible'] == true && c['excluded'] != true) {
        chosen = c;
        break;
      }
    }
    if (chosen == null) return null;
    final now = _now();
    final timeoutMinutes = await getDispatchTimeoutMinutes();
    final deadline = DateTime.now()
        .add(Duration(minutes: timeoutMinutes))
        .toIso8601String();
    final score = (chosen['score'] as num?)?.toDouble() ?? 0;
    final eta = (chosen['eta_minutes'] as num?)?.toInt();
    final km = (chosen['distance_km'] as num?)?.toDouble();
    final rating = (chosen['rating'] as num?)?.toDouble() ?? 0;
    await db.update(
        'bookings_v2',
        {
          'provider_user_id': chosen['provider_user_id'],
          'provider_name': chosen['full_name'],
          'status': 'ASSIGNED',
          'dispatch_score': score,
          'dispatch_eta_minutes': eta,
          'dispatch_distance_km': km,
          'updated_at': now
        },
        where: 'id = ?',
        whereArgs: [bookingId]);
    await db.update('bookings', {'status': 'ASSIGNED'},
        where: 'id = ?', whereArgs: [bookingId]);
    await db.insert('booking_assignments', {
      'id': newId(),
      'booking_id': bookingId,
      'provider_user_id': chosen['provider_user_id'],
      'assignment_status': 'ASSIGNED',
      'accept_deadline': deadline,
      'score': score,
      'eta_minutes': eta,
      'created_at': now,
      'updated_at': now
    });
    await db.insert('booking_status_history', {
      'id': newId(),
      'booking_id': bookingId,
      'status': 'ASSIGNED',
      'note':
          'Auto-assigned to ${chosen['full_name']} (match score ${score.toStringAsFixed(1)}, ETA $eta min)',
      'actor_role': 'system',
      'created_at': now
    });
    await _audit(null, 'system', 'auto_assign', 'booking', bookingId,
        'Assigned to provider ${chosen['provider_user_id']} (score $score, ETA $eta min)');
    await _notify(
        userId: chosen['provider_user_id'] as int?,
        role: 'provider',
        title: 'New job assigned',
        body:
            '${booking['service_name']} • ${booking['scheduled_slot']} • Accept within $timeoutMinutes min',
        type: 'booking',
        data: bookingId);
    await _notify(
        userId: booking['customer_user_id'] as int?,
        role: 'customer',
        title: 'Provider assigned',
        body:
            '${chosen['full_name']} (★ ${rating.toStringAsFixed(1)}, ~$eta min away) has been assigned to your booking.',
        type: 'booking',
        data: bookingId);
    return chosen;
  }

  /// Provider declines an assigned job. The booking goes back to the pool so
  /// admin (or auto-assignment excluding this provider) can re-assign it.
  Future<String?> rejectJobByProvider(
      {required String bookingId,
      required int providerUserId,
      required String reason}) async {
    final db = await database;
    final row = await getBookingById(bookingId);
    if (row == null) return 'Booking not found.';
    if ((row['provider_user_id'] as num?)?.toInt() != providerUserId) {
      return 'This job is not assigned to you.';
    }
    final status = '${row['status']}';
    if (!['ASSIGNED', 'ACCEPTED'].contains(status)) {
      return 'This job can no longer be declined.';
    }
    final now = _now();
    await db.transaction((txn) async {
      await txn.update(
          'bookings_v2',
          {
            'status': 'REQUESTED',
            'provider_user_id': null,
            'provider_name': null,
            'reject_reason': reason,
            'updated_at': now
          },
          where: 'id = ?',
          whereArgs: [bookingId]);
      await txn.update('bookings', {'status': 'REQUESTED'},
          where: 'id = ?', whereArgs: [bookingId]);
      await txn.insert('booking_status_history', {
        'id': newId(),
        'booking_id': bookingId,
        'status': 'REJECTED',
        'note': 'Rejected by provider: $reason. Returned for reassignment.',
        'actor_role': 'provider',
        'created_at': now
      });
    });
    await _audit(providerUserId, 'provider', 'job_rejected', 'booking',
        bookingId, reason);
    final replacement = await autoAssignProvider(bookingId,
        excludeProviderUserId: providerUserId);
    if (replacement == null) {
      await _notify(
          role: 'admin',
          title: 'Job needs reassignment',
          body:
              '${row['service_name']} (${row['booking_number']}) was declined by the provider and needs manual assignment.',
          type: 'booking',
          data: bookingId);
      await _notify(
          userId: row['customer_user_id'] as int?,
          role: 'customer',
          title: 'Finding a new provider',
          body:
              'Your booking ${row['booking_number']} is being reassigned to another professional.',
          type: 'booking',
          data: bookingId);
    }
    return null;
  }

  Future<String?> manualAssignProvider(
      {required String bookingId,
      required int providerUserId,
      required int adminUserId}) async {
    final db = await database;
    final booking = await getBookingById(bookingId);
    if (booking == null) return 'Booking not found.';
    final actor = await db.query('users',
        where: 'id = ? AND role = ? AND is_active = 1 AND is_blocked = 0',
        whereArgs: [adminUserId, 'admin'],
        limit: 1);
    if (actor.isEmpty) return 'Only an administrator can assign providers.';
    final prov = await db.query('users',
        where: 'id = ? AND role = ?',
        whereArgs: [providerUserId, 'provider'],
        limit: 1);
    if (prov.isEmpty) return 'Provider not found.';
    final profile = await db.query('provider_profiles',
        where: 'user_id = ?', whereArgs: [providerUserId], limit: 1);
    if (profile.isEmpty ||
        '${profile.first['verification_status']}' != 'APPROVED') {
      return 'Provider is not approved.';
    }
    await db.update(
        'bookings_v2',
        {
          'provider_user_id': providerUserId,
          'provider_name': prov.first['full_name'],
          'status': 'ASSIGNED',
          'updated_at': _now()
        },
        where: 'id = ?',
        whereArgs: [bookingId]);
    await db.update('bookings', {'status': 'ASSIGNED'},
        where: 'id = ?', whereArgs: [bookingId]);
    await db.insert('booking_assignments', {
      'id': newId(),
      'booking_id': bookingId,
      'provider_user_id': providerUserId,
      'assignment_status': 'ASSIGNED',
      'created_at': _now(),
      'updated_at': _now()
    });
    await db.insert('booking_status_history', {
      'id': newId(),
      'booking_id': bookingId,
      'status': 'ASSIGNED',
      'note': 'Manually assigned by admin',
      'actor_role': 'admin',
      'created_at': _now()
    });
    await _audit(adminUserId, 'admin', 'manual_assign', 'booking', bookingId,
        'Assigned to provider $providerUserId');
    await _notify(
        userId: providerUserId,
        role: 'provider',
        title: 'New job assigned',
        body: '${booking['service_name']} assigned by admin.',
        type: 'booking',
        data: bookingId);
    return null;
  }

  // ---------- PAYMENTS / REFUNDS (DEMO) ----------
  Future<String> saveDemoPayment(
      {required String id,
      String? bookingId,
      required double amount,
      required String method,
      required bool succeeded,
      String? userIdNote}) async {
    final db = await database;
    final ref = 'SERVIA-DEMO-${id.substring(0, 8).toUpperCase()}';
    await db.insert('demo_payments', {
      'id': id,
      'booking_id': bookingId,
      'amount': amount,
      'method': method,
      'status': succeeded ? 'SUCCESS' : 'FAILED',
      'reference': ref,
      'created_at': _now(),
      'note': 'DEMO ONLY. No real money charged.'
    });
    if (bookingId != null) {
      await db.update(
          'bookings_v2',
          {
            'payment_status': succeeded ? 'PAID' : 'FAILED',
            'payment_method': method,
            'updated_at': _now()
          },
          where: 'id = ?',
          whereArgs: [bookingId]);
    }
    return ref;
  }

  Future<List<Map<String, Object?>>> paymentHistory({int? userId}) async {
    final db = await database;
    if (userId == null) {
      return db.query('demo_payments', orderBy: 'created_at DESC');
    }
    return db.rawQuery(
        "SELECT p.* FROM demo_payments p LEFT JOIN bookings_v2 b ON b.id = p.booking_id "
        "WHERE b.customer_user_id = ? OR p.booking_id = ? ORDER BY p.created_at DESC",
        [userId, 'wallet:$userId']);
  }

  /// Simulates a wallet top-up for the given customer. Local demo only.
  Future<String> topUpDemoWallet(
      {required int userId,
      required double amount,
      String method = 'Demo Wallet'}) async {
    final db = await database;
    final id = newId();
    final ref = 'SERVIA-DEMO-WALLET-${id.substring(0, 8).toUpperCase()}';
    await db.insert('demo_payments', {
      'id': id,
      'booking_id': 'wallet:$userId',
      'amount': amount,
      'method': '$method (wallet top-up)',
      'status': 'SUCCESS',
      'reference': ref,
      'created_at': _now(),
      'note': 'DEMO ONLY wallet top-up. No real money charged.'
    });
    await _audit(userId, 'customer', 'wallet_topup', 'demo_wallet',
        'wallet:$userId', 'Added ₹$amount (demo)');
    return ref;
  }

  /// Demo wallet balance = top-ups minus successful Demo Wallet booking payments
  /// minus approved refunds for those wallet payments.
  Future<double> getDemoWalletBalance(int userId) async {
    final db = await database;
    final topups = await db.rawQuery(
        "SELECT COALESCE(SUM(amount),0) as total FROM demo_payments WHERE booking_id = ? AND status = 'SUCCESS'",
        ['wallet:$userId']);
    final spent = await db.rawQuery(
        "SELECT COALESCE(SUM(p.amount),0) as total FROM demo_payments p "
        "JOIN bookings_v2 b ON b.id = p.booking_id "
        "WHERE b.customer_user_id = ? AND p.method = 'Demo Wallet' AND p.status = 'SUCCESS'",
        [userId]);
    final refunded = await db.rawQuery(
        "SELECT COALESCE(SUM(r.amount),0) as total FROM demo_refunds r "
        "JOIN demo_payments p ON p.id = r.payment_id "
        "JOIN bookings_v2 b ON b.id = p.booking_id "
        "WHERE b.customer_user_id = ? AND r.status = 'APPROVED'",
        [userId]);
    double v(dynamic r) =>
        (((r as List).isEmpty ? 0 : (r.first as Map)['total']) as num?)
            ?.toDouble() ??
        0;
    final balance = v(topups) - v(spent) + v(refunded);
    return balance < 0 ? 0 : balance;
  }

  /// Refund requests belonging to a customer's payments.
  Future<List<Map<String, Object?>>> getCustomerRefunds(int userId) async {
    return (await database).rawQuery(
        'SELECT r.*, p.method as payment_method, p.reference as payment_reference, '
        'b.service_name, b.booking_number FROM demo_refunds r '
        'JOIN demo_payments p ON p.id = r.payment_id '
        'LEFT JOIN bookings_v2 b ON b.id = p.booking_id '
        'WHERE b.customer_user_id = ? ORDER BY r.created_at DESC',
        [userId]);
  }

  /// Creates a demo refund request. Returns an error message or null on success.
  Future<String?> requestRefund(
      {required String paymentId,
      required double amount,
      required String reason}) async {
    final db = await database;
    final payRows = await db.query('demo_payments',
        where: 'id = ?', whereArgs: [paymentId], limit: 1);
    if (payRows.isEmpty) return 'Payment record not found.';
    final payment = payRows.first;
    if ('${payment['status']}' != 'SUCCESS') {
      return 'Only successful payments can be refunded.';
    }
    if ('${payment['booking_id'] ?? ''}'.startsWith('wallet:')) {
      return 'Wallet top-ups cannot be refunded from this screen.';
    }
    final existing = await db.query('demo_refunds',
        where: "payment_id = ? AND status IN ('PENDING','APPROVED')",
        whereArgs: [paymentId],
        limit: 1);
    if (existing.isNotEmpty) {
      return 'A refund for this payment is already ${existing.first['status']}.';
    }
    final requested = (payment['amount'] as num?)?.toDouble() ?? amount;
    final refundAmount = amount > requested ? requested : amount;
    await db.insert('demo_refunds', {
      'id': newId(),
      'payment_id': paymentId,
      'amount': refundAmount,
      'reason': reason,
      'status': 'PENDING',
      'admin_note': null,
      'created_at': _now(),
      'updated_at': _now()
    });
    await _notify(
        role: 'admin',
        title: 'New refund request',
        body:
            'Refund of ₹$refundAmount requested for payment ${payment['reference']}.',
        type: 'refund',
        data: paymentId);
    return null;
  }

  Future<List<Map<String, Object?>>> getRefunds({String? status}) async {
    final db = await database;
    return db.query('demo_refunds',
        where: status == null ? null : 'status = ?',
        whereArgs: status == null ? null : [status],
        orderBy: 'created_at DESC');
  }

  /// Admin-only. Returns an error message or null on success.
  Future<String?> updateRefundStatus(String id, String status,
      {String? adminNote, int? adminUserId}) async {
    final db = await database;
    if (adminUserId == null) {
      return 'Only an administrator can update refund requests.';
    }
    final actor = await db.query('users',
        where: 'id = ? AND role = ? AND is_active = 1 AND is_blocked = 0',
        whereArgs: [adminUserId, 'admin'],
        limit: 1);
    if (actor.isEmpty) {
      return 'Only an administrator can update refund requests.';
    }
    await db.update('demo_refunds',
        {'status': status, 'admin_note': adminNote, 'updated_at': _now()},
        where: 'id = ?', whereArgs: [id]);
    final rows = await db.rawQuery(
        'SELECT r.*, p.booking_id, p.reference, b.customer_user_id, b.booking_number '
        'FROM demo_refunds r LEFT JOIN demo_payments p ON p.id = r.payment_id '
        'LEFT JOIN bookings_v2 b ON b.id = p.booking_id '
        'WHERE r.id = ? LIMIT 1',
        [id]);
    if (rows.isNotEmpty) {
      final r = rows.first;
      final custId = r['customer_user_id'] as int?;
      final amount = (r['amount'] as num?)?.toDouble() ?? 0;
      if (custId != null) {
        await _notify(
            userId: custId,
            role: 'customer',
            title: 'Refund $status',
            body: 'Your demo refund request of ₹$amount was $status.'
                '${(adminNote ?? '').trim().isEmpty ? '' : ' Note: $adminNote'}',
            type: 'refund',
            data: '${r['payment_id'] ?? ''}');
      }
      await _audit(adminUserId, 'admin', 'refund_${status.toLowerCase()}',
          'refund', id, adminNote ?? 'Refund marked $status');
    }
    return null;
  }

  // ---------- REVIEWS ----------
  Future<void> createReview(
      {required String id,
      required String bookingId,
      required int rating,
      String? comment,
      int? customerUserId,
      int? providerUserId}) async {
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating', 'Rating must be 1-5');
    }
    final db = await database;
    final booking = await getBookingById(bookingId);
    await db.insert('reviews_v2', {
      'id': id,
      'booking_id': bookingId,
      'customer_user_id': customerUserId,
      'customer_name': booking?['customer_name'],
      'provider_user_id': providerUserId ?? booking?['provider_user_id'],
      'provider_name': booking?['provider_name'],
      'service_name': booking?['service_name'],
      'rating': rating,
      'comment': comment,
      'created_at': _now(),
    });
    // update provider rating
    final pid = providerUserId ?? booking?['provider_user_id'] as int?;
    if (pid != null) {
      final avgD = (await db.rawQuery(
              'SELECT AVG(rating) as a FROM reviews_v2 WHERE provider_user_id = ?',
              [pid]))
          .first['a'] as num?;
      await db.update('provider_profiles', {'rating': (avgD ?? 0).toDouble()},
          where: 'user_id = ?', whereArgs: [pid]);
    }
  }

  Future<List<Map<String, Object?>>> getReviews(
      {int? providerUserId, int? customerUserId}) async {
    final db = await database;
    if (providerUserId != null) {
      return db.query('reviews_v2',
          where: 'provider_user_id = ?',
          whereArgs: [providerUserId],
          orderBy: 'created_at DESC');
    }
    if (customerUserId != null) {
      return db.query('reviews_v2',
          where: 'customer_user_id = ?',
          whereArgs: [customerUserId],
          orderBy: 'created_at DESC');
    }
    return db.query('reviews_v2', orderBy: 'created_at DESC');
  }

  // ---------- FAVORITES / RECENT ----------
  Future<void> toggleFavorite(
      {required int userId,
      required String itemType,
      required String itemId,
      String? name}) async {
    final db = await database;
    final existing = await db.query('favorites_v2',
        where: 'user_id = ? AND item_type = ? AND item_id = ?',
        whereArgs: [userId, itemType, itemId]);
    if (existing.isNotEmpty) {
      await db.delete('favorites_v2',
          where: 'id = ?', whereArgs: [existing.first['id']]);
    } else {
      await db.insert('favorites_v2', {
        'id': newId(),
        'user_id': userId,
        'item_type': itemType,
        'item_id': itemId,
        'name': name,
        'created_at': _now()
      });
    }
  }

  Future<List<Map<String, Object?>>> getFavorites(int userId,
      {String? type}) async {
    final db = await database;
    if (type != null) {
      return db.query('favorites_v2',
          where: 'user_id = ? AND item_type = ?',
          whereArgs: [userId, type],
          orderBy: 'created_at DESC');
    }
    return db.query('favorites_v2',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at DESC');
  }

  Future<bool> isFavorite(int userId, String itemType, String itemId) async {
    final rows = await (await database).query('favorites_v2',
        where: 'user_id = ? AND item_type = ? AND item_id = ?',
        whereArgs: [userId, itemType, itemId],
        limit: 1);
    return rows.isNotEmpty;
  }

  Future<void> addRecentlyViewed(int userId, String serviceId) async {
    final db = await database;
    await db.delete('recently_viewed',
        where: 'user_id = ? AND service_id = ?',
        whereArgs: [userId, serviceId]);
    await db.insert('recently_viewed', {
      'id': newId(),
      'user_id': userId,
      'service_id': serviceId,
      'viewed_at': _now()
    });
  }

  Future<List<Map<String, Object?>>> getRecentlyViewed(int userId) async {
    return (await database).rawQuery(
        'SELECT s.* FROM recently_viewed rv JOIN services s ON s.id = rv.service_id WHERE rv.user_id = ? ORDER BY rv.viewed_at DESC LIMIT 10',
        [userId]);
  }

  // ---------- NOTIFICATIONS ----------
  Future<List<Map<String, Object?>>> getNotifications(
      {int? userId, String? role}) async {
    final db = await database;
    if (userId != null) {
      return db.query('notifications_v2',
          where: 'user_id = ? OR (role = ? AND user_id IS NULL)',
          whereArgs: [userId, role ?? ''],
          orderBy: 'created_at DESC');
    }
    if (role != null) {
      return db.query('notifications_v2',
          where: 'role = ? OR user_id IS NULL',
          whereArgs: [role],
          orderBy: 'created_at DESC');
    }
    return db.query('notifications_v2', orderBy: 'created_at DESC');
  }

  Future<void> markNotificationRead(String id) async =>
      (await database).update('notifications_v2', {'is_read': 1},
          where: 'id = ?', whereArgs: [id]);
  Future<void> markAllNotificationsRead(int userId) async =>
      (await database).update('notifications_v2', {'is_read': 1},
          where: 'user_id = ?', whereArgs: [userId]);

  // ---------- SUPPORT ----------
  Future<String> createSupportTicket(
      {required String id,
      int? userId,
      String? bookingId,
      required String subject,
      required String category,
      required String description}) async {
    await (await database).insert('support_tickets', {
      'id': id,
      'user_id': userId,
      'booking_id': bookingId,
      'subject': subject.trim(),
      'category': category,
      'description': description.trim(),
      'priority': 'NORMAL',
      'status': 'OPEN',
      'created_at': _now(),
      'updated_at': _now()
    });
    await _audit(userId, null, 'ticket_created', 'support_ticket', id, subject);
    await _notify(
        role: 'admin',
        title: 'New support ticket',
        body: '$subject ($category)',
        type: 'support',
        data: id);
    return id;
  }

  Future<List<Map<String, Object?>>> supportTickets({int? userId}) async =>
      (await database).query('support_tickets',
          where: userId == null ? null : 'user_id = ?',
          whereArgs: userId == null ? null : [userId],
          orderBy: 'created_at DESC');
  Future<void> updateTicketStatus(String id, String status) async {
    final db = await database;
    await db.update('support_tickets', {'status': status, 'updated_at': _now()},
        where: 'id = ?', whereArgs: [id]);
    final rows = await db.query('support_tickets',
        where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isNotEmpty) {
      final t = rows.first;
      final uid = (t['user_id'] as num?)?.toInt();
      if (uid != null) {
        await _notify(
            userId: uid,
            role: 'customer',
            title: 'Support ticket $status',
            body: '${t['subject']} is now $status.',
            type: 'support',
            data: id);
      }
    }
  }

  Future<void> addSupportMessage(
      {required String id,
      required String ticketId,
      required String senderRole,
      required String message}) async {
    final db = await database;
    await db.insert('support_messages', {
      'id': id,
      'ticket_id': ticketId,
      'sender_role': senderRole,
      'message': message.trim(),
      'created_at': _now()
    });
    await db.update('support_tickets', {'updated_at': _now()},
        where: 'id = ?', whereArgs: [ticketId]);
    final rows = await db.query('support_tickets',
        where: 'id = ?', whereArgs: [ticketId], limit: 1);
    if (rows.isNotEmpty) {
      final t = rows.first;
      final uid = (t['user_id'] as num?)?.toInt();
      if (senderRole == 'admin') {
        if (uid != null) {
          await _notify(
              userId: uid,
              role: 'customer',
              title: 'Support replied',
              body: message.trim().length > 80
                  ? '${message.trim().substring(0, 80)}…'
                  : message.trim(),
              type: 'support',
              data: ticketId);
        }
      } else {
        await _notify(
            role: 'admin',
            title: 'Support ticket reply',
            body:
                '${t['subject']}: ${message.trim().length > 80 ? '${message.trim().substring(0, 80)}…' : message.trim()}',
            type: 'support',
            data: ticketId);
      }
    }
  }

  Future<List<Map<String, Object?>>> supportMessages(String ticketId) async =>
      (await database).query('support_messages',
          where: 'ticket_id = ?',
          whereArgs: [ticketId],
          orderBy: 'created_at ASC');

  // ---------- CHAT ----------
  Future<Map<String, Object?>> getOrCreateConversation(
      {required String bookingId,
      required int customerUserId,
      required int providerUserId}) async {
    final db = await database;
    final rows = await db.query('chat_conversations',
        where: 'booking_id = ?', whereArgs: [bookingId], limit: 1);
    if (rows.isNotEmpty) return rows.first;
    final row = {
      'id': newId(),
      'booking_id': bookingId,
      'customer_user_id': customerUserId,
      'provider_user_id': providerUserId,
      'created_at': _now()
    };
    await db.insert('chat_conversations', row);
    return row;
  }

  Future<void> sendChatMessage(
      {required String conversationId,
      required int senderUserId,
      required String senderRole,
      required String message,
      String? attachmentPath,
      String messageType = 'text'}) async {
    final db = await database;
    final clean = message.trim();
    final attachment = (attachmentPath ?? '').trim();
    final type = messageType == 'image' || attachment.isNotEmpty
        ? 'image'
        : (messageType == 'text' || messageType.isEmpty ? 'text' : messageType);
    final body = clean.isNotEmpty
        ? clean
        : (type == 'image' ? 'Photo' : (type == 'system' ? 'Update' : ''));
    await db.insert('chat_messages', {
      'id': newId(),
      'conversation_id': conversationId,
      'sender_user_id': senderUserId,
      'sender_role': senderRole,
      'message': body,
      'message_type': type,
      'attachment_path': attachment.isEmpty ? null : attachment,
      'is_read': 0,
      'created_at': _now()
    });
    final conv = await db.query('chat_conversations',
        where: 'id = ?', whereArgs: [conversationId], limit: 1);
    if (conv.isNotEmpty) {
      final c = conv.first;
      final customerId = (c['customer_user_id'] as num?)?.toInt();
      final providerId = (c['provider_user_id'] as num?)?.toInt();
      final otherId = senderRole == 'provider' ? customerId : providerId;
      final otherRole = senderRole == 'provider' ? 'customer' : 'provider';
      final preview = type == 'image'
          ? (clean.isEmpty ? '[Image]' : '[Image] $clean')
          : (clean.length > 80 ? '${clean.substring(0, 80)}…' : clean);
      if (otherId != null && otherId != senderUserId) {
        await _notify(
            userId: otherId,
            role: otherRole,
            title: type == 'image' ? 'New photo in chat' : 'New chat message',
            body: preview,
            type: 'chat',
            data: '${c['booking_id']}');
      }
    }
  }

  Future<List<Map<String, Object?>>> getChatMessages(
          String conversationId) async =>
      (await database).rawQuery(
          'SELECT * FROM chat_messages WHERE conversation_id = ? ORDER BY created_at ASC, rowid ASC',
          [conversationId]);
  Future<void> markChatRead(String conversationId, int readerUserId) async {
    await (await database).rawUpdate(
        'UPDATE chat_messages SET is_read = 1, read_at = COALESCE(read_at, ?) WHERE conversation_id = ? AND sender_user_id IS NOT NULL AND sender_user_id != ? AND is_read = 0',
        [_now(), conversationId, readerUserId]);
  }

  Future<List<Map<String, Object?>>> getConversationsForUser(int userId) async {
    return (await database).rawQuery(
        'SELECT c.*, b.service_name, b.booking_number FROM chat_conversations c LEFT JOIN bookings_v2 b ON b.id = c.booking_id WHERE c.customer_user_id = ? OR c.provider_user_id = ? ORDER BY c.created_at DESC',
        [userId, userId]);
  }

  // ---------- COUPONS ----------
  Future<List<Map<String, Object?>>> getCoupons(
      {bool activeOnly = false}) async {
    final db = await database;
    if (activeOnly) {
      return db.query('coupons_v2',
          where: 'is_active = 1', orderBy: 'created_at DESC');
    }
    return db.query('coupons_v2', orderBy: 'created_at DESC');
  }

  Future<Map<String, Object?>?> validateCoupon(
      String code, double bookingAmount, int? userId) async {
    final db = await database;
    final rows = await db.query('coupons_v2',
        where: 'UPPER(code) = ? AND is_active = 1',
        whereArgs: [code.trim().toUpperCase()],
        limit: 1);
    if (rows.isEmpty) return {'ok': 0, 'error': 'Invalid coupon code.'};
    final c = rows.first;
    final now = DateTime.now();
    final start = DateTime.tryParse('${c['start_date'] ?? ''}');
    final end = DateTime.tryParse('${c['end_date'] ?? ''}');
    if (start != null && now.isBefore(start)) {
      return {'ok': 0, 'error': 'Coupon is not active yet.'};
    }
    if (end != null && now.isAfter(end)) {
      return {'ok': 0, 'error': 'Coupon has expired.'};
    }
    final min = (c['min_booking_amount'] as num?)?.toDouble() ?? 0;
    if (bookingAmount < min) {
      return {
        'ok': 0,
        'error': 'Minimum booking amount is ₹${min.toStringAsFixed(0)}.'
      };
    }
    final limit = c['usage_limit'] as int?;
    final used = c['used_count'] as int? ?? 0;
    if (limit != null && used >= limit) {
      return {'ok': 0, 'error': 'Coupon usage limit reached.'};
    }
    if (userId != null) {
      final per = c['per_customer_limit'] as int?;
      if (per != null) {
        final cnt = Sqflite.firstIntValue(await db.rawQuery(
                'SELECT COUNT(*) FROM coupon_usage_v2 WHERE coupon_code = ? AND user_id = ?',
                [c['code'], userId])) ??
            0;
        if (cnt >= per) {
          return {'ok': 0, 'error': 'You have already used this coupon.'};
        }
      }
    }
    final type = '${c['discount_type']}';
    final val = (c['discount_value'] as num?)?.toDouble() ?? 0;
    double discount = type == 'PERCENT' ? bookingAmount * val / 100 : val;
    final maxD = (c['max_discount'] as num?)?.toDouble();
    if (maxD != null && discount > maxD) discount = maxD;
    if (discount > bookingAmount) discount = bookingAmount;
    return {
      'ok': 1,
      'coupon': c,
      'discount': discount,
      'discount_amount': discount,
    };
  }

  Future<void> recordCouponUsage(
      {required String code,
      int? userId,
      String? bookingId,
      required double discountAmount}) async {
    final db = await database;
    await db.insert('coupon_usage_v2', {
      'id': newId(),
      'coupon_code': code.toUpperCase(),
      'user_id': userId,
      'booking_id': bookingId,
      'discount_amount': discountAmount,
      'created_at': _now()
    });
    await db.rawUpdate(
        'UPDATE coupons_v2 SET used_count = used_count + 1 WHERE UPPER(code) = ?',
        [code.toUpperCase()]);
  }

  Future<void> upsertCoupon(Map<String, Object?> row) async {
    final db = await database;
    final exists = await db.query('coupons_v2',
        where: 'id = ?', whereArgs: [row['id']], limit: 1);
    if (exists.isEmpty) {
      await db.insert('coupons_v2', row);
    } else {
      await db
          .update('coupons_v2', row, where: 'id = ?', whereArgs: [row['id']]);
    }
  }

  Future<void> deleteCoupon(String id) async =>
      (await database).delete('coupons_v2', where: 'id = ?', whereArgs: [id]);

  // ---------- PROVIDER ----------
  Future<Map<String, Object?>?> getProviderProfile(int userId) async {
    final rows = await (await database).query('provider_profiles',
        where: 'user_id = ?', whereArgs: [userId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> updateProviderProfile(
      int userId, Map<String, Object?> data) async {
    await (await database).update('provider_profiles', data,
        where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<List<Map<String, Object?>>> getProviderSkills(int userId) async =>
      (await database).query('provider_skills',
          where: 'provider_user_id = ?', whereArgs: [userId]);
  Future<void> addProviderSkill(
      {required int userId,
      required String category,
      required String serviceName}) async {
    await (await database).insert('provider_skills', {
      'id': newId(),
      'provider_user_id': userId,
      'category': category,
      'service_name': serviceName
    });
  }

  Future<void> removeProviderSkill(String id) async => (await database)
      .delete('provider_skills', where: 'id = ?', whereArgs: [id]);
  Future<List<Map<String, Object?>>> getProviderAreas(int userId) async =>
      (await database).query('provider_service_areas',
          where: 'provider_user_id = ?', whereArgs: [userId]);
  Future<void> addProviderArea(
      {required int userId, required String area}) async {
    await (await database).insert('provider_service_areas',
        {'id': newId(), 'provider_user_id': userId, 'area_name': area});
  }

  Future<void> removeProviderArea(String id) async => (await database)
      .delete('provider_service_areas', where: 'id = ?', whereArgs: [id]);
  Future<List<Map<String, Object?>>> getProviderAvailability(
          int userId) async =>
      (await database).query('provider_availability',
          where: 'provider_user_id = ?', whereArgs: [userId]);
  Future<void> setAvailabilityDay(
      {required int userId,
      required String day,
      required String start,
      required String end,
      required bool available}) async {
    final db = await database;
    final ex = await db.query('provider_availability',
        where: 'provider_user_id = ? AND day_of_week = ?',
        whereArgs: [userId, day],
        limit: 1);
    final row = {
      'id': ex.isEmpty ? newId() : ex.first['id'],
      'provider_user_id': userId,
      'day_of_week': day,
      'start_time': start,
      'end_time': end,
      'is_available': available ? 1 : 0
    };
    if (ex.isEmpty) {
      await db.insert('provider_availability', row);
    } else {
      await db.update('provider_availability', row,
          where: 'id = ?', whereArgs: [row['id']]);
    }
  }

  Future<void> setProviderOnline(int userId, bool available) async {
    await (await database).update(
        'provider_profiles', {'is_available': available ? 1 : 0},
        where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<List<Map<String, Object?>>> getProviderEarnings(int userId) async =>
      (await database).query('provider_earnings',
          where: 'provider_user_id = ?',
          whereArgs: [userId],
          orderBy: 'created_at DESC');
  Future<List<Map<String, Object?>>> getProviderDocuments(int userId) async =>
      (await database).query('provider_documents',
          where: 'provider_user_id = ?',
          whereArgs: [userId],
          orderBy: 'created_at DESC');
  Future<void> addProviderDocument(
      {required int userId,
      required String type,
      required String localPath}) async {
    await (await database).insert('provider_documents', {
      'id': newId(),
      'provider_user_id': userId,
      'document_type': type,
      'local_path': localPath,
      'review_status': 'PENDING',
      'review_note': null,
      'created_at': _now()
    });
  }

  Future<void> reviewProviderDocument(
      {required String docId, required String status, String? note}) async {
    await (await database).update(
        'provider_documents', {'review_status': status, 'review_note': note},
        where: 'id = ?', whereArgs: [docId]);
  }

  /// Admin-only. Returns an error message or null on success.
  Future<String?> setProviderVerification(
      {required int userId,
      required String status,
      String? note,
      required int adminUserId}) async {
    final db = await database;
    final actor = await db.query('users',
        where: 'id = ? AND role = ? AND is_active = 1 AND is_blocked = 0',
        whereArgs: [adminUserId, 'admin'],
        limit: 1);
    if (actor.isEmpty) {
      return 'Only an administrator can verify providers.';
    }
    if (!const ['PENDING', 'APPROVED', 'REJECTED', 'SUSPENDED']
        .contains(status)) {
      return 'Unsupported verification status.';
    }
    await db.update('provider_profiles', {'verification_status': status},
        where: 'user_id = ?', whereArgs: [userId]);
    await _audit(adminUserId, 'admin', 'provider_verification_$status',
        'provider', '$userId', note ?? status);
    await _notify(
        userId: userId,
        role: 'provider',
        title: 'Verification $status',
        body: note ?? 'Your provider verification status is now $status.',
        type: 'kyc');
    return null;
  }

  // ---------- ADMIN / STATS ----------
  Future<Map<String, Object?>> getAdminStats() async {
    final db = await database;
    Future<int> c(String sql, [List<Object?> args = const []]) async =>
        Sqflite.firstIntValue(await db.rawQuery(sql, args)) ?? 0;
    Future<double> s(String sql, [List<Object?> args = const []]) async =>
        ((await db.rawQuery(sql, args)).first.values.first as num?)
            ?.toDouble() ??
        0;
    return {
      'totalCustomers':
          await c("SELECT COUNT(*) FROM users WHERE role='customer'"),
      'totalProviders':
          await c("SELECT COUNT(*) FROM users WHERE role='provider'"),
      'pendingKyc': await c(
          "SELECT COUNT(*) FROM provider_profiles WHERE verification_status='PENDING'"),
      'totalBookings': await c('SELECT COUNT(*) FROM bookings_v2'),
      'activeBookings': await c(
          "SELECT COUNT(*) FROM bookings_v2 WHERE status IN ('REQUESTED','ASSIGNED','ACCEPTED','ARRIVED','IN_PROGRESS')"),
      'completedBookings':
          await c("SELECT COUNT(*) FROM bookings_v2 WHERE status='COMPLETED'"),
      'cancelledBookings':
          await c("SELECT COUNT(*) FROM bookings_v2 WHERE status='CANCELLED'"),
      'demoRevenue': await s(
          "SELECT SUM(amount) FROM demo_payments WHERE status='SUCCESS' AND booking_id IS NOT NULL AND booking_id NOT LIKE 'wallet:%'"),
      'refundAmount': await s(
          "SELECT SUM(amount) FROM demo_refunds WHERE status='APPROVED'"),
      'openTickets': await c(
          "SELECT COUNT(*) FROM support_tickets WHERE status != 'CLOSED'"),
    };
  }

  Future<List<Map<String, Object?>>> getBookingStatusCounts() async {
    return (await database).rawQuery(
        "SELECT status, COUNT(*) as count FROM bookings_v2 GROUP BY status");
  }

  Future<List<Map<String, Object?>>> getRevenueByDay() async {
    return (await database).rawQuery(
        "SELECT substr(created_at,1,10) as day, SUM(amount) as total FROM demo_payments "
        "WHERE status='SUCCESS' AND booking_id IS NOT NULL AND booking_id NOT LIKE 'wallet:%' "
        "GROUP BY day ORDER BY day DESC LIMIT 7");
  }

  Future<List<Map<String, Object?>>> getLoginHistory({int limit = 50}) async =>
      (await database)
          .query('login_history', orderBy: 'created_at DESC', limit: limit);

  Future<List<Map<String, Object?>>> getTopServices() async {
    return (await database).rawQuery(
        "SELECT service_name, COUNT(*) as cnt, SUM(total_amount) as revenue FROM bookings_v2 GROUP BY service_name ORDER BY cnt DESC LIMIT 5");
  }

  Future<List<Map<String, Object?>>> getAllProvidersWithProfile() async {
    return (await database).rawQuery(
        '''SELECT u.id, u.full_name, u.phone, u.email, u.username, u.is_active, u.is_blocked, u.created_at,
      p.verification_status, p.is_available, p.rating, p.service_area, p.experience_years
      FROM users u LEFT JOIN provider_profiles p ON p.user_id = u.id WHERE u.role='provider' ORDER BY u.created_at DESC''');
  }

  // ---------- SOS / AUDIT / SETTINGS ----------
  Future<void> createSos(
      {int? userId,
      String? bookingId,
      required String type,
      required String description}) async {
    await (await database).insert('sos_reports', {
      'id': newId(),
      'user_id': userId,
      'booking_id': bookingId,
      'type': type,
      'description': description,
      'status': 'OPEN',
      'created_at': _now()
    });
    await _audit(userId, null, 'sos_created', 'sos', null, type);
  }

  Future<List<Map<String, Object?>>> getSosReports() async =>
      (await database).query('sos_reports', orderBy: 'created_at DESC');
  Future<void> updateSosStatus(String id, String status) async =>
      (await database).update('sos_reports', {'status': status},
          where: 'id = ?', whereArgs: [id]);
  Future<List<Map<String, Object?>>> getAuditLogs({int limit = 100}) async =>
      (await database)
          .query('audit_logs_v2', orderBy: 'created_at DESC', limit: limit);
  Future<String?> getSetting(String key) async {
    final rows = await (await database)
        .query('app_settings_v2', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value']?.toString();
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
        'app_settings_v2', {'key': key, 'value': value, 'updated_at': _now()},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------- LOYALTY / REFERRALS / MEMBERSHIP / AMC ----------
  Future<int> getLoyaltyPoints(int userId) async {
    final rows = await (await database).rawQuery(
        "SELECT SUM(CASE WHEN type='CREDIT' THEN points ELSE -points END) as bal FROM loyalty_points WHERE user_id = ?",
        [userId]);
    return (rows.first['bal'] as num?)?.toInt() ?? 0;
  }

  Future<void> addLoyaltyPoints(
      {required int userId,
      required int points,
      required String type,
      String? note}) async {
    await (await database).insert('loyalty_points', {
      'id': newId(),
      'user_id': userId,
      'points': points,
      'type': type,
      'note': note,
      'created_at': _now()
    });
  }

  Future<List<Map<String, Object?>>> getLoyaltyHistory(int userId) async =>
      (await database).query('loyalty_points',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'created_at DESC');
  Future<void> createReferral(
      {required int referrerUserId,
      required String name,
      required String phone}) async {
    final code =
        'REF$referrerUserId${DateTime.now().millisecondsSinceEpoch % 10000}';
    await (await database).insert('referrals', {
      'id': newId(),
      'referrer_user_id': referrerUserId,
      'referred_name': name,
      'referred_phone': phone,
      'code': code,
      'status': 'PENDING',
      'reward_amount': 100,
      'created_at': _now()
    });
  }

  Future<List<Map<String, Object?>>> getReferrals(int userId) async =>
      (await database).query('referrals',
          where: 'referrer_user_id = ?',
          whereArgs: [userId],
          orderBy: 'created_at DESC');
  Future<void> createMembership(
      {required int userId,
      required String planName,
      required double price,
      required String benefits}) async {
    await (await database).insert('memberships', {
      'id': newId(),
      'user_id': userId,
      'plan_name': planName,
      'status': 'ACTIVE',
      'price': price,
      'benefits': benefits,
      'started_at': _now(),
      'expires_at':
          DateTime.now().add(const Duration(days: 365)).toIso8601String()
    });
  }

  Future<List<Map<String, Object?>>> getMemberships(int userId) async =>
      (await database).query('memberships',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'started_at DESC');
  Future<List<Map<String, Object?>>> getAmcPlans() async => (await database)
      .query('amc_plans', where: 'is_active = 1', orderBy: 'created_at DESC');
  Future<void> subscribeAmc(
      {required int userId,
      required String planId,
      required String planName}) async {
    final now = DateTime.now();
    await (await database).insert('amc_subscriptions', {
      'id': newId(),
      'user_id': userId,
      'plan_id': planId,
      'plan_name': planName,
      'status': 'ACTIVE',
      'start_date': now.toIso8601String(),
      'end_date': now.add(const Duration(days: 365)).toIso8601String(),
      'created_at': now.toIso8601String()
    });
  }

  Future<List<Map<String, Object?>>> getAmcSubscriptions(int userId) async =>
      (await database).query('amc_subscriptions',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'created_at DESC');

  // ---------- EXPORT / BACKUP ----------
  Future<Map<String, dynamic>> exportData() async {
    final db = await database;
    final out = <String, dynamic>{};
    for (final t in ServiaOpsDatabase.backupTables) {
      try {
        out[t] = await db.query(t);
      } catch (_) {
        out[t] = [];
      }
    }
    out['exported_at'] = _now();
    out['export_version'] = 4;
    out['app'] = 'Servia';
    return out;
  }

  // ---------- LEGACY COMPAT ----------
  Future<void> saveBooking(Map<String, Object?> row) async {
    await (await database)
        .insert('bookings', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> bookings() async =>
      (await database).query('bookings', orderBy: 'created_at DESC');
  Future<void> queueEvent(String id, String type, String payload) async {
    await (await database).insert('outbox', {
      'id': id,
      'event_type': type,
      'payload': payload,
      'created_at': _now()
    });
  }

  Future<void> updateBookingStatus(String id, String status) async {
    await (await database).update('bookings', {'status': status},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> recordBookingStatus(
      {required String bookingId,
      required String status,
      String? note,
      String actorRole = 'system'}) async {
    await updateBookingStatusV2(
        bookingId: bookingId, status: status, note: note, actorRole: actorRole);
  }

  // ---------- ADMIN USER MGMT ----------
  /// Lets an administrator set a new temporary password for another user.
  /// Returns an error message or null on success.
  Future<String?> adminResetPassword(
      {required int adminUserId,
      required int targetUserId,
      required String newPassword}) async {
    final db = await database;
    final admin = await db.query('users',
        where: 'id = ? AND role = ?',
        whereArgs: [adminUserId, 'admin'],
        limit: 1);
    if (admin.isEmpty) return 'Only an administrator can reset passwords.';
    if (newPassword.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    final target = await db.query('users',
        where: 'id = ?', whereArgs: [targetUserId], limit: 1);
    if (target.isEmpty) return 'User not found.';
    final salt = _salt();
    await db.update(
        'users',
        {
          'password_salt': salt,
          'password_hash': hashPassword(newPassword, salt),
          'updated_at': _now()
        },
        where: 'id = ?',
        whereArgs: [targetUserId]);
    // Invalidate existing sessions for that user so they must log in again.
    await db.update('sessions', {'is_active': 0},
        where: 'user_id = ? AND is_active = 1', whereArgs: [targetUserId]);
    await _audit(adminUserId, 'admin', 'password_reset', 'user',
        '$targetUserId', 'Password reset by admin');
    await _notify(
        userId: targetUserId,
        role: '${target.first['role']}',
        title: 'Password reset',
        body:
            'An administrator reset your password. Please log in with the new temporary password.',
        type: 'account');
    return null;
  }

  Future<void> adminUpdateUser(
      {required int userId,
      String? fullName,
      String? email,
      String? phone,
      String? role}) async {
    final data = <String, Object?>{'updated_at': _now()};
    if (fullName != null) data['full_name'] = fullName;
    if (email != null) data['email'] = email;
    if (phone != null) data['phone'] = phone;
    if (role != null) data['role'] = role;
    await (await database)
        .update('users', data, where: 'id = ?', whereArgs: [userId]);
  }

  // ---------- BOOKING EXTRAS ----------
  Future<void> addBookingPhoto(
      {required String bookingId,
      required String phase,
      required String localPath}) async {
    await (await database).insert('booking_photos', {
      'id': newId(),
      'booking_id': bookingId,
      'phase': phase,
      'local_path': localPath,
      'created_at': _now()
    });
  }

  Future<List<Map<String, Object?>>> getBookingPhotos(String bookingId) async =>
      (await database).query('booking_photos',
          where: 'booking_id = ?',
          whereArgs: [bookingId],
          orderBy: 'created_at ASC');

  Future<void> saveOtpForBooking(String bookingId, String otp) async {
    await (await database).update(
        'bookings_v2', {'otp_code': otp, 'updated_at': _now()},
        where: 'id = ?', whereArgs: [bookingId]);
  }

  Future<bool> verifyBookingOtp(String bookingId, String otp) async {
    final b = await getBookingById(bookingId);
    return b != null && '${b['otp_code']}' == otp.trim();
  }

  // ---------- PROVIDER SCHEDULE / LEADS ----------
  Future<List<Map<String, Object?>>> getProviderLeads(
      int providerUserId) async {
    final db = await database;
    return db.query('bookings_v2',
        where:
            'provider_user_id = ? AND status IN ("ASSIGNED","ACCEPTED","ARRIVED","IN_PROGRESS")',
        whereArgs: [providerUserId],
        orderBy: 'created_at DESC');
  }

  Future<List<Map<String, Object?>>> getOpenRequestsForProvider(
      int providerUserId) async {
    return (await database).query('bookings_v2',
        where: 'provider_user_id = ? AND status = "ASSIGNED"',
        whereArgs: [providerUserId],
        orderBy: 'created_at DESC');
  }

  // ---------- MISC ----------
  Future<void> addNotification(
          {int? userId,
          String? role,
          required String title,
          required String body,
          String type = 'general',
          String? data}) =>
      _notify(
          userId: userId,
          role: role,
          title: title,
          body: body,
          type: type,
          data: data);
  @visibleForTesting
  Future<void> attachTestDatabase(Database db) async {
    _db = db;
    await _createBase(db);
    await _runAssetMigration(db, 'assets/database/V2__servia_workflows.sql');
    await _runAssetMigration(db, 'assets/database/V3__servia_complete.sql');
    await _runAssetMigration(db, 'assets/database/V4__servia_growth.sql');
    await _seed(db);
  }

  @visibleForTesting
  Future<void> closeForTests() async {
    await _db?.close();
    _db = null;
  }

  Future<void> logAudit(
          {int? actorUserId,
          String? actorRole,
          required String action,
          required String entityType,
          String? entityId,
          String details = ''}) =>
      _audit(actorUserId, actorRole, action, entityType, entityId, details);
}
