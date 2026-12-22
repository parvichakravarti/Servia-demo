import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:servia/core/database/local/servia_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_db.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('servia_persist_');
  });

  tearDown(() {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {
      // Temp folder cleanup is best-effort on Windows.
    }
  });

  Future<Database> openFile(String path) => databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          singleInstance: false,
          onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
        ),
      );

  test('accounts, catalog, bookings and settings survive app restart/reopen',
      () async {
    final path = p.join(tempDir.path, 'servia_local.db');
    final db = ServiaDatabase.instance;

    // First launch: migrate, seed and write real data.
    await db.attachTestDatabase(await openFile(path));
    expect(await db.hasAdmin(), isFalse);
    final actors = await seedActors(db);
    await db.setSetting('support_email', 'persisted@servia.local');
    final bookingId =
        await createTestBooking(db, customerUserId: actors.customerId);
    expect((await db.getBookingById(bookingId))!['status'], 'ASSIGNED');
    await db.closeForTests();

    // Second launch: reopen the same file. Migrations must be idempotent and
    // all data must still be present.
    await db.attachTestDatabase(await openFile(path));
    expect(await db.hasAdmin(), isTrue);
    expect(await db.getSetting('support_email'), 'persisted@servia.local');
    expect((await db.getCategories()).length, 5,
        reason: 'seed data must not be duplicated on reopen');
    expect((await db.getServices()).length, 8);
    final stored = (await db.getBookingById(bookingId))!;
    expect(stored['status'], 'ASSIGNED');
    expect(stored['provider_user_id'], actors.providerId);
    final profile = await db.getProviderProfile(actors.providerId);
    expect(profile!['verification_status'], 'APPROVED');
    expect(profile['is_available'], 1);

    // Accounts can log in again with the same password hashes.
    final login = await db.login(
        phone: 'cara', password: 'secret123', expectedRole: 'customer');
    expect(login, isNotNull);
    expect(login!['id'], actors.customerId);
    final adminLogin = await db.login(
        phone: 'root', password: 'secret123', expectedRole: 'admin');
    expect(adminLogin, isNotNull);
    await db.closeForTests();
  });

  test('failed transaction leaves the database consistent across reopen',
      () async {
    final path = p.join(tempDir.path, 'tx.db');
    final db = ServiaDatabase.instance;
    await db.attachTestDatabase(await openFile(path));
    await db.setSetting('before_failure', 'ok');
    final raw = await db.database;
    await expectLater(
      raw.transaction((txn) async {
        await txn.insert('app_settings_v2', {
          'key': 'tx_only',
          'value': '1',
          'updated_at': DateTime.now().toIso8601String(),
        });
        // Force a constraint violation: duplicate primary key.
        await txn.insert('app_settings_v2', {
          'key': 'tx_only',
          'value': '2',
          'updated_at': DateTime.now().toIso8601String(),
        });
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(await db.getSetting('tx_only'), isNull);
    await db.closeForTests();

    await db.attachTestDatabase(await openFile(path));
    expect(await db.getSetting('before_failure'), 'ok');
    expect(await db.getSetting('tx_only'), isNull);
    await db.closeForTests();
  });
}
