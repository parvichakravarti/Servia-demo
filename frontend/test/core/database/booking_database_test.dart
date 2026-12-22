import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_db.dart';

void main() {
  late ServiaDatabase db;
  late TestActors actors;

  setUp(() async {
    db = await openTestDatabase();
    actors = await seedActors(db);
  });

  tearDown(() async {
    await db.closeForTests();
  });

  group('booking creation & pricing persistence', () {
    test('creates booking, auto-assigns online approved provider', () async {
      final id = await createTestBooking(db,
          customerUserId: actors.customerId, paymentMethod: 'UPI Demo');
      final b = (await db.getBookingById(id))!;
      expect(b['status'], 'ASSIGNED');
      expect(b['provider_user_id'], actors.providerId);
      expect(b['provider_name'], 'Pro Provider');
      expect(b['price'], 599.0);
      expect(b['discount_amount'], 50.0);
      expect((b['tax_amount'] as num).toDouble(), closeTo(98.82, 0.0001));
      expect((b['total_amount'] as num).toDouble(), closeTo(647.82, 0.0001));
      expect(b['payment_status'], 'PENDING');
      expect('${b['otp_code']}'.length, 4);
      expect(b['booking_number'], startsWith('SRV-'));
      final list = await db.getBookings(customerUserId: actors.customerId);
      expect(list.length, 1);
      final provList = await db.getBookings(providerUserId: actors.providerId);
      expect(provList.length, 1);
      // Legacy compatibility table is still written.
      final raw = await db.database;
      final legacy =
          await raw.query('bookings', where: 'id = ?', whereArgs: [id]);
      expect(legacy.length, 1);
      expect(legacy.first['service_name'], 'AC Deep Cleaning & Service');
      // Notifications for provider, customer and admin.
      final provNotes = await db.getNotifications(
          userId: actors.providerId, role: 'provider');
      expect(provNotes.any((n) => n['title'] == 'New job assigned'), isTrue);
      final custNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(custNotes.any((n) => n['title'] == 'Provider assigned'), isTrue);
    });

    test('booking stays REQUESTED when no provider is online/approved',
        () async {
      await db.setProviderOnline(actors.providerId, false);
      final id = await createTestBooking(db, customerUserId: actors.customerId);
      final b = (await db.getBookingById(id))!;
      expect(b['status'], 'REQUESTED');
      expect(b['provider_user_id'], isNull);
      final notes = await db.getNotifications(role: 'admin');
      expect(notes.any((n) => n['title'] == 'New booking'), isTrue);
    });

    test('rejected provider is not auto-assigned until approved', () async {
      final prov2 = await registerAndLogin(db,
          name: 'Pending Provider', phone: '9000000200', role: 'provider');
      await db.setProviderOnline(prov2, true);
      final raw = await db.database;
      // Pending provider is the only online one after taking actor offline.
      await db.setProviderOnline(actors.providerId, false);
      final id = await createTestBooking(db, customerUserId: actors.customerId);
      expect((await db.getBookingById(id))!['status'], 'REQUESTED');
      final err = await db.manualAssignProvider(
          bookingId: id, providerUserId: prov2, adminUserId: actors.adminId);
      expect(err, contains('not approved'));
      expect(
        await db.setProviderVerification(
            userId: prov2, status: 'APPROVED', adminUserId: actors.adminId),
        isNull,
      );
      final ok = await db.manualAssignProvider(
          bookingId: id, providerUserId: prov2, adminUserId: actors.adminId);
      expect(ok, isNull);
      final b = (await db.getBookingById(id))!;
      expect(b['provider_user_id'], prov2);
      expect(b['status'], 'ASSIGNED');
      // Audit log recorded for manual assignment.
      final logs = await db.getAuditLogs(limit: 20);
      expect(logs.any((l) => l['action'] == 'manual_assign'), isTrue);
      // Non-admin cannot manually assign.
      final denied = await db.manualAssignProvider(
          bookingId: id,
          providerUserId: actors.providerId,
          adminUserId: actors.customerId);
      expect(denied, contains('Only an administrator'));
      // Unknown provider.
      final missing = await db.manualAssignProvider(
          bookingId: id, providerUserId: 99999, adminUserId: actors.adminId);
      expect(missing, contains('Provider not found'));
      final _ = raw;
    });
  });

  group('booking status lifecycle', () {
    test(
        'happy path REQUESTED -> ASSIGNED -> ACCEPTED -> ARRIVED -> '
        'IN_PROGRESS -> COMPLETED with OTP, loyalty and earnings', () async {
      final id = await createTestBooking(db, customerUserId: actors.customerId);
      // ASSIGNED -> COMPLETED is not allowed.
      final skip = await db.updateBookingStatusV2(
          bookingId: id,
          status: 'COMPLETED',
          actorRole: 'customer',
          actorUserId: actors.customerId);
      expect(skip, contains('Cannot change status from ASSIGNED to COMPLETED'));
      expect((await db.getBookingById(id))!['status'], 'ASSIGNED');

      expect(
        await db.updateBookingStatusV2(
            bookingId: id,
            status: 'ACCEPTED',
            note: 'Accepted',
            actorRole: 'provider',
            actorUserId: actors.providerId),
        isNull,
      );
      expect(
        await db.updateBookingStatusV2(
            bookingId: id, status: 'COMPLETED', actorRole: 'provider'),
        contains('from ACCEPTED to COMPLETED'),
      );
      expect(
        await db.updateBookingStatusV2(
            bookingId: id, status: 'ARRIVED', actorRole: 'provider'),
        isNull,
      );
      expect(
        await db.updateBookingStatusV2(
            bookingId: id, status: 'IN_PROGRESS', actorRole: 'provider'),
        isNull,
      );

      // OTP verification.
      final otp = '${(await db.getBookingById(id))!['otp_code']}';
      expect(await db.verifyBookingOtp(id, '0000'), isFalse);
      expect(await db.verifyBookingOtp(id, otp), isTrue);

      expect(await db.getLoyaltyPoints(actors.customerId), 0);
      expect(
        await db.updateBookingStatusV2(
            bookingId: id,
            status: 'COMPLETED',
            note: 'Job done',
            actorRole: 'provider',
            actorUserId: actors.providerId),
        isNull,
      );
      final completed = (await db.getBookingById(id))!;
      expect(completed['status'], 'COMPLETED');

      // Loyalty: floor(647.82 / 10) = 64 points.
      expect(await db.getLoyaltyPoints(actors.customerId), 64);
      final history = await db.getLoyaltyHistory(actors.customerId);
      expect(history.length, 1);
      expect(history.first['points'], 64);
      expect(history.first['type'], 'CREDIT');

      // Provider earning: total - 15% commission.
      final earnings = await db.getProviderEarnings(actors.providerId);
      expect(earnings.length, 1);
      expect((earnings.first['amount'] as num).toDouble(),
          closeTo(647.82, 0.0001));
      expect((earnings.first['commission_amount'] as num).toDouble(),
          closeTo(97.173, 0.0001));
      expect((earnings.first['net_amount'] as num).toDouble(),
          closeTo(550.647, 0.0001));

      // Terminal status blocks further transitions and duplicate completion.
      expect(
        await db.updateBookingStatusV2(
            bookingId: id, status: 'CANCELLED', actorRole: 'customer'),
        contains('Cannot change status from COMPLETED to CANCELLED'),
      );
      expect(
        await db.updateBookingStatusV2(
            bookingId: id, status: 'COMPLETED', actorRole: 'provider'),
        contains('from COMPLETED to COMPLETED'),
      );
      // Completing twice does not double-credit points.
      expect(await db.getLoyaltyPoints(actors.customerId), 64);

      // Timeline captured every transition.
      final timeline = await db.bookingTimeline(id);
      final statuses = timeline.map((e) => e['status']).toList();
      expect(
          statuses,
          containsAllInOrder([
            'REQUESTED',
            'ASSIGNED',
            'ACCEPTED',
            'ARRIVED',
            'IN_PROGRESS',
            'COMPLETED',
          ]));
      // Customer was notified of completion and points.
      final custNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(
        custNotes.any((n) =>
            '${n['title']}' == 'Booking COMPLETED' &&
            '${n['body']}'.contains('64 loyalty points')),
        isTrue,
      );
      final logs = await db.getAuditLogs(limit: 50);
      expect(
          logs.any((l) => l['action'] == 'booking_status_COMPLETED'), isTrue);
      // Stats reflect the completed booking.
      final stats = await db.getAdminStats();
      expect(stats['completedBookings'], 1);
      expect(stats['activeBookings'], 0);
    });

    test('cancel and reschedule rules', () async {
      final id = await createTestBooking(db, customerUserId: actors.customerId);
      final cancel = await db.cancelBooking(id,
          reason: 'Changed plans',
          actorRole: 'customer',
          actorUserId: actors.customerId);
      expect(cancel, isNull);
      final cancelled = (await db.getBookingById(id))!;
      expect(cancelled['status'], 'CANCELLED');
      expect(cancelled['cancel_reason'], 'Changed plans');
      expect(
        await db.cancelBooking(id, reason: 'again', actorRole: 'customer'),
        contains('already cancelled'),
      );
      expect(
        await db.rescheduleBooking(
            bookingId: id,
            newDate: '2099-02-02',
            newSlot: '10:00 AM - 11:00 AM',
            actorRole: 'customer'),
        contains('Cannot reschedule a CANCELLED booking'),
      );

      final id2 =
          await createTestBooking(db, customerUserId: actors.customerId);
      expect(
        await db.rescheduleBooking(
            bookingId: id2,
            newDate: '2099-03-03',
            newSlot: '11:00 AM - 12:00 PM',
            actorRole: 'customer',
            actorUserId: actors.customerId),
        isNull,
      );
      var b2 = (await db.getBookingById(id2))!;
      expect(b2['scheduled_date'], '2099-03-03');
      expect(b2['reschedule_count'], 1);
      expect(b2['status'], 'ASSIGNED');
      expect(
        await db.rescheduleBooking(
            bookingId: id2,
            newDate: '2099-03-04',
            newSlot: '11:00 AM - 12:00 PM',
            actorRole: 'customer'),
        isNull,
      );
      expect(
        await db.rescheduleBooking(
            bookingId: id2,
            newDate: '2099-03-05',
            newSlot: '11:00 AM - 12:00 PM',
            actorRole: 'customer'),
        contains('Reschedule limit reached'),
      );
      final missing = await db.updateBookingStatusV2(
          bookingId: 'no-such-booking', status: 'CANCELLED');
      expect(missing, contains('not found'));
    });

    test('failed transaction rolls back partial writes', () async {
      final raw = await db.database;
      final now = DateTime.now().toIso8601String();
      await expectLater(
        raw.transaction((txn) async {
          await txn.insert('app_settings_v2',
              {'key': 'tx_test', 'value': 'first', 'updated_at': now});
          await txn.insert('app_settings_v2',
              {'key': 'tx_test', 'value': 'duplicate', 'updated_at': now});
        }),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.getSetting('tx_test'), isNull);
    });
  });

  group('provider assignment & rejection', () {
    test('skill match is preferred and rejection reassigns to other provider',
        () async {
      final provB = await registerAndLogin(db,
          name: 'Skilled Provider', phone: '9000000210', role: 'provider');
      await db.setProviderVerification(
          userId: provB, status: 'APPROVED', adminUserId: actors.adminId);
      await db.setProviderOnline(provB, true);
      await db.addProviderSkill(
          userId: provB,
          category: 'AC & Appliances',
          serviceName: 'AC Deep Cleaning & Service');

      final id = await createTestBooking(db, customerUserId: actors.customerId);
      var b = (await db.getBookingById(id))!;
      expect(b['provider_user_id'], provB,
          reason: 'provider with matching skill should be chosen first');

      // Wrong provider cannot decline someone else's job.
      final wrong = await db.rejectJobByProvider(
          bookingId: id, providerUserId: actors.providerId, reason: 'not mine');
      expect(wrong, contains('not assigned to you'));

      final rejected = await db.rejectJobByProvider(
          bookingId: id, providerUserId: provB, reason: 'Not available today');
      expect(rejected, isNull);
      b = (await db.getBookingById(id))!;
      expect(b['provider_user_id'], actors.providerId,
          reason: 'booking should be reassigned to the other provider');
      expect(b['status'], 'ASSIGNED');
      final timeline = await db.bookingTimeline(id);
      expect(
        timeline.any((t) =>
            t['status'] == 'REJECTED' &&
            t['actor_role'] == 'provider' &&
            '${t['note']}'.contains('Not available today')),
        isTrue,
      );
      final logs = await db.getAuditLogs(limit: 50);
      expect(logs.any((l) => l['action'] == 'job_rejected'), isTrue);
      // Old provider can no longer decline this booking.
      final again = await db.rejectJobByProvider(
          bookingId: id, providerUserId: provB, reason: 'again');
      expect(again, contains('not assigned to you'));
    });

    test('declining the only provider returns job to pool and notifies admin',
        () async {
      final id = await createTestBooking(db, customerUserId: actors.customerId);
      expect((await db.getBookingById(id))!['provider_user_id'],
          actors.providerId);
      final err = await db.rejectJobByProvider(
          bookingId: id,
          providerUserId: actors.providerId,
          reason: 'Emergency');
      expect(err, isNull);
      final b = (await db.getBookingById(id))!;
      expect(b['status'], 'REQUESTED');
      expect(b['provider_user_id'], isNull);
      expect(b['provider_name'], isNull);
      final adminNotes = await db.getNotifications(role: 'admin');
      expect(adminNotes.any((n) => n['title'] == 'Job needs reassignment'),
          isTrue);
      final custNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(
          custNotes.any((n) => n['title'] == 'Finding a new provider'), isTrue);
      // Declining again is blocked because it is no longer assigned.
      expect(
        await db.rejectJobByProvider(
            bookingId: id, providerUserId: actors.providerId, reason: 'x'),
        contains('not assigned to you'),
      );
    });

    test('workload balancing: auto-assign picks the provider with fewer jobs',
        () async {
      // Second provider has no matching skill, actor has one active job.
      final provB = await registerAndLogin(db,
          name: 'Free Provider', phone: '9000000211', role: 'provider');
      await db.setProviderVerification(
          userId: provB, status: 'APPROVED', adminUserId: actors.adminId);
      await db.setProviderOnline(provB, true);
      final first =
          await createTestBooking(db, customerUserId: actors.customerId);
      expect((await db.getBookingById(first))!['provider_user_id'],
          actors.providerId);
      // Now actor has workload 1, provB has 0: next job should prefer provB.
      final second =
          await createTestBooking(db, customerUserId: actors.customerId);
      expect((await db.getBookingById(second))!['provider_user_id'], provB);
    });
  });
}
