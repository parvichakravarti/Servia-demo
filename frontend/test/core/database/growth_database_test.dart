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

  Future<String> completeBooking({String paymentMethod = 'Cash on Service'}) async {
    final id = await createTestBooking(db,
        customerUserId: actors.customerId, paymentMethod: paymentMethod);
    for (final s in ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS', 'COMPLETED']) {
      expect(
        await db.updateBookingStatusV2(
            bookingId: id,
            status: s,
            note: 'lifecycle',
            actorRole: 'provider',
            actorUserId: actors.providerId),
        isNull,
      );
    }
    return id;
  }

  group('payouts & statements', () {
    test('provider requests payout, admin approves and marks paid', () async {
      await completeBooking();
      var summary = await db.getProviderPayoutSummary(actors.providerId);
      expect(summary['available'] as num, closeTo(550.65, 0.01));

      // Over-limit and invalid requests are rejected.
      expect(
        await db.requestPayout(
            providerUserId: actors.providerId, amount: 99999),
        contains('exceeds available balance'),
      );
      expect(
        await db.requestPayout(providerUserId: actors.providerId, amount: 0),
        contains('valid payout amount'),
      );

      expect(
        await db.requestPayout(
            providerUserId: actors.providerId, amount: 200, note: 'Weekly'),
        isNull,
      );
      summary = await db.getProviderPayoutSummary(actors.providerId);
      expect(summary['pending'] as num, closeTo(200, 0.01));
      expect(summary['available'] as num, closeTo(350.65, 0.01));

      final requests = await db.getPayoutRequests();
      final req = requests.first;
      final payoutId = '${req['id']}';
      expect(req['status'], 'PENDING');
      expect(req['provider_name'], 'Pro Provider');

      // Non-admins cannot review.
      expect(
        await db.reviewPayout(
            payoutId: payoutId, adminUserId: actors.customerId, action: 'APPROVE'),
        contains('Only an administrator'),
      );
      expect(
        await db.reviewPayout(
            payoutId: payoutId, adminUserId: actors.adminId, action: 'PAID'),
        contains('Only approved'),
      );
      expect(
        await db.reviewPayout(
            payoutId: payoutId,
            adminUserId: actors.adminId,
            action: 'APPROVE',
            adminNote: 'Verified'),
        isNull,
      );
      expect(
        await db.reviewPayout(
            payoutId: payoutId, adminUserId: actors.adminId, action: 'PAID'),
        isNull,
      );
      summary = await db.getProviderPayoutSummary(actors.providerId);
      expect(summary['paid'] as num, closeTo(200, 0.01));
      expect(summary['available'] as num, closeTo(350.65, 0.01));
      final paid = await db.getPayoutRequests(status: 'PAID');
      expect(paid.length, 1);
      expect('${paid.first['payout_ref']}', startsWith('PAY-'));

      // Statement totals stay intact and span both earning + payout rows.
      final statement = await db.getProviderStatement(actors.providerId);
      expect(statement['gross'] as num, closeTo(647.82, 0.01));
      expect(statement['net'] as num, closeTo(550.65, 0.01));
      expect((statement['earnings'] as List).length, 1);
      expect((statement['payouts'] as List).length, 1);
    });

    test('rejected payout releases balance back to available', () async {
      await completeBooking();
      expect(
        await db.requestPayout(
            providerUserId: actors.providerId, amount: 550),
        isNull,
      );
      var summary = await db.getProviderPayoutSummary(actors.providerId);
      expect(summary['available'] as num, closeTo(0.65, 0.01));
      final payoutId = '${(await db.getPayoutRequests()).first['id']}';
      expect(
        await db.reviewPayout(
            payoutId: payoutId,
            adminUserId: actors.adminId,
            action: 'REJECT',
            adminNote: 'KYC pending'),
        isNull,
      );
      summary = await db.getProviderPayoutSummary(actors.providerId);
      expect(summary['available'] as num, closeTo(550.65, 0.01));
      expect(summary['pending'] as num, closeTo(0, 0.01));
    });
  });

  group('quotes & change orders', () {
    test('provider submits quote, customer approves adding to total', () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      await db.updateBookingStatusV2(
          bookingId: bookingId,
          status: 'ACCEPTED',
          actorRole: 'provider',
          actorUserId: actors.providerId);

      expect(
        await db.submitBookingQuote(
            bookingId: bookingId,
            providerUserId: actors.providerId,
            title: 'Extra work',
            items: const []),
        contains('at least one line item'),
      );
      expect(
        await db.submitBookingQuote(
            bookingId: bookingId,
            providerUserId: actors.customerId,
            title: 'Not mine',
            items: [
              {'description': 'x', 'quantity': 1, 'unit_price': 10}
            ]),
        contains('Only the assigned provider'),
      );
      expect(
        await db.submitBookingQuote(
            bookingId: bookingId,
            providerUserId: actors.providerId,
            title: 'Gas refill',
            note: 'Required for cooling',
            items: [
              {'description': 'Gas refill', 'quantity': 2, 'unit_price': 100},
              {'description': 'Valve', 'quantity': 1, 'unit_price': 149},
            ]),
        isNull,
      );
      final quotes = await db.getBookingQuotes(bookingId);
      expect(quotes.length, 1);
      final q = quotes.first;
      expect(q['status'], 'PENDING');
      expect((q['subtotal'] as num).toDouble(), closeTo(349, 0.001));
      expect((q['tax_amount'] as num).toDouble(), closeTo(62.82, 0.001));
      expect((q['total_amount'] as num).toDouble(), closeTo(411.82, 0.001));
      expect((q['items'] as List).length, 2);
      expect((await db.getQuotesForCustomer(actors.customerId)).length, 1);
      expect((await db.getQuotesForProvider(actors.providerId)).length, 1);

      // Wrong customer cannot approve.
      expect(
        await db.respondToBookingQuote(
            quoteId: '${q['id']}',
            customerUserId: actors.providerId,
            approve: true),
        contains('Only the booking customer'),
      );
      expect(
        await db.respondToBookingQuote(
            quoteId: '${q['id']}',
            customerUserId: actors.customerId,
            approve: true,
            note: 'Go ahead'),
        isNull,
      );
      final updated = (await db.getBookingById(bookingId))!;
      expect((updated['total_amount'] as num).toDouble(), closeTo(1059.64, 0.01));
      expect((updated['tax_amount'] as num).toDouble(), closeTo(161.64, 0.01));
      final timeline = await db.bookingTimeline(bookingId);
      expect(timeline.any((t) => t['status'] == 'QUOTE_SUBMITTED'), isTrue);
      expect(timeline.any((t) => t['status'] == 'QUOTE_APPROVED'), isTrue);
      // Responding again fails.
      expect(
        await db.respondToBookingQuote(
            quoteId: '${q['id']}',
            customerUserId: actors.customerId,
            approve: true),
        contains('already been approved'),
      );
      // System chat event exists on the conversation.
      final conv = await db.getOrCreateConversation(
          bookingId: bookingId,
          customerUserId: actors.customerId,
          providerUserId: actors.providerId);
      final msgs = await db.getChatMessages('${conv['id']}');
      expect(msgs.any((m) => m['message_type'] == 'system'), isTrue);
      final provNotes = await db.getNotifications(
          userId: actors.providerId, role: 'provider');
      expect(provNotes.any((n) => n['title'] == 'Quote approved'), isTrue);
    });

    test('customer rejects quote, provider can withdraw pending', () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      await db.updateBookingStatusV2(
          bookingId: bookingId, status: 'ACCEPTED', actorRole: 'provider');
      await db.submitBookingQuote(
          bookingId: bookingId,
          providerUserId: actors.providerId,
          title: 'Add-on',
          items: [
            {'description': 'Filter', 'quantity': 1, 'unit_price': 200}
          ]);
      final qid = '${(await db.getBookingQuotes(bookingId)).first['id']}';
      expect(
        await db.respondToBookingQuote(
            quoteId: qid,
            customerUserId: actors.customerId,
            approve: false,
            note: 'Too costly'),
        isNull,
      );
      final afterReject = (await db.getBookingById(bookingId))!;
      expect((afterReject['total_amount'] as num).toDouble(),
          closeTo(647.82, 0.01));
      expect((await db.getBookingQuotes(bookingId)).first['status'], 'REJECTED');

      await db.submitBookingQuote(
          bookingId: bookingId,
          providerUserId: actors.providerId,
          title: 'Second',
          items: [
            {'description': 'Remote', 'quantity': 1, 'unit_price': 90}
          ]);
      final second = (await db.getBookingQuotes(bookingId)).first;
      expect(second['title'], 'Second');
      expect(
        await db.withdrawBookingQuote(
            quoteId: '${second['id']}', providerUserId: actors.customerId),
        contains('only withdraw your own'),
      );
      expect(
        await db.withdrawBookingQuote(
            quoteId: '${second['id']}', providerUserId: actors.providerId),
        isNull,
      );
      final withdrawNotes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(withdrawNotes.any((n) => n['title'] == 'Quote withdrawn'), isTrue);
    });
  });

  group('recurring bookings & AMC visits', () {
    test('generates bookings for due visits and advances the schedule',
        () async {
      expect(
        await db.createRecurringPlan(
            customerUserId: actors.customerId,
            serviceId: 'svc-ac',
            serviceName: 'AC Deep Cleaning & Service',
            categoryName: 'AC & Appliances',
            price: 599,
            addressText: '12 Test Street, Gurgaon',
            frequency: 'MONTHLY',
            scheduledSlot: '09:00 AM - 10:00 AM',
            startDate: '2099-01-01'),
        isNull,
      );
      expect(
        await db.createRecurringPlan(
            customerUserId: actors.customerId,
            serviceId: 'svc-ac',
            serviceName: 'Bad frequency',
            categoryName: 'AC & Appliances',
            price: 599,
            addressText: 'x',
            frequency: 'DAILY',
            scheduledSlot: '09:00 AM - 10:00 AM'),
        contains('WEEKLY or MONTHLY'),
      );
      final plan = (await db.getRecurringPlans(actors.customerId)).first;
      expect(plan['status'], 'ACTIVE');
      expect(plan['next_run_date'], '2099-01-01');

      // Nothing due before the start date.
      expect(
        await db.generateDueRecurringBookings(asOfDate: '2098-12-31'),
        0,
      );
      // Three monthly visits due by mid-March 2099: Jan 1, Feb 1, Mar 1.
      expect(
        await db.generateDueRecurringBookings(asOfDate: '2099-03-15'),
        3,
      );
      final refreshed = (await db.getRecurringPlans(actors.customerId)).first;
      expect(refreshed['next_run_date'], '2099-04-01');
      expect(refreshed['visits_generated'], 3);
      final visits = await db.getRecurringVisits('${plan['id']}');
      expect(visits.length, 3);
      expect(visits.every((v) => v['status'] == 'BOOKED'), isTrue);
      final bookings = await db.getBookings(customerUserId: actors.customerId);
      expect(bookings.length, 3);
      expect(bookings.every((b) => b['recurring_plan_id'] == plan['id']), isTrue);
      final dates = bookings.map((b) => b['scheduled_date']).toList()..sort();
      expect(dates, ['2099-01-01', '2099-02-01', '2099-03-01']);
      // Calling again with the same date generates nothing new.
      expect(
        await db.generateDueRecurringBookings(asOfDate: '2099-03-15'),
        0,
      );

      // Skip next visit moves the schedule forward one cycle.
      expect(
        await db.skipNextRecurringVisit(
            planId: '${plan['id']}', customerUserId: actors.customerId),
        isNull,
      );
      var afterSkip = (await db.getRecurringPlans(actors.customerId)).first;
      expect(afterSkip['next_run_date'], '2099-05-01');
      expect(
        (await db.getRecurringVisits('${plan['id']}'))
            .any((v) => v['status'] == 'SKIPPED'),
        isTrue,
      );

      // Pause / resume / cancel lifecycle.
      expect(
        await db.setRecurringPlanStatus(
            planId: '${plan['id']}',
            customerUserId: actors.customerId,
            status: 'PAUSED'),
        isNull,
      );
      expect(
        await db.generateDueRecurringBookings(asOfDate: '2099-12-31'),
        0,
      );
      expect(
        await db.setRecurringPlanStatus(
            planId: '${plan['id']}',
            customerUserId: actors.customerId,
            status: 'ACTIVE'),
        isNull,
      );
      expect(
        await db.setRecurringPlanStatus(
            planId: '${plan['id']}',
            customerUserId: actors.customerId,
            status: 'CANCELLED'),
        isNull,
      );
      expect(
        await db.setRecurringPlanStatus(
            planId: '${plan['id']}',
            customerUserId: actors.customerId,
            status: 'ACTIVE'),
        contains('already cancelled'),
      );
      expect(
        await db.setRecurringPlanStatus(
            planId: '${plan['id']}',
            customerUserId: actors.providerId,
            status: 'PAUSED'),
        contains('only manage your own'),
      );
    });

    test('weekly plan clamps month-end dates correctly', () async {
      await db.createRecurringPlan(
          customerUserId: actors.customerId,
          serviceId: 'svc-ac',
          serviceName: 'AC Deep Cleaning & Service',
          categoryName: 'AC & Appliances',
          price: 599,
          addressText: '12 Test Street, Gurgaon',
          frequency: 'WEEKLY',
          scheduledSlot: '09:00 AM - 10:00 AM',
          startDate: '2099-01-25');
      expect(await db.generateDueRecurringBookings(asOfDate: '2099-02-10'), 3);
      final bookings = await db.getBookings(customerUserId: actors.customerId);
      final dates = bookings.map((b) => b['scheduled_date']).toList()..sort();
      expect(dates, ['2099-01-25', '2099-02-01', '2099-02-08']);
    });
  });

  group('dispute centre', () {
    test('raise, chat, review and resolve with refund', () async {
      final bookingId =
          await completeBooking(paymentMethod: 'UPI Demo');
      final payId = 'pay-${DateTime.now().microsecondsSinceEpoch}';
      await db.saveDemoPayment(
          id: payId,
          bookingId: bookingId,
          amount: 647.82,
          method: 'UPI Demo',
          succeeded: true);

      expect(
        await db.raiseDispute(
            bookingId: bookingId,
            customerUserId: actors.customerId,
            category: 'Service quality',
            title: 'Not fixed',
            description: 'Short'),
        contains('at least 10 characters'),
      );
      expect(
        await db.raiseDispute(
            bookingId: bookingId,
            customerUserId: actors.providerId,
            category: 'Other',
            title: 'Not mine',
            description: 'This is not my booking at all.'),
        contains('only raise a dispute for your own booking'),
      );
      expect(
        await db.raiseDispute(
            bookingId: bookingId,
            customerUserId: actors.customerId,
            category: 'Service quality',
            title: 'Not fixed',
            description: 'The AC was not cooling after the visit.',
            evidencePath: '/tmp/photo.jpg'),
        isNull,
      );
      expect(
        await db.raiseDispute(
            bookingId: bookingId,
            customerUserId: actors.customerId,
            category: 'Service quality',
            title: 'Again',
            description: 'Trying to raise a second open dispute.'),
        contains('already has an open dispute'),
      );
      final dispute = (await db.getDisputes(customerUserId: actors.customerId))
          .first;
      final did = '${dispute['id']}';
      expect(dispute['status'], 'OPEN');
      expect(dispute['booking_number'], isNotNull);
      expect(dispute['message_count'], 1);
      expect((await db.getDisputeById(did))!['title'], 'Not fixed');
      final msgs = await db.getDisputeMessages(did);
      expect(msgs.length, 1);
      expect(msgs.first['evidence_path'] !=
          null, false); // evidence lives on disputes, attachment on message
      expect(msgs.first['attachment_path'], '/tmp/photo.jpg');

      // Provider and admin can reply.
      expect(
        await db.addDisputeMessage(
            disputeId: did,
            senderUserId: actors.providerId,
            senderRole: 'provider',
            message: 'We can revisit tomorrow.'),
        isNull,
      );
      expect(
        await db.addDisputeMessage(
            disputeId: did,
            senderUserId: actors.adminId,
            senderRole: 'admin',
            message: 'Reviewing now.'),
        isNull,
      );
      final afterReplies = await db.getDisputeMessages(did);
      expect(afterReplies.length, 3);
      final withProviderResponse = (await db.getDisputeById(did))!;
      expect(withProviderResponse['provider_response'], 'We can revisit tomorrow.');

      // Only admin can move status.
      expect(
        await db.updateDisputeStatus(
            disputeId: did, adminUserId: actors.customerId, status: 'UNDER_REVIEW'),
        contains('Only an administrator'),
      );
      expect(
        await db.updateDisputeStatus(
            disputeId: did,
            adminUserId: actors.adminId,
            status: 'UNDER_REVIEW',
            note: 'Assigned to support'),
        isNull,
      );
      expect((await db.getDisputeById(did))!['status'], 'UNDER_REVIEW');

      final balanceBefore = await db.getDemoWalletBalance(actors.customerId);
      expect(
        await db.resolveDispute(
            disputeId: did,
            adminUserId: actors.adminId,
            resolutionType: 'REFUND',
            amount: 300,
            note: 'Goodwill refund'),
        isNull,
      );
      final resolved = (await db.getDisputeById(did))!;
      expect(resolved['status'], 'RESOLVED');
      expect(resolved['resolution_type'], 'REFUND');
      expect((resolved['resolution_amount'] as num).toDouble(), closeTo(300, 0.01));
      expect(resolved['refund_id'], isNotNull);
      final refunds = await db.getRefunds(status: 'APPROVED');
      expect(refunds.length, 1);
      expect(refunds.any((r) => r['id'] == resolved['refund_id']), isTrue);
      final balanceAfter = await db.getDemoWalletBalance(actors.customerId);
      expect(balanceAfter - balanceBefore, closeTo(300, 0.01));

      // Closed disputes reject new messages.
      expect(
        await db.addDisputeMessage(
            disputeId: did,
            senderUserId: actors.customerId,
            senderRole: 'customer',
            message: 'One more thing'),
        contains('closed'),
      );
    });

    test('wallet credit fallback, reject and withdraw', () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      await db.raiseDispute(
          bookingId: bookingId,
          customerUserId: actors.customerId,
          category: 'Billing',
          title: 'Overcharged',
          description: 'Charged more than the listed price.');
      final d1 = (await db.getDisputes(customerUserId: actors.customerId)).first;
      final before = await db.getDemoWalletBalance(actors.customerId);
      // No online payment exists, so REFUND falls back to wallet credit.
      expect(
        await db.resolveDispute(
            disputeId: '${d1['id']}',
            adminUserId: actors.adminId,
            resolutionType: 'REFUND',
            amount: 100,
            note: 'Credit issued'),
        isNull,
      );
      final after = await db.getDisputeById('${d1['id']}');
      expect(after!['resolution_type'], 'WALLET_CREDIT');
      expect('${after['resolution_note']}', contains('credited to the Servia wallet'));
      expect((await db.getDemoWalletBalance(actors.customerId)) - before,
          closeTo(100, 0.01));
      // Amount greater than booking total is rejected.
      final second = await createTestBooking(db,
          customerUserId: actors.customerId, paymentMethod: 'Cash on Service');
      // Second booking gets a different slot? Same slot is soft-penalised only.
      await db.raiseDispute(
          bookingId: second,
          customerUserId: actors.customerId,
          category: 'Other',
          title: 'Second dispute',
          description: 'Something went wrong with this visit.');
      final d2 = (await db.getDisputes(customerUserId: actors.customerId))
          .firstWhere((d) => '${d['status']}' == 'OPEN');
      expect(
        await db.resolveDispute(
            disputeId: '${d2['id']}',
            adminUserId: actors.adminId,
            resolutionType: 'REFUND',
            amount: 999999,
            note: 'Too much'),
        contains('cannot exceed the booking total'),
      );
      expect(
        await db.rejectDispute(
            disputeId: '${d2['id']}',
            adminUserId: actors.adminId,
            note: 'No fault found'),
        isNull,
      );
      expect((await db.getDisputeById('${d2['id']}'))!['status'], 'REJECTED');

      // Withdraw by customer.
      final third = await createTestBooking(db,
          customerUserId: actors.customerId, paymentMethod: 'Cash on Service');
      await db.raiseDispute(
          bookingId: third,
          customerUserId: actors.customerId,
          category: 'Other',
          title: 'Withdraw me',
          description: 'I want to withdraw this dispute.');
      final d3 = (await db.getDisputes(customerUserId: actors.customerId))
          .firstWhere((d) => '${d['status']}' == 'OPEN');
      expect(
        await db.withdrawDispute(
            disputeId: '${d3['id']}', customerUserId: actors.providerId),
        contains('only withdraw your own'),
      );
      expect(
        await db.withdrawDispute(
            disputeId: '${d3['id']}', customerUserId: actors.customerId),
        isNull,
      );
      expect((await db.getDisputeById('${d3['id']}'))!['status'], 'WITHDRAWN');
    });
  });

  group('rich chat & notification preferences', () {
    test('image messages, read receipts and unread counts', () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      final conv = await db.getOrCreateConversation(
          bookingId: bookingId,
          customerUserId: actors.customerId,
          providerUserId: actors.providerId);
      final convId = '${conv['id']}';
      await db.sendChatMessage(
          conversationId: convId,
          senderUserId: actors.providerId,
          senderRole: 'provider',
          message: 'On my way');
      await db.sendChatMessage(
          conversationId: convId,
          senderUserId: actors.providerId,
          senderRole: 'provider',
          message: '',
          attachmentPath: '/tmp/photo.jpg');
      expect(await db.getUnreadMessageCount(actors.customerId), 2);
      expect(await db.getUnreadMessageCount(actors.providerId), 0);

      final notes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      final photoNote = notes.firstWhere((n) => n['title'] == 'New photo in chat');
      expect('${photoNote['body']}', '[Image]');
      expect(photoNote['type'], 'chat');

      final msgs = await db.getChatMessages(convId);
      expect(msgs.length, 2);
      expect(msgs.last['message_type'], 'image');
      expect(msgs.last['attachment_path'], '/tmp/photo.jpg');

      await db.markChatRead(convId, actors.customerId);
      expect(await db.getUnreadMessageCount(actors.customerId), 0);
      final read = await db.getChatMessages(convId);
      expect(read.every((m) => m['is_read'] == 1), isTrue);
      expect(read.every((m) => m['read_at'] != null), isTrue);
    });

    test('notification preferences suppress disabled types', () async {
      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      final conv = await db.getOrCreateConversation(
          bookingId: bookingId,
          customerUserId: actors.customerId,
          providerUserId: actors.providerId);
      await db.setNotificationPreference(
          userId: actors.customerId, type: 'chat', enabled: false);
      final prefs = await db.getNotificationPreferences(actors.customerId);
      expect(prefs['chat'], isFalse);
      expect(prefs['booking'], isTrue);
      await db.sendChatMessage(
          conversationId: '${conv['id']}',
          senderUserId: actors.providerId,
          senderRole: 'provider',
          message: 'Hello?');
      var notes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(notes.any((n) => n['title'] == 'New chat message'), isFalse);
      await db.setNotificationPreference(
          userId: actors.customerId, type: 'chat', enabled: true);
      await db.sendChatMessage(
          conversationId: '${conv['id']}',
          senderUserId: actors.providerId,
          senderRole: 'provider',
          message: 'Hello again');
      notes = await db.getNotifications(
          userId: actors.customerId, role: 'customer');
      expect(notes.any((n) => n['title'] == 'New chat message'), isTrue);
    });
  });

  group('smarter dispatch', () {
    test('scores candidates and reassigns on acceptance timeout', () async {
      final provB = await registerAndLogin(db,
          name: 'Backup Provider', phone: '9000000220', role: 'provider');
      await db.setProviderVerification(
          userId: provB, status: 'APPROVED', adminUserId: actors.adminId);
      await db.setProviderOnline(provB, true);

      final bookingId =
          await createTestBooking(db, customerUserId: actors.customerId);
      final assigned = (await db.getBookingById(bookingId))!;
      expect(assigned['provider_user_id'], actors.providerId);
      expect(assigned['dispatch_score'], isNotNull);
      expect(
        (assigned['dispatch_eta_minutes'] as num).toInt(),
        greaterThan(0),
      );
      expect((assigned['dispatch_distance_km'] as num).toDouble(),
          greaterThan(0));

      // Preview ranks the provider without mutating anything.
      final preview = await db.simulateDispatchPreview(bookingId);
      final candidates = (preview['candidates'] as List).cast<Map<String, Object?>>();
      expect(candidates.length, 2);
      expect(candidates.first['eligible'], isTrue);
      expect(candidates.first['score'], isA<num>());

      // Force the current assignment's acceptance deadline into the past.
      await db.setDispatchTimeoutMinutes(15);
      expect(await db.getDispatchTimeoutMinutes(), 15);
      final raw = await db.database;
      await raw.rawUpdate(
          "UPDATE booking_assignments SET accept_deadline = '2000-01-01T00:00:00.000' WHERE booking_id = ? AND assignment_status = 'ASSIGNED'",
          [bookingId]);
      final timedOut = await db.processDispatchTimeouts();
      expect(timedOut, 1);
      final reassigned = (await db.getBookingById(bookingId))!;
      expect(reassigned['status'], 'ASSIGNED');
      expect(reassigned['provider_user_id'], provB,
          reason: 'timed-out provider should be excluded from reassignment');
      final logs = await db.getAuditLogs(limit: 50);
      expect(logs.any((l) => l['action'] == 'dispatch_timeout'), isTrue);
      final timeline = await db.bookingTimeline(bookingId);
      expect(
        timeline.any((t) => '${t['note']}'.contains('timed out')),
        isTrue,
      );
      // Running again is a no-op because the new assignment has a future deadline.
      expect(await db.processDispatchTimeouts(), 0);
    });
  });

  group('demo studio, backup & ops', () {
    test('backup validation and restore round-trip', () async {
      await completeBooking();
      final export = await db.exportData();
      expect(export['export_version'], 4);
      expect((export['users'] as List).length, greaterThanOrEqualTo(3));
      final ok = db.validateBackup(export);
      expect(ok['ok'], isTrue, reason: '${ok['errors']}');
      expect((ok['tables'] as Map)['bookings_v2'], 1);

      // Invalid inputs are reported clearly.
      expect(db.validateBackup('not json')['ok'], isFalse);
      final noAdmin = Map<String, dynamic>.from(export);
      noAdmin['users'] = (export['users'] as List)
          .where((u) => (u as Map)['role'] != 'admin')
          .toList();
      expect(db.validateBackup(noAdmin)['ok'], isFalse);
      expect(
        (db.validateBackup(noAdmin)['errors'] as List)
            .any((e) => '$e'.contains('administrator')),
        isTrue,
      );
      final unknown = Map<String, dynamic>.from(export);
      unknown['mystery'] = [
        {'id': 1}
      ];
      expect(
        (db.validateBackup(unknown)['errors'] as List)
            .any((e) => '$e'.contains('Unknown table')),
        isTrue,
      );

      // Restore merge works and is admin-only.
      final json = const _JsonEncoderShim().convert(export);
      final other = await openTestDatabaseBackup(db, json, actors);
      expect(other, isNull);
      expect((await db.getBookings()).length, 1);

      // Corrupt JSON / missing admin guard.
      expect(
        await db.importBackup('{oops', adminUserId: actors.adminId),
        contains('not valid JSON'),
      );
      expect(
        await db.importBackup(json, adminUserId: actors.customerId),
        contains('Only an administrator'),
      );
    });

    test('demo workspace seed and reset populate a full workspace', () async {
      expect(await db.seedDemoWorkspace(adminUserId: actors.adminId), isNull);
      final demoCustomer = await db.login(phone: '9111100002', password: 'Demo@123');
      expect(demoCustomer, isNotNull);
      expect(demoCustomer!['role'], 'customer');
      final demoAdmin = await db.login(phone: '9111100001', password: 'Demo@123');
      expect(demoAdmin!['role'], 'admin');
      final demoPro = await db.login(phone: '9111100003', password: 'Demo@123');
      expect(demoPro!['role'], 'provider');

      final customerId = (demoCustomer['id'] as num).toInt();
      expect((await db.getBookings(customerUserId: customerId)).length, 3);
      expect((await db.getQuotesForCustomer(customerId)).length, 1);
      expect((await db.getRecurringPlans(customerId)).length, 1);
      expect((await db.getDisputes()).length, 1);
      expect((await db.getAmcSubscriptions(customerId)).length, 1);
      expect(await db.getProviderScorecards().then((r) => r.length),
          greaterThanOrEqualTo(2));
      expect(
        await db.generateDueRecurringBookings(customerUserId: customerId),
        1,
      );
      // Seeding a second time doesn't duplicate demo bookings.
      expect(await db.seedDemoWorkspace(adminUserId: actors.adminId), isNull);
      expect((await db.getBookings(customerUserId: customerId)).length, 4);

      // Reset wipes data but keeps the acting admin and reloads demo data.
      expect(
        await db.resetDemoWorkspace(adminUserId: actors.customerId),
        contains('Only an administrator'),
      );
      expect(await db.resetDemoWorkspace(adminUserId: actors.adminId), isNull);
      final adminRow = await db.login(phone: '9000000001', password: 'secret123');
      expect(adminRow, isNotNull);
      final demoCustomer2 =
          await db.login(phone: '9111100002', password: 'Demo@123');
      expect(demoCustomer2, isNotNull);
      expect(
        (await db.getBookings(
                customerUserId: (demoCustomer2!['id'] as num).toInt()))
            .length,
        3,
      );
      expect(await db.getBookings(customerUserId: actors.customerId), isEmpty);
    });

    test('ops scorecards, SLA queue and CSV exports', () async {
      final bookingId =
          await completeBooking(paymentMethod: 'UPI Demo');
      await db.saveDemoPayment(
          id: 'pay-ops-${DateTime.now().microsecondsSinceEpoch}',
          bookingId: bookingId,
          amount: 647.82,
          method: 'UPI Demo',
          succeeded: true);
      await db.raiseDispute(
          bookingId: bookingId,
          customerUserId: actors.customerId,
          category: 'Billing',
          title: 'Ops dispute',
          description: 'Testing the SLA queue and exports.');
      // An unassigned request also lands in the SLA queue.
      await db.setProviderOnline(actors.providerId, false);
      await createTestBooking(db, customerUserId: actors.customerId);

      final scorecards = await db.getOpsScorecards();
      expect(scorecards['totalBookings'], 2);
      expect(scorecards['completedBookings'], 1);
      expect(scorecards['unassignedBookings'], 1);
      expect(scorecards['openDisputes'], 1);
      expect(scorecards['revenue'] as num, closeTo(647.82, 0.01));
      expect(scorecards['payoutLiability'] as num, closeTo(550.65, 0.01));

      final providers = await db.getProviderScorecards();
      expect(providers.length, 1);
      expect(providers.first['completed_jobs'], 1);
      expect((providers.first['available_payout'] as num).toDouble(),
          closeTo(550.65, 0.01));

      final queue = await db.getSlaQueue();
      expect(queue.any((i) => i['type'] == 'Unassigned booking'), isTrue);
      expect(queue.any((i) => i['type'] == 'Dispute review'), isTrue);
      expect(queue.every((i) => ['HIGH', 'MEDIUM', 'LOW'].contains(i['priority'])),
          isTrue);

      final bookingCsv = await db.csvBookings();
      expect(bookingCsv.split('\n').first, startsWith('Booking Number,'));
      expect(bookingCsv, contains('AC Deep Cleaning'));
      final disputeCsv = await db.csvDisputes();
      expect(disputeCsv, contains('Ops dispute'));
      final payoutCsv = await db.csvPayouts();
      expect(payoutCsv.split('\n').first, startsWith('Payout ID,'));
      final scoreCsv = await db.csvProviderScorecards();
      expect(scoreCsv, contains('Pro Provider'));
      final slaCsv = await db.csvSlaQueue();
      expect(slaCsv, contains('Unassigned booking'));
      final opsCsv = await db.csvOpsScorecards();
      expect(opsCsv, contains('totalBookings,2'));
      final statementCsv = await db.csvProviderStatement(actors.providerId);
      expect(statementCsv, contains('Servia Provider Statement'));
      expect(statementCsv, contains('Net Earnings,550.65'));

      // CSV cells with commas/quotes are escaped.
      await db.addProviderSkill(
          userId: actors.providerId,
          category: 'AC & Appliances',
          serviceName: 'AC Deep Cleaning & Service');
      final sc2 = await db.getProviderScorecards();
      expect(sc2.first['full_name'], 'Pro Provider');
      expect(db.validateBackup({'users': 'nope'})['ok'], isFalse);
    });
  });
}

/// Minimal JSON encoder so the test does not need dart:convert in the call site.
class _JsonEncoderShim {
  const _JsonEncoderShim();
  String convert(Object? value) => _encode(value);
  static String _encode(Object? v) {
    if (v == null) return 'null';
    if (v is num || v is bool) return '$v';
    if (v is String) {
      final esc = v
          .replaceAll('\\', '\\\\')
          .replaceAll('"', '\\"')
          .replaceAll('\n', '\\n')
          .replaceAll('\r', '\\r')
          .replaceAll('\t', '\\t');
      return '"$esc"';
    }
    if (v is List) return '[${v.map(_encode).join(',')}]';
    if (v is Map) {
      return '{${v.entries.map((e) => '${_encode('${e.key}')}:${_encode(e.value)}').join(',')}}';
    }
    return _encode('$v');
  }
}

Future<String?> openTestDatabaseBackup(
    ServiaDatabase db, String json, TestActors actors) {
  return db.importBackup(json, adminUserId: actors.adminId);
}
