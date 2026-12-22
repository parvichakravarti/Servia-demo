import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';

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

  group('catalog, addresses, favourites', () {
    test('categories and services CRUD + search', () async {
      final cats = await db.getCategories(activeOnly: true);
      expect(cats.length, 5);
      final ac = await db.getServices(category: 'AC & Appliances');
      expect(ac, isNotEmpty);
      expect(ac.every((s) => s['category_name'] == 'AC & Appliances'), isTrue);
      final search = await db.getServices(q: 'Water Purifier');
      expect(search.any((s) => s['id'] == 'svc-ro'), isTrue);

      final now = DateTime.now().toIso8601String();
      await db.upsertCategory({
        'id': 'cat-test',
        'name': 'Test Category',
        'description': 'Temp',
        'icon': 'build',
        'sort_order': 99,
        'is_active': 1,
        'created_at': now,
      });
      expect((await db.getCategories()).length, 6);
      await db.upsertCategory({
        'id': 'cat-test',
        'name': 'Test Category',
        'description': 'Updated',
        'icon': 'build',
        'sort_order': 99,
        'is_active': 1,
      });
      final updated =
          (await db.getCategories()).firstWhere((c) => c['id'] == 'cat-test');
      expect(updated['description'], 'Updated');
      await db.deleteCategory('cat-test');
      expect((await db.getCategories()).length, 5);

      await db.upsertService({
        'id': 'svc-test',
        'category_id': 'cat-ac',
        'category_name': 'AC & Appliances',
        'name': 'Test Service',
        'description': 'Temp',
        'price': 250.0,
        'duration_minutes': 30,
        'warranty': '7 days',
        'inclusions': 'a,b',
        'exclusions': 'c',
        'availability': 'Available',
        'is_active': 1,
        'rating': 4.2,
        'review_count': 0,
        'created_at': now,
      });
      final created = (await db.getServices(category: 'AC & Appliances'))
          .where((s) => s['id'] == 'svc-test')
          .toList();
      expect(created.length, 1);
      expect(created.first['price'], 250.0);
      await db.deleteService('svc-test');
      expect((await db.getServices()).length, 8);
      // Seeded category names are unique.
      await expectLater(
        db.upsertCategory({
          'id': 'cat-dup',
          'name': 'AC & Appliances',
          'description': '',
          'icon': '',
          'sort_order': 0,
          'is_active': 1,
          'created_at': now,
        }),
        throwsA(anything),
      );
    });

    test('addresses support default selection and deletion', () async {
      var list = await db.getAddresses(actors.customerId);
      expect(list.length, 1);
      expect(list.first['is_default'], 1);
      final now = DateTime.now().toIso8601String();
      await db.saveAddress({
        'id': 'addr-work',
        'user_id': actors.customerId,
        'label': 'Work',
        'line1': '99 Office Park',
        'city': 'Gurgaon',
        'state': 'Haryana',
        'pincode': '122001',
        'is_default': 1,
        'created_at': now,
        'updated_at': now,
      });
      list = await db.getAddresses(actors.customerId);
      expect(list.length, 2);
      expect(list.where((a) => a['is_default'] == 1).length, 1);
      expect(list.first['id'], 'addr-work');
      await db.setDefaultAddress(actors.customerId, list.last['id'] as String);
      final after = await db.getAddresses(actors.customerId);
      expect(after.first['is_default'], 1);
      expect(after.first['id'], isNot('addr-work'));
      await db.deleteAddress('addr-work');
      expect((await db.getAddresses(actors.customerId)).length, 1);
    });

    test('favourites toggle and recent views', () async {
      await db.toggleFavorite(
          userId: actors.customerId,
          itemType: 'service',
          itemId: 'svc-ac',
          name: 'AC Deep Cleaning & Service');
      var favs = await db.getFavorites(actors.customerId);
      expect(favs.length, 1);
      expect(favs.first['name'], 'AC Deep Cleaning & Service');
      expect((await db.getFavorites(actors.customerId, type: 'provider')),
          isEmpty);
      // Toggling again removes it.
      await db.toggleFavorite(
          userId: actors.customerId, itemType: 'service', itemId: 'svc-ac');
      expect(await db.getFavorites(actors.customerId), isEmpty);

      await db.addRecentlyViewed(actors.customerId, 'svc-ac');
      await db.addRecentlyViewed(actors.customerId, 'svc-ro');
      final recent = await db.getRecentlyViewed(actors.customerId);
      expect(recent.length, greaterThanOrEqualTo(2));
      // getRecentlyViewed joins the services table and returns service rows.
      expect(recent.map((r) => r['id']), contains('svc-ac'));
      expect(recent.map((r) => r['id']), contains('svc-ro'));
    });
  });

  group('coupons', () {
    test('seeded coupons validate with flat, percent and caps', () async {
      final flat = await db.validateCoupon('WELCOME50', 599, null);
      expect(flat!['ok'], 1);
      expect(flat['discount_amount'], 50.0);
      // Case-insensitive.
      final lower = await db.validateCoupon('welcome50', 599, null);
      expect(lower!['ok'], 1);
      expect(lower['discount_amount'], 50.0);
      // Below minimum booking amount.
      final tooSmall = await db.validateCoupon('WELCOME50', 200, null);
      expect(tooSmall!['ok'], 0);
      expect('${tooSmall['error']}', contains('Minimum booking amount'));
      // Percent capped at 200.
      final pct = await db.validateCoupon('SERVIA10', 5000, null);
      expect(pct!['ok'], 1);
      expect(pct['discount_amount'], 200.0);
      final pctSmall = await db.validateCoupon('SERVIA10', 500, null);
      expect(pctSmall!['discount_amount'], 50.0);
      final pctMin = await db.validateCoupon('SERVIA10', 499, null);
      expect(pctMin!['ok'], 1);
      final pctTooSmall = await db.validateCoupon('SERVIA10', 498, null);
      expect(pctTooSmall!['ok'], 0);
      // Unknown code.
      final bad = await db.validateCoupon('NOPE', 500, null);
      expect(bad!['ok'], 0);
      expect(bad['error'], 'Invalid coupon code.');
    });

    test('per-customer limit, usage count, expiry and inactive codes',
        () async {
      expect(
        (await db.validateCoupon('WELCOME50', 599, actors.customerId))!['ok'],
        1,
      );
      await db.recordCouponUsage(
          code: 'welcome50',
          userId: actors.customerId,
          bookingId: 'booking-x',
          discountAmount: 50);
      final coupon =
          (await db.getCoupons()).firstWhere((c) => c['code'] == 'WELCOME50');
      expect(coupon['used_count'], 1);
      final reused =
          await db.validateCoupon('WELCOME50', 599, actors.customerId);
      expect(reused!['ok'], 0);
      expect('${reused['error']}', contains('already used'));
      // Other customers are unaffected.
      expect((await db.validateCoupon('WELCOME50', 599, 9999))!['ok'], 1);

      final now = DateTime.now();
      await db.upsertCoupon({
        'id': 'cpn-expired',
        'code': 'EXPIRED',
        'title': 'Old',
        'discount_type': 'FLAT',
        'discount_value': 25.0,
        'min_booking_amount': 0.0,
        'usage_limit': null,
        'per_customer_limit': null,
        'used_count': 0,
        'is_active': 1,
        'created_at': now.toIso8601String(),
        'start_date': now.subtract(const Duration(days: 10)).toIso8601String(),
        'end_date': now.subtract(const Duration(days: 1)).toIso8601String(),
      });
      final expired = await db.validateCoupon('EXPIRED', 500, null);
      expect(expired!['ok'], 0);
      expect(expired['error'], 'Coupon has expired.');

      await db.upsertCoupon({
        'id': 'cpn-future',
        'code': 'FUTURE',
        'title': 'Later',
        'discount_type': 'FLAT',
        'discount_value': 25.0,
        'min_booking_amount': 0.0,
        'used_count': 0,
        'is_active': 1,
        'created_at': now.toIso8601String(),
        'start_date': now.add(const Duration(days: 1)).toIso8601String(),
        'end_date': now.add(const Duration(days: 30)).toIso8601String(),
      });
      final future = await db.validateCoupon('FUTURE', 500, null);
      expect(future!['ok'], 0);
      expect(future['error'], 'Coupon is not active yet.');

      await db.upsertCoupon({
        'id': 'cpn-limit',
        'code': 'LASTONE',
        'title': 'One use',
        'discount_type': 'FLAT',
        'discount_value': 25.0,
        'min_booking_amount': 0.0,
        'used_count': 1,
        'usage_limit': 1,
        'is_active': 1,
        'created_at': now.toIso8601String(),
      });
      final limit = await db.validateCoupon('LASTONE', 500, null);
      expect(limit!['ok'], 0);
      expect(limit['error'], 'Coupon usage limit reached.');

      await db.upsertCoupon({
        'id': 'cpn-off',
        'code': 'OFFCODE',
        'title': 'Inactive',
        'discount_type': 'FLAT',
        'discount_value': 25.0,
        'min_booking_amount': 0.0,
        'used_count': 0,
        'is_active': 0,
        'created_at': now.toIso8601String(),
      });
      expect((await db.validateCoupon('OFFCODE', 500, null))!['ok'], 0);
      await db.deleteCoupon('cpn-off');
      expect(
          (await db.getCoupons()).any((c) => c['code'] == 'OFFCODE'), isFalse);
    });
  });

  group('demo payments, wallet and refunds', () {
    test('wallet top-up updates balance, history and is excluded from revenue',
        () async {
      final ref = await db.topUpDemoWallet(
          userId: actors.customerId, amount: 1000, method: 'UPI Demo');
      expect(ref, startsWith('SERVIA-DEMO-WALLET-'));
      expect(await db.getDemoWalletBalance(actors.customerId), 1000);
      final history = await db.paymentHistory(userId: actors.customerId);
      expect(history.length, 1);
      expect(history.first['method'], contains('wallet top-up'));
      expect(history.first['status'], 'SUCCESS');
      // Admin revenue excludes wallet top-ups.
      final stats = await db.getAdminStats();
      expect(stats['demoRevenue'], 0);
      expect(await db.getRevenueByDay(), isEmpty);
      // Wallet top-ups cannot be refunded.
      final err = await db.requestRefund(
          paymentId: '${history.first['id']}', amount: 500, reason: 'test');
      expect(err, contains('Wallet top-ups cannot be refunded'));
      // Global history (admin) also sees the top-up.
      expect((await db.paymentHistory()).length, 1);
    });

    test('demo payment success/failure records and stats', () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      final payId = db.newId();
      final ref = await db.saveDemoPayment(
        id: payId,
        bookingId: bookingId,
        amount: 647.82,
        method: 'UPI Demo',
        succeeded: true,
      );
      expect(ref, startsWith('SERVIA-DEMO-'));
      var booking = (await db.getBookingById(bookingId))!;
      expect(booking['payment_status'], 'PAID');
      expect(booking['payment_method'], 'UPI Demo');

      final failId = db.newId();
      final booking2 =
          await createTestBooking(db, customerUserId: actors.customerId);
      await db.saveDemoPayment(
        id: failId,
        bookingId: booking2,
        amount: 647.82,
        method: 'Card Demo',
        succeeded: false,
      );
      booking = (await db.getBookingById(booking2))!;
      expect(booking['payment_status'], 'FAILED');
      final history = await db.paymentHistory();
      expect(history.length, 2);
      expect(history.any((p) => p['status'] == 'FAILED'), isTrue);
      // Only successful non-wallet payments count as demo revenue.
      final stats = await db.getAdminStats();
      expect((stats['demoRevenue'] as num).toDouble(), closeTo(647.82, 0.0001));
      final byDay = await db.getRevenueByDay();
      expect(byDay.length, 1);
      expect((byDay.first['total'] as num).toDouble(), closeTo(647.82, 0.0001));
      final top = await db.getTopServices();
      expect(top.first['service_name'], 'AC Deep Cleaning & Service');
      expect(top.first['cnt'], 2);
    });

    test(
        'refund request validation, caps, admin-only approval and notifications',
        () async {
      // Failed payment cannot be refunded.
      final failedPay = db.newId();
      final failedBooking =
          await createTestBooking(db, customerUserId: actors.customerId);
      await db.saveDemoPayment(
          id: failedPay,
          bookingId: failedBooking,
          amount: 500,
          method: 'UPI Demo',
          succeeded: false);
      expect(
        await db.requestRefund(
            paymentId: failedPay, amount: 500, reason: 'Failed payment'),
        contains('Only successful payments can be refunded'),
      );

      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      final payId = db.newId();
      await db.saveDemoPayment(
          id: payId,
          bookingId: bookingId,
          amount: 500,
          method: 'UPI Demo',
          succeeded: true);
      // Requested amount above payment is capped at the paid amount.
      expect(
        await db.requestRefund(
            paymentId: payId, amount: 900, reason: 'Not happy'),
        isNull,
      );
      var refunds = await db.getRefunds(status: 'PENDING');
      expect(refunds.length, 1);
      final refund = refunds.first;
      expect((refund['amount'] as num).toDouble(), 500.0);
      expect(refund['status'], 'PENDING');
      // Duplicate refund request while pending is rejected.
      expect(
        await db.requestRefund(paymentId: payId, amount: 100, reason: 'Again'),
        contains('already PENDING'),
      );
      expect((await db.getRefunds()).length, 1);
      final adminNotes = await db.getNotifications(role: 'admin');
      expect(adminNotes.any((n) => n['title'] == 'New refund request'), isTrue);

      // Customer/non-admin cannot approve.
      final denied = await db.updateRefundStatus('${refund['id']}', 'APPROVED',
          adminNote: 'self approved', adminUserId: actors.customerId);
      expect(denied, contains('Only an administrator'));
      expect((await db.getRefunds(status: 'PENDING')).length, 1);
      final missingActor = await db.updateRefundStatus(
          '${refund['id']}', 'APPROVED',
          adminNote: 'no actor');
      expect(missingActor, contains('Only an administrator'));

      final ok = await db.updateRefundStatus('${refund['id']}', 'APPROVED',
          adminNote: 'Approved as demo', adminUserId: actors.adminId);
      expect(ok, isNull);
      refunds = await db.getRefunds();
      expect(refunds.first['status'], 'APPROVED');
      expect(refunds.first['admin_note'], 'Approved as demo');
      final custNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(
        custNotes.any((n) =>
            '${n['title']}' == 'Refund APPROVED' &&
            '${n['body']}'.contains('Approved as demo')),
        isTrue,
      );
      final mine = await db.getCustomerRefunds(actors.customerId);
      expect(mine.length, 1);
      expect(mine.first['service_name'], 'AC Deep Cleaning & Service');
      expect('${mine.first['payment_reference']}', startsWith('SERVIA-DEMO-'));
      final logs = await db.getAuditLogs(limit: 50);
      expect(
          logs.any((l) =>
              l['action'] == 'refund_approved' &&
              l['actor_user_id'] == actors.adminId),
          isTrue);
      final stats = await db.getAdminStats();
      expect((stats['refundAmount'] as num).toDouble(), 500.0);
    });

    test('wallet payment then approved refund restores demo wallet balance',
        () async {
      await db.topUpDemoWallet(userId: actors.customerId, amount: 1000);
      expect(await db.getDemoWalletBalance(actors.customerId), 1000);
      final bookingId = await createTestBooking(db,
          customerUserId: actors.customerId, paymentMethod: 'Demo Wallet');
      final payId = db.newId();
      await db.saveDemoPayment(
          id: payId,
          bookingId: bookingId,
          amount: 600,
          method: 'Demo Wallet',
          succeeded: true);
      expect(await db.getDemoWalletBalance(actors.customerId), 400);
      expect(
        await db.requestRefund(
            paymentId: payId, amount: 600, reason: 'Cancelled'),
        isNull,
      );
      // Pending refund does not restore balance yet.
      expect(await db.getDemoWalletBalance(actors.customerId), 400);
      final refundId =
          '${(await db.getRefunds(status: 'PENDING')).first['id']}';
      expect(
        await db.updateRefundStatus(refundId, 'APPROVED',
            adminUserId: actors.adminId),
        isNull,
      );
      expect(await db.getDemoWalletBalance(actors.customerId), 1000);
    });
  });

  group('support, chat and SOS', () {
    test('support ticket lifecycle with replies and notifications', () async {
      final ticketId = db.newId();
      await db.createSupportTicket(
        id: ticketId,
        userId: actors.customerId,
        bookingId: null,
        subject: 'Refund delay',
        category: 'Payment',
        description: 'My refund is still pending.',
      );
      final tickets = await db.supportTickets(userId: actors.customerId);
      expect(tickets.length, 1);
      expect(tickets.first['status'], 'OPEN');
      expect(tickets.first['subject'], 'Refund delay');
      expect(
          (await db.getNotifications(role: 'admin'))
              .any((n) => n['title'] == 'New support ticket'),
          isTrue);

      await db.addSupportMessage(
          id: db.newId(),
          ticketId: ticketId,
          senderRole: 'admin',
          message: 'We are checking this for you.');
      await db.addSupportMessage(
          id: db.newId(),
          ticketId: ticketId,
          senderRole: 'customer',
          message: 'Thank you.');
      final messages = await db.supportMessages(ticketId);
      expect(messages.length, 2);
      expect(messages.first['sender_role'], 'admin');
      expect(messages.last['message'], 'Thank you.');
      final custNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(custNotes.any((n) => n['title'] == 'Support replied'), isTrue);
      expect(
          (await db.getNotifications(role: 'admin'))
              .any((n) => n['title'] == 'Support ticket reply'),
          isTrue);

      await db.updateTicketStatus(ticketId, 'CLOSED');
      final closed = (await db.supportTickets(userId: actors.customerId)).first;
      expect(closed['status'], 'CLOSED');
      final afterClose = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(
          afterClose.any((n) => n['title'] == 'Support ticket CLOSED'), isTrue);
      final stats = await db.getAdminStats();
      expect(stats['openTickets'], 0);
    });

    test('booking chat conversation, messages, read receipts and notice',
        () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      final conv = await db.getOrCreateConversation(
        bookingId: bookingId,
        customerUserId: actors.customerId,
        providerUserId: actors.providerId,
      );
      final convId = '${conv['id']}';
      final again = await db.getOrCreateConversation(
        bookingId: bookingId,
        customerUserId: actors.customerId,
        providerUserId: actors.providerId,
      );
      expect(again['id'], convId);
      await db.sendChatMessage(
          conversationId: convId,
          senderUserId: actors.providerId,
          senderRole: 'provider',
          message: 'I am on the way.');
      await db.sendChatMessage(
          conversationId: convId,
          senderUserId: actors.customerId,
          senderRole: 'customer',
          message: 'Great, thanks.');
      final msgs = await db.getChatMessages(convId);
      expect(msgs.length, 2);
      expect(msgs.first['message'], 'I am on the way.');
      final custNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(custNotes.any((n) => n['title'] == 'New chat message'), isTrue);
      final provNotes = await db.getNotifications(
          userId: actors.providerId, role: 'provider');
      expect(provNotes.any((n) => n['title'] == 'New chat message'), isTrue);
      await db.markChatRead(convId, actors.customerId);
      final readByCustomer = await db.getChatMessages(convId);
      expect(
        readByCustomer
            .firstWhere((m) => m['sender_role'] == 'provider')['is_read'],
        1,
      );
      expect(
        readByCustomer
            .firstWhere((m) => m['sender_role'] == 'customer')['is_read'],
        0,
      );
      final convs = await db.getConversationsForUser(actors.customerId);
      expect(convs.length, 1);
      expect(convs.first['service_name'], 'AC Deep Cleaning & Service');
    });

    test('notifications can be marked read', () async {
      await createTestBooking(db, customerUserId: actors.customerId);
      final notes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(notes, isNotEmpty);
      final firstId = '${notes.first['id']}';
      await db.markNotificationRead(firstId);
      final after = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(after.firstWhere((n) => n['id'] == firstId)['is_read'], 1);
      await db.markAllNotificationsRead(actors.customerId);
      final allRead = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      final personal =
          allRead.where((n) => n['user_id'] == actors.customerId).toList();
      expect(personal, isNotEmpty);
      expect(personal.every((n) => n['is_read'] == 1), isTrue);
    });

    test('SOS report creation and admin resolution', () async {
      await db.createSos(
        userId: actors.customerId,
        type: 'Safety',
        description: 'Provider did not arrive',
      );
      var reports = await db.getSosReports();
      expect(reports.length, 1);
      expect(reports.first['status'], 'OPEN');
      await db.updateSosStatus('${reports.first['id']}', 'RESOLVED');
      reports = await db.getSosReports();
      expect(reports.first['status'], 'RESOLVED');
    });
  });

  group('reviews, provider profile and earnings', () {
    test('reviews validate rating, update provider average, reject duplicates',
        () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      await expectLater(
        db.createReview(
            id: db.newId(),
            bookingId: bookingId,
            rating: 6,
            customerUserId: actors.customerId),
        throwsA(isA<ArgumentError>()),
      );
      await db.createReview(
        id: db.newId(),
        bookingId: bookingId,
        rating: 5,
        comment: 'Great work',
        customerUserId: actors.customerId,
        providerUserId: actors.providerId,
      );
      var profile = await db.getProviderProfile(actors.providerId);
      expect((profile!['rating'] as num).toDouble(), 5.0);
      final list = await db.getReviews(providerUserId: actors.providerId);
      expect(list.length, 1);
      expect(list.first['comment'], 'Great work');
      expect(list.first['service_name'], 'AC Deep Cleaning & Service');
      // Duplicate review for the same booking violates the unique constraint.
      await expectLater(
        db.createReview(
          id: db.newId(),
          bookingId: bookingId,
          rating: 4,
          customerUserId: actors.customerId,
          providerUserId: actors.providerId,
        ),
        throwsA(anything),
      );
      // A review on another booking lowers the average.
      final booking2 =
          await createTestBooking(db, customerUserId: actors.customerId);
      await db.createReview(
        id: db.newId(),
        bookingId: booking2,
        rating: 3,
        comment: 'Okay',
        customerUserId: actors.customerId,
        providerUserId: actors.providerId,
      );
      profile = await db.getProviderProfile(actors.providerId);
      expect((profile!['rating'] as num).toDouble(), closeTo(4.0, 0.0001));
      final mine = await db.getReviews(customerUserId: actors.customerId);
      expect(mine.length, 2);
    });

    test('provider profile, skills, areas, availability and online status',
        () async {
      var profile = await db.getProviderProfile(actors.providerId);
      expect(profile!['verification_status'], 'APPROVED');
      expect(profile['is_available'], 1);
      await db.updateProviderProfile(actors.providerId, {
        'bio': 'Certified technician',
        'experience_years': 7,
        'service_area': 'South Gurgaon',
      });
      profile = await db.getProviderProfile(actors.providerId);
      expect(profile!['bio'], 'Certified technician');
      expect(profile['experience_years'], 7);

      await db.addProviderSkill(
          userId: actors.providerId,
          category: 'AC & Appliances',
          serviceName: 'AC Deep Cleaning & Service');
      final skills = await db.getProviderSkills(actors.providerId);
      expect(skills.length, 1);
      await db.removeProviderSkill('${skills.first['id']}');
      expect(await db.getProviderSkills(actors.providerId), isEmpty);

      await db.addProviderArea(userId: actors.providerId, area: 'Sector 45');
      final areas = await db.getProviderAreas(actors.providerId);
      expect(areas.first['area_name'], 'Sector 45');
      await db.removeProviderArea('${areas.first['id']}');
      expect(await db.getProviderAreas(actors.providerId), isEmpty);

      await db.setAvailabilityDay(
          userId: actors.providerId,
          day: 'Mon',
          start: '09:00',
          end: '18:00',
          available: true);
      await db.setAvailabilityDay(
          userId: actors.providerId,
          day: 'Mon',
          start: '09:00',
          end: '17:00',
          available: false);
      final avail = await db.getProviderAvailability(actors.providerId);
      expect(avail.length, 1);
      expect(avail.first['end_time'], '17:00');
      expect(avail.first['is_available'], 0);

      // KYC documents: upload + admin review + provider verification history.
      await db.addProviderDocument(
          userId: actors.providerId,
          type: 'Aadhaar',
          localPath: 'local/aadhaar.png');
      final docs = await db.getProviderDocuments(actors.providerId);
      expect(docs.length, 1);
      expect(docs.first['review_status'], 'PENDING');
      await db.reviewProviderDocument(
          docId: '${docs.first['id']}', status: 'APPROVED', note: 'Looks good');
      final reviewed = await db.getProviderDocuments(actors.providerId);
      expect(reviewed.first['review_status'], 'APPROVED');
      expect(reviewed.first['review_note'], 'Looks good');

      await db.setProviderOnline(actors.providerId, false);
      expect(
          (await db.getProviderProfile(actors.providerId))!['is_available'], 0);
    });

    test('provider verification is admin-only with valid status', () async {
      final pendingProvider = await registerAndLogin(db,
          name: 'Kyc Provider', phone: '9000000301', role: 'provider');
      expect(
        await db.setProviderVerification(
            userId: pendingProvider,
            status: 'APPROVED',
            adminUserId: actors.customerId),
        contains('Only an administrator'),
      );
      expect(
        await db.setProviderVerification(
            userId: pendingProvider,
            status: 'MAYBE',
            adminUserId: actors.adminId),
        contains('Unsupported verification status'),
      );
      expect(
        await db.setProviderVerification(
            userId: pendingProvider,
            status: 'APPROVED',
            note: 'KYC ok',
            adminUserId: actors.adminId),
        isNull,
      );
      final p = await db.getProviderProfile(pendingProvider);
      expect(p!['verification_status'], 'APPROVED');
      final notes =
          await db.getNotifications(userId: pendingProvider, role: 'provider');
      expect(notes.any((n) => n['title'] == 'Verification APPROVED'), isTrue);
      final stats = await db.getAdminStats();
      expect(stats['pendingKyc'], 0);
      final all = await db.getAllProvidersWithProfile();
      expect(all.any((r) => r['id'] == pendingProvider), isTrue);
    });
  });

  group('benefits, settings, audit and export', () {
    test('loyalty points can be added and debited with history', () async {
      await db.addLoyaltyPoints(
          userId: actors.customerId,
          points: 100,
          type: 'CREDIT',
          note: 'Signup bonus');
      await db.addLoyaltyPoints(
          userId: actors.customerId,
          points: 30,
          type: 'DEBIT',
          note: 'Redeemed');
      expect(await db.getLoyaltyPoints(actors.customerId), 70);
      final hist = await db.getLoyaltyHistory(actors.customerId);
      expect(hist.length, 2);
    });

    test('referrals, memberships and AMC subscriptions persist', () async {
      await db.createReferral(
          referrerUserId: actors.customerId, name: 'Neha', phone: '9000000401');
      final refs = await db.getReferrals(actors.customerId);
      expect(refs.length, 1);
      expect(refs.first['code'], startsWith('REF'));
      expect(refs.first['referred_name'], 'Neha');
      expect(refs.first['status'], 'PENDING');

      await db.createMembership(
          userId: actors.customerId,
          planName: 'Servia Plus',
          price: 999,
          benefits: 'Priority support');
      final memberships = await db.getMemberships(actors.customerId);
      expect(memberships.length, 1);
      expect(memberships.first['plan_name'], 'Servia Plus');
      expect(memberships.first['status'], 'ACTIVE');
      expect(
          DateTime.parse('${memberships.first['expires_at']}')
              .isAfter(DateTime.now()),
          isTrue);

      final plans = await db.getAmcPlans();
      expect(plans, isNotEmpty);
      await db.subscribeAmc(
          userId: actors.customerId,
          planId: '${plans.first['id']}',
          planName: '${plans.first['name']}');
      final subs = await db.getAmcSubscriptions(actors.customerId);
      expect(subs.length, 1);
      expect(subs.first['plan_name'], '${plans.first['name']}');
      expect(subs.first['status'], 'ACTIVE');
    });

    test('settings, audit logs, exports and admin listing', () async {
      expect(await db.getSetting('missing_key'), isNull);
      await db.setSetting('support_email', 'help@servia.local');
      expect(await db.getSetting('support_email'), 'help@servia.local');
      await db.setSetting('support_email', 'care@servia.local');
      expect(await db.getSetting('support_email'), 'care@servia.local');

      await db.logAudit(
          actorUserId: actors.adminId,
          actorRole: 'admin',
          action: 'custom_check',
          entityType: 'system',
          entityId: '1',
          details: 'Check export');
      final logs = await db.getAuditLogs(limit: 5);
      expect(logs.first['action'], 'custom_check');
      expect(logs.first['actor_role'], 'admin');

      final filtered = await db.listUsers(role: 'provider');
      expect(filtered.length, 1);
      expect(filtered.first['full_name'], 'Pro Provider');
      final search = await db.listUsers(q: 'cara');
      expect(search.length, 1);

      final export = await db.exportData();
      expect(export['exported_at'], isNotNull);
      expect(export.containsKey('users'), isTrue);
      expect((export['users'] as List).length, 3);
      expect(export.containsKey('bookings_v2'), isTrue);
      expect(export.containsKey('coupons_v2'), isTrue);
      expect(export.containsKey('audit_logs_v2'), isTrue);
    });
  });
}
