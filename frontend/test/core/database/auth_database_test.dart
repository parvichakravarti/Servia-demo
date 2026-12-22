import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_db.dart';

void main() {
  late ServiaDatabase db;

  setUp(() async {
    db = await openTestDatabase();
  });

  tearDown(() async {
    await db.closeForTests();
  });

  group('seed & schema', () {
    test('no demo accounts are seeded, catalog is seeded', () async {
      expect(await db.hasAdmin(), isFalse);
      expect(await db.listUsers(), isEmpty);
      final cats = await db.getCategories();
      expect(cats.length, 5);
      final svcs = await db.getServices();
      expect(svcs.length, 8);
      final coupons = await db.getCoupons(activeOnly: true);
      expect(coupons.map((c) => c['code']).toSet(),
          containsAll(['WELCOME50', 'SERVIA10']));
      expect(await db.getAmcPlans(), isNotEmpty);
      expect(await db.getSetting('demo_mode'), 'true');
    });

    test('foreign keys pragma is enabled on the connection', () async {
      final raw = await db.database;
      final r = await raw.rawQuery('PRAGMA foreign_keys');
      expect((r.first.values.first as num).toInt(), 1);
    });

    test('unique constraints reject duplicate usernames and coupon codes',
        () async {
      final raw = await db.database;
      await raw.insert('users', {
        'full_name': 'One',
        'phone': '8111111111',
        'password_hash': 'x',
        'role': 'customer',
        'username': 'dupuser',
        'created_at': DateTime.now().toIso8601String(),
      });
      await expectLater(
        raw.insert('users', {
          'full_name': 'Two',
          'phone': '8222222222',
          'password_hash': 'x',
          'role': 'customer',
          'username': 'dupuser',
          'created_at': DateTime.now().toIso8601String(),
        }),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.upsertCoupon({
          'id': 'dup-coupon',
          'code': 'WELCOME50',
          'discount_type': 'FLAT',
          'discount_value': 10.0,
          'is_active': 1,
          'created_at': DateTime.now().toIso8601String(),
        }),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('accounts', () {
    test('first admin can self-register, second admin cannot', () async {
      expect(await db.hasAdmin(), isFalse);
      final first = await db.createAccount(
        fullName: 'Root Admin',
        phone: '9000000001',
        email: 'root@servia.local',
        password: 'secret1',
        role: 'admin',
        username: 'root',
      );
      expect(first, isNull);
      expect(await db.hasAdmin(), isTrue);
      final second = await db.createAccount(
        fullName: 'Second Admin',
        phone: '9000000002',
        email: 'second@servia.local',
        password: 'secret1',
        role: 'admin',
        username: 'second',
      );
      expect(second, contains('administrator account already exists'));
    });

    test('validation errors for bad registration input', () async {
      Future<String?> reg({
        String fullName = 'Valid Name',
        String phone = '9000000010',
        String password = 'secret1',
        String role = 'customer',
        String? username = 'validuser',
      }) =>
          db.createAccount(
            fullName: fullName,
            phone: phone,
            email: 'v@servia.test',
            password: password,
            role: role,
            username: username,
          );

      expect(await reg(fullName: 'A'), contains('full name'));
      expect(await reg(phone: '123'), contains('valid phone'));
      expect(await reg(password: '123'), contains('at least 6'));
      expect(await reg(role: 'superadmin'), contains('Unsupported'));
      expect(await reg(username: 'ab'), contains('at least 3'));
      expect(
          await reg(username: 'bad name'), contains('cannot contain spaces'));
    });

    test('duplicate username (case-insensitive) and phone are rejected',
        () async {
      expect(
        await db.createAccount(
          fullName: 'Asha Verma',
          phone: '9000000011',
          email: '',
          password: 'secret1',
          role: 'customer',
          username: 'Asha',
        ),
        isNull,
      );
      final dupName = await db.createAccount(
        fullName: 'Other User',
        phone: '9000000012',
        email: '',
        password: 'secret1',
        role: 'customer',
        username: 'ASHA',
      );
      expect(dupName, contains('Username already exists'));
      final dupPhone = await db.createAccount(
        fullName: 'Other User',
        phone: '9000000011',
        email: '',
        password: 'secret1',
        role: 'customer',
        username: 'otheruser',
      );
      expect(dupPhone, contains('phone number already exists'));
    });

    test('passwords are salted + iteratively hashed, never stored plain',
        () async {
      await registerAndLogin(db,
          name: 'Cara One', phone: '9000000021', role: 'customer');
      await registerAndLogin(db,
          name: 'Cara Two', phone: '9000000022', role: 'customer');
      final raw = await db.database;
      final rows = await raw.query('users', orderBy: 'id ASC');
      expect(rows.length, 2);
      for (final r in rows) {
        expect(r['password_hash'], isNot('secret123'));
        expect('${r['password_hash']}'.length, 64);
        expect('${r['password_salt']}'.length, greaterThanOrEqualTo(8));
        expect(
          db.verifyPassword(
            'secret123',
            '${r['password_salt']}',
            '${r['password_hash']}',
          ),
          isTrue,
        );
      }
      // Same password + different salts must produce different hashes.
      expect(rows[0]['password_hash'], isNot(rows[1]['password_hash']));
      expect(rows[0]['password_salt'], isNot(rows[1]['password_salt']));
    });

    test('login works with username or phone and rejects bad credentials',
        () async {
      await registerAndLogin(db,
          name: 'Cara Login',
          phone: '9000000031',
          role: 'customer',
          username: 'caralogin');
      final byUsername = await db.login(
          phone: 'caralogin', password: 'secret123', expectedRole: 'customer');
      expect(byUsername, isNotNull);
      expect(byUsername!['full_name'], 'Cara Login');
      expect(byUsername['session_token'], isNotNull);
      final byPhone = await db.login(
          phone: '9000000031', password: 'secret123', expectedRole: 'customer');
      expect(byPhone, isNotNull);
      expect(await db.login(phone: 'caralogin', password: 'wrong'), isNull);
      expect(await db.login(phone: 'nobody', password: 'secret123'), isNull);
    });

    test('login enforces role tabs with a helpful message', () async {
      await registerAndLogin(db,
          name: 'Pro One',
          phone: '9000000041',
          role: 'provider',
          username: 'proone');
      await expectLater(
        db.login(
            phone: 'proone', password: 'secret123', expectedRole: 'customer'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('registered as Provider. Please use the Provider login'),
          ),
        ),
      );
      await expectLater(
        db.login(phone: 'proone', password: 'secret123', expectedRole: 'admin'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('registered as Provider'),
          ),
        ),
      );
      final history = await db.getLoginHistory(limit: 10);
      expect(history.any((h) => '${h['message']}'.contains('Role mismatch')),
          isTrue);
    });

    test('sessions restore, expire on logout and blocked users lose access',
        () async {
      final adminId = await registerAndLogin(db,
          name: 'Root Admin', phone: '9000000051', role: 'admin');
      final customerId = await registerAndLogin(db,
          name: 'Cara Session', phone: '9000000052', role: 'customer');
      final login = await db.login(phone: '9000000052', password: 'secret123');
      final token = '${login!['session_token']}';
      final session = await db.getSession(token);
      expect(session, isNotNull);
      expect(session!['user_role'], 'customer');
      await db.logout(token);
      expect(await db.getSession(token), isNull);

      final login2 = await db.login(phone: '9000000052', password: 'secret123');
      final token2 = '${login2!['session_token']}';
      // Non-admin cannot change user flags.
      final denied = await db.setUserFlags(
          adminUserId: customerId, userId: customerId, blocked: true);
      expect(denied, contains('Only an administrator'));
      expect(
        await db.setUserFlags(
            adminUserId: adminId, userId: adminId, blocked: true),
        contains('cannot block or deactivate your own admin account'),
      );
      final ok = await db.setUserFlags(
          adminUserId: adminId, userId: customerId, blocked: true);
      expect(ok, isNull);
      expect(await db.getSession(token2), isNull,
          reason: 'blocking should invalidate active sessions');
      await expectLater(
        db.login(
            phone: '9000000052',
            password: 'secret123',
            expectedRole: 'customer'),
        throwsA(isA<Exception>()
            .having((e) => e.toString(), 'message', contains('blocked'))),
      );
      expect(
        await db.setUserFlags(
            adminUserId: adminId, userId: customerId, blocked: false),
        isNull,
      );
      final relog = await db.login(phone: '9000000052', password: 'secret123');
      expect(relog, isNotNull);
      expect(
        await db.setUserFlags(
            adminUserId: adminId, userId: customerId, active: false),
        isNull,
      );
      await expectLater(
        db.login(phone: '9000000052', password: 'secret123'),
        throwsA(isA<Exception>()
            .having((e) => e.toString(), 'message', contains('inactive'))),
      );
    });

    test('admin create user is restricted to admins and works for all roles',
        () async {
      final adminId = await registerAndLogin(db,
          name: 'Root Admin', phone: '9000000061', role: 'admin');
      final customerId = await registerAndLogin(db,
          name: 'Cara Customer', phone: '9000000062', role: 'customer');
      final denied = await db.adminCreateUser(
        adminUserId: customerId,
        fullName: 'New Provider',
        phone: '9000000063',
        email: 'np@servia.test',
        password: 'secret1',
        role: 'provider',
        username: 'newprov',
      );
      expect(denied, contains('Only an administrator'));
      final created = await db.adminCreateUser(
        adminUserId: adminId,
        fullName: 'New Provider',
        phone: '9000000063',
        email: 'np@servia.test',
        password: 'secret1',
        role: 'provider',
        username: 'newprov',
      );
      expect(created, isNull);
      final created2 = await db.adminCreateUser(
        adminUserId: adminId,
        fullName: 'Second Admin',
        phone: '9000000064',
        email: 'sa@servia.test',
        password: 'secret1',
        role: 'admin',
        username: 'secondadmin',
      );
      expect(created2, isNull);
      final prov = await db.login(
          phone: 'newprov', password: 'secret1', expectedRole: 'provider');
      expect(prov!['role'], 'provider');
      final profile = await db.getProviderProfile(prov['id'] as int);
      expect(profile!['verification_status'], 'PENDING');
      final admins = await db.listUsers(role: 'admin');
      expect(admins.length, 2);
      final search = await db.listUsers(q: 'newprov');
      expect(search.length, 1);
    });

    test('change password verifies old password and updates hash', () async {
      final uid = await registerAndLogin(db,
          name: 'Cara Pass', phone: '9000000071', role: 'customer');
      final wrong = await db.changePassword(
          userId: uid, oldPassword: 'wrong', newPassword: 'newsecret');
      expect(wrong, contains('incorrect'));
      final ok = await db.changePassword(
          userId: uid, oldPassword: 'secret123', newPassword: 'newsecret');
      expect(ok, isNull);
      expect(
          await db.login(phone: '9000000071', password: 'secret123'), isNull);
      expect(await db.login(phone: '9000000071', password: 'newsecret'),
          isNotNull);
      final missing = await db.changePassword(
          userId: 9999, oldPassword: 'x', newPassword: 'newsecret');
      expect(missing, contains('not found'));
    });

    test('admin password reset requires admin and revokes sessions', () async {
      final adminId = await registerAndLogin(db,
          name: 'Root Admin', phone: '9000000081', role: 'admin');
      final customerId = await registerAndLogin(db,
          name: 'Cara Reset', phone: '9000000082', role: 'customer');
      final login = await db.login(phone: '9000000082', password: 'secret123');
      final token = '${login!['session_token']}';
      final denied = await db.adminResetPassword(
          adminUserId: customerId,
          targetUserId: customerId,
          newPassword: 'x12345');
      expect(denied, contains('Only an administrator'));
      final short = await db.adminResetPassword(
          adminUserId: adminId, targetUserId: customerId, newPassword: '123');
      expect(short, contains('at least 6'));
      final missing = await db.adminResetPassword(
          adminUserId: adminId, targetUserId: 99999, newPassword: 'temp1234');
      expect(missing, contains('not found'));
      final ok = await db.adminResetPassword(
          adminUserId: adminId,
          targetUserId: customerId,
          newPassword: 'temp1234');
      expect(ok, isNull);
      expect(await db.getSession(token), isNull);
      expect(
          await db.login(phone: '9000000082', password: 'secret123'), isNull);
      expect(
          await db.login(phone: '9000000082', password: 'temp1234'), isNotNull);
      final notes =
          await db.getNotifications(userId: customerId, role: 'customer');
      expect(notes.any((n) => '${n['title']}' == 'Password reset'), isTrue);
    });

    test('updateProfile updates users, customers and provider profiles',
        () async {
      final customerId = await registerAndLogin(db,
          name: 'Cara Old', phone: '9000000091', role: 'customer');
      final providerId = await registerAndLogin(db,
          name: 'Prov Old', phone: '9000000092', role: 'provider');
      await db.updateProfile(
          userId: customerId,
          fullName: 'Cara New',
          email: 'cara.new@servia.test',
          phone: '9000000093',
          profilePhoto: 'photo.png');
      await db.updateProfile(
          userId: providerId,
          fullName: 'Prov New',
          email: 'prov.new@servia.test');
      final users = await db.listUsers();
      final cu = users.firstWhere((u) => u['id'] == customerId);
      expect(cu['full_name'], 'Cara New');
      expect(cu['email'], 'cara.new@servia.test');
      expect(cu['phone'], '9000000093');
      expect(cu['profile_photo'], 'photo.png');
      final customers = await db.database;
      final cRow = await customers
          .query('customers', where: 'user_id = ?', whereArgs: [customerId]);
      expect(cRow.first['full_name'], 'Cara New');
      final pRow = await db.getProviderProfile(providerId);
      expect(pRow!['display_name'], 'Prov New');
      // Login now resolves through the updated phone number as well.
      expect(await db.login(phone: '9000000093', password: 'secret123'),
          isNotNull);
    });

    test('login history records both failures and successes', () async {
      await registerAndLogin(db,
          name: 'Cara Hist', phone: '9000000101', role: 'customer');
      await db.login(phone: '9000000101', password: 'bad');
      final history = await db.getLoginHistory(limit: 10);
      expect(history.length, greaterThanOrEqualTo(2));
      expect(history.any((h) => h['success'] == 1), isTrue);
      expect(history.any((h) => h['success'] == 0), isTrue);
    });
  });
}
