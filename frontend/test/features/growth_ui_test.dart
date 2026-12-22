import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servia/app/servia_app.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/core/providers/database_provider.dart';
import 'package:servia/features/admin/presentation/pages/admin_portal.dart';
import 'package:servia/features/customer/presentation/pages/customer_portal.dart';
import 'package:servia/features/provider/presentation/pages/provider_portal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';
import '../helpers/widget_harness.dart';

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  // Tapping the modal barrier dismisses the bottom sheet.
  await tester.tapAt(const Offset(4, 4));
  await tester.pumpAndSettle();
}

Future<String> _completeBooking(
  ServiaDatabase db,
  TestActors actors, {
  String paymentMethod = 'Cash on Service',
}) async {
  final id = await createTestBooking(
    db,
    customerUserId: actors.customerId,
    paymentMethod: paymentMethod,
  );
  for (final s in ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS', 'COMPLETED']) {
    final err = await db.updateBookingStatusV2(
      bookingId: id,
      status: s,
      note: 'lifecycle',
      actorRole: 'provider',
      actorUserId: actors.providerId,
    );
    expect(err, isNull, reason: 'transition to $s');
  }
  return id;
}

void main() {
  late ServiaDatabase db;
  late TestActors actors;

  setUp(() async {
    db = await openTestDatabase(forWidgets: true);
    actors = await seedActors(db);
  });

  tearDown(() async {
    await db.closeForTests();
  });

  testWidgets(
      'full app adapts from 320px to desktop, hides role pill on narrow '
      'screens, supports Hindi and keeps the theme toggle accessible',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: const ServiaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Servia'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Hindi directly from the login screen.
    await tester.tap(find.text('हिंदी'));
    await tester.pumpAndSettle();
    expect(find.text('सर्विया में आपका स्वागत है'), findsOneWidget);
    expect(find.text('ग्राहक लॉगिन'), findsOneWidget);
    expect(find.text('Customer login'), findsNothing);
    expect(tester.takeException(), isNull);

    // Log in as the customer in Hindi.
    final userField = find.widgetWithText(TextFormField, 'यूज़रनेम या फ़ोन');
    await tester.ensureVisible(userField);
    await tester.enterText(userField, 'cara');
    final passField = find.widgetWithText(TextFormField, 'पासवर्ड');
    await tester.ensureVisible(passField);
    await tester.enterText(passField, 'secret123');
    final loginBtn =
        find.widgetWithText(ElevatedButton, 'ग्राहक के रूप में लॉग इन करें');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('ग्राहक पोर्टल'), findsOneWidget);
    expect(find.text('होम'), findsWidgets);
    expect(find.text('CUSTOMER'), findsNothing);
    expect(find.byTooltip('थीम बदलें'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // All target widths render the shell without overflow. The role pill only
    // appears from 520px and logout from 560px, so the toggle never collides.
    for (final size in const [
      Size(320, 640),
      Size(360, 740),
      Size(390, 844),
      Size(520, 820),
      Size(768, 1024),
      Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'overflow at ${size.width}');
      if (size.width < 520) {
        expect(find.text('CUSTOMER'), findsNothing);
      } else {
        expect(find.text('CUSTOMER'), findsOneWidget);
      }
    }
    expect(find.text('ग्राहक पोर्टल'), findsOneWidget);
    expect(find.byTooltip('लॉग आउट'), findsOneWidget);
    expect(find.byTooltip('थीम बदलें'), findsOneWidget);

    // Theme toggle swaps to light mode without disturbing the layout.
    await tester.tap(find.byTooltip('थीम बदलें'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.light_mode_rounded), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'customer growth UI: recurring plans create a due booking, quotes can be '
      'approved, disputes raised and notification preferences toggled',
      (tester) async {
    final completedId = await _completeBooking(db, actors);
    final activeId =
        await createTestBooking(db, customerUserId: actors.customerId);
    expect(
      await db.updateBookingStatusV2(
        bookingId: activeId,
        status: 'ACCEPTED',
        note: 'accepted',
        actorRole: 'provider',
        actorUserId: actors.providerId,
      ),
      isNull,
    );
    expect(
      await db.submitBookingQuote(
        bookingId: activeId,
        providerUserId: actors.providerId,
        title: 'Gas refill',
        note: 'Required for cooling',
        items: [
          {'description': 'Gas refill', 'quantity': 2, 'unit_price': 100},
          {'description': 'Valve', 'quantity': 1, 'unit_price': 149},
        ],
      ),
      isNull,
    );

    await loginAndPump(
      tester,
      db,
      login: 'cara',
      password: 'secret123',
      role: 'customer',
      home: const CustomerPortal(),
    );

    // --- Recurring plans: create a monthly plan starting today. ---
    await _tapVisible(tester, find.text('Profile').first);
    await scrollBodyTo(tester, find.text('Recurring bookings'),
        anchor: find.text('Profile & settings'));
    await _tapVisible(tester, find.text('Recurring bookings').first);
    expect(find.text('Recurring bookings'), findsWidgets);
    expect(find.text('No recurring plans yet'), findsOneWidget);
    await _tapVisible(tester, find.text('New recurring plan').first);
    expect(find.text('Create plan'), findsOneWidget);
    final addressField = find.widgetWithText(TextField, 'Service address');
    if (addressField.evaluate().isNotEmpty) {
      await tester.ensureVisible(addressField);
      await tester.enterText(addressField, '12 Test Street, Gurgaon');
      await tester.pump();
    }
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Create plan'));
    expect(
      find.textContaining('Recurring plan created'),
      findsOneWidget,
    );
    final plans = await db.getRecurringPlans(actors.customerId);
    expect(plans.length, 1);
    expect(plans.first['status'], 'ACTIVE');
    final afterPlanBookings =
        await db.getBookings(customerUserId: actors.customerId);
    expect(afterPlanBookings.length, 3);
    expect(
      afterPlanBookings.any(
          (b) => '${b['recurring_plan_id'] ?? ''}' == '${plans.first['id']}'),
      isTrue,
    );
    await flushSnackBars(tester);
    await _closeSheet(tester);

    // --- Dispute centre: raise a dispute on the completed booking. ---
    await _tapVisible(tester, find.text('Bookings').first);
    await scrollBodyTo(tester, find.text('Raise dispute').first,
        anchor: find.text('My bookings'));
    await _tapVisible(tester, find.text('Raise dispute').first);
    expect(find.text('Raise a dispute'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Short title'),
      'AC stopped cooling',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'What happened?'),
      'The AC stopped cooling again the same evening after the service.',
    );
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Raise dispute'));
    expect(
      find.text(
          'Dispute raised. Support has been notified and can reply here.'),
      findsOneWidget,
    );
    final disputes = await db.getDisputes(customerUserId: actors.customerId);
    expect(disputes.length, 1);
    expect(disputes.first['booking_id'], completedId);
    await flushSnackBars(tester);
    await scrollBodyTo(tester, find.text('View dispute').first,
        anchor: find.text('My bookings'));
    expect(find.text('View dispute'), findsOneWidget);

    // --- Quotes: customer approves the provider's change order. ---
    await scrollBodyTo(tester, find.text('Quotes (1 pending)').first,
        anchor: find.text('My bookings'));
    await _tapVisible(tester, find.text('Quotes (1 pending)').first);
    expect(find.text('Quotes for approval'), findsOneWidget);
    expect(find.text('Gas refill'), findsWidgets);
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Approve quote'));
    expect(find.text('Approve quote?'), findsOneWidget);
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Approve quote').last);
    expect(find.text('Quote approved. Booking total updated.'), findsOneWidget);
    final quotes = await db.getBookingQuotes(activeId);
    expect(quotes.first['status'], 'APPROVED');
    final updatedBooking = await db.getBookingById(activeId);
    expect((updatedBooking!['total_amount'] as num).toDouble(),
        closeTo((647.82 + 411.82), 0.02));
    await flushSnackBars(tester);
    await _closeSheet(tester);

    // --- Notification preferences toggles persist immediately. ---
    await _tapVisible(tester, find.text('Profile').first);
    await scrollBodyTo(tester, find.text('Notification preferences'),
        anchor: find.text('Profile & settings'));
    await _tapVisible(tester, find.text('Notification preferences').first);
    expect(find.text('Notification preferences'), findsWidgets);
    expect(find.text('Booking updates'), findsOneWidget);
    final switches = find.byType(Switch);
    expect(switches, findsWidgets);
    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    final prefs = await db.getNotificationPreferences(actors.customerId);
    expect(prefs['booking'], isFalse);
    await _closeSheet(tester);
    await scrollBodyTo(tester, find.text('Dispute centre'),
        anchor: find.text('Profile & settings'));
    expect(find.text('Dispute centre'), findsOneWidget);
  });

  testWidgets(
      'provider growth UI: quote submission, payout request and statement '
      'are reachable without breaking the earnings page', (tester) async {
    await _completeBooking(db, actors);
    final activeId =
        await createTestBooking(db, customerUserId: actors.customerId);
    expect(
      await db.updateBookingStatusV2(
        bookingId: activeId,
        status: 'ACCEPTED',
        note: 'accepted',
        actorRole: 'provider',
        actorUserId: actors.providerId,
      ),
      isNull,
    );

    await loginAndPump(
      tester,
      db,
      login: 'proprovider',
      password: 'secret123',
      role: 'provider',
      home: const ProviderPortal(),
    );

    // Existing earnings history remains visible above the new payout panel.
    await _tapVisible(tester, find.text('Earnings').first);
    expect(find.textContaining('Earnings history (1)'), findsOneWidget);
    await scrollBodyTo(tester, find.text('Payouts & statements'),
        anchor: find.text('Earnings'));
    expect(find.text('Payouts & statements'), findsOneWidget);
    expect(find.text('Available to withdraw'), findsOneWidget);
    expect(find.text('₹550.65'), findsWidgets);

    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Request payout'));
    expect(find.text('Request payout'), findsWidgets);
    await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '200');
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Submit request'));
    expect(
      find.text('Payout request submitted. An administrator will review it.'),
      findsOneWidget,
    );
    final requests = await db.getPayoutRequests();
    expect(requests.length, 1);
    expect((requests.first['amount'] as num).toDouble(), closeTo(200, 0.01));
    expect(requests.first['status'], 'PENDING');
    await flushSnackBars(tester);

    // Statement sheet opens with CSV and PDF options.
    await scrollBodyTo(tester, find.text('Statement').first,
        anchor: find.text('Earnings'));
    await _tapVisible(tester, find.text('Statement').first);
    expect(find.text('Download PDF statement'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'CSV'), findsOneWidget);
    await _closeSheet(tester);

    // Provider submits a quote from an active job.
    await _tapVisible(tester, find.text('Jobs').first);
    await scrollBodyTo(tester, find.text('Quote').first,
        anchor: find.text('Jobs'));
    await _tapVisible(tester, find.text('Quote').first);
    expect(find.text('Quotes & change orders'), findsOneWidget);
    await _tapVisible(tester, find.text('Add quote / change order'));
    expect(find.text('New quote / change order'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'Quote title'), 'Gas refill');
    await tester.enterText(
        find.widgetWithText(TextField, 'Item 1 description'), 'Gas refill');
    await tester.enterText(find.widgetWithText(TextField, 'Qty'), '2');
    await tester.enterText(
        find.widgetWithText(TextField, 'Unit price (₹)'), '100');
    await tester.pump();
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Send quote'));
    expect(
      find.text('Quote sent to the customer for approval.'),
      findsOneWidget,
    );
    final quotes = await db.getBookingQuotes(activeId);
    expect(quotes.length, 1);
    expect(quotes.first['status'], 'PENDING');
    expect(quotes.first['title'], 'Gas refill');
    await flushSnackBars(tester);
    await _closeSheet(tester);

    // Profile exposes disputes and notification preferences actions.
    await _tapVisible(tester, find.text('Profile').first);
    await scrollBodyTo(tester, find.text('Disputes'),
        anchor: find.text('Profile & settings'));
    expect(find.text('Disputes'), findsWidgets);
    await scrollBodyTo(tester, find.text('Notification preferences'),
        anchor: find.text('Profile & settings'));
    expect(find.text('Notification preferences'), findsOneWidget);
  });

  testWidgets(
      'admin growth UI: payouts review, disputes, demo studio validation and '
      'ops scorecards/exports all open without errors', (tester) async {
    final completedId = await _completeBooking(db, actors);
    expect(
      await db.requestPayout(
          providerUserId: actors.providerId, amount: 200, note: 'Weekly'),
      isNull,
    );
    expect(
      await db.raiseDispute(
        bookingId: completedId,
        customerUserId: actors.customerId,
        category: 'Service quality',
        title: 'AC stopped cooling',
        description: 'The AC stopped cooling again the same evening.',
      ),
      isNull,
    );
    final activeId =
        await createTestBooking(db, customerUserId: actors.customerId);
    final exported = await db.exportData();
    final validJson = const JsonEncoder.withIndent('  ').convert(exported);

    await loginAndPump(
      tester,
      db,
      login: 'root',
      password: 'secret123',
      role: 'admin',
      home: const AdminPortal(),
    );

    // Dispatch preview works from a booking card.
    await _tapVisible(tester, find.text('Bookings').first);
    await scrollBodyTo(tester, find.text('Preview dispatch').first,
        anchor: find.text('Bookings'));
    await _tapVisible(tester, find.text('Preview dispatch').first);
    expect(find.text('Smart dispatch preview'), findsOneWidget);
    expect(find.text('Auto-assign the top-ranked provider'), findsOneWidget);
    await _closeSheet(tester);

    // --- Payouts review: approve then mark paid. ---
    await _tapVisible(tester, find.text('Payouts').first);
    expect(find.text('Payouts'), findsWidgets);
    expect(find.text('Pro Provider'), findsOneWidget);
    expect(find.text('₹200'), findsWidgets);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Approve'));
    expect(find.text('Approve payout?'), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Confirm'));
    expect(find.text('Payout approved.'), findsOneWidget);
    expect((await db.getPayoutRequests()).first['status'], 'APPROVED');
    await flushSnackBars(tester);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Mark paid'));
    expect(find.text('Mark payout as paid?'), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Confirm'));
    expect(find.text('Payout marked as PAID.'), findsOneWidget);
    expect((await db.getPayoutRequests()).first['status'], 'PAID');
    expect(find.text('Export payouts CSV'), findsOneWidget);
    await flushSnackBars(tester);

    // --- Disputes queue and conversation room. ---
    await _tapVisible(tester, find.text('Disputes').first);
    expect(find.text('Disputes'), findsWidgets);
    expect(find.text('AC stopped cooling'), findsOneWidget);
    await _tapVisible(tester, find.text('AC stopped cooling'));
    expect(
      find.textContaining('The AC stopped cooling again the same evening.'),
      findsWidgets,
    );
    expect(find.text('Start review'), findsOneWidget);
    expect(find.text('Resolve with refund'), findsOneWidget);
    await _closeSheet(tester);

    // --- Demo studio: invalid backup is rejected, valid backup validates. ---
    await _tapVisible(tester, find.text('Demo studio').first);
    expect(find.text('Demo studio'), findsWidgets);
    expect(find.text('Load demo workspace'), findsOneWidget);
    expect(find.text('Reset workspace'), findsOneWidget);
    final backupField = find.widgetWithText(TextField, 'Backup JSON');
    await tester.ensureVisible(backupField);
    await tester.enterText(backupField, 'not-json');
    await tester.pump();
    await _tapVisible(
        tester, find.widgetWithText(OutlinedButton, 'Validate backup'));
    expect(find.text('Backup has 1 problem(s)'), findsOneWidget);
    expect(find.textContaining('Backup is not valid JSON'), findsOneWidget);
    await tester.enterText(backupField, validJson);
    await tester.pump();
    await _tapVisible(
        tester, find.widgetWithText(OutlinedButton, 'Validate backup'));
    expect(find.text('Backup is valid — ready to restore.'), findsOneWidget);
    expect(find.textContaining('Version 4'), findsOneWidget);

    // Load the demo workspace through the confirmation dialog.
    await scrollBodyTo(tester, find.text('Load demo workspace').first,
        anchor: find.text('Demo studio'));
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Load demo workspace'));
    expect(find.text('Load demo workspace?'), findsOneWidget);
    await _tapVisible(tester,
        find.widgetWithText(ElevatedButton, 'Load demo workspace').last);
    expect(find.textContaining('Demo workspace loaded'), findsOneWidget);
    final demoUsers = await db.listUsers();
    expect(demoUsers.any((u) => u['username'] == 'demo_customer'), isTrue);
    expect(activeId, isNotEmpty);
    await flushSnackBars(tester);

    // --- Ops & exports scorecards, exports and dispatch settings. ---
    await _tapVisible(tester, find.text('Ops & exports').first);
    expect(find.text('Ops & exports'), findsWidgets);
    await scrollBodyTo(tester, find.text('Ops scorecards'));
    expect(find.text('Completion rate'), findsOneWidget);
    expect(find.text('Payout liability'), findsOneWidget);
    await scrollBodyTo(tester, find.text('CSV exports'));
    expect(find.text('Bookings CSV'), findsOneWidget);
    expect(find.text('Disputes CSV'), findsOneWidget);
    expect(find.text('Payouts CSV'), findsOneWidget);
    expect(find.text('Providers CSV'), findsOneWidget);
    expect(find.text('SLA queue CSV'), findsOneWidget);
    expect(find.text('Ops scorecards CSV'), findsOneWidget);
    await scrollBodyTo(tester, find.text('Dispatch settings'));
    expect(find.text('Provider accept timeout'), findsOneWidget);
    await _tapVisible(
        tester, find.widgetWithText(OutlinedButton, 'Process expired offers'));
    expect(find.text('No offers have passed their accept deadline.'),
        findsOneWidget);
    await flushSnackBars(tester);
    await scrollBodyTo(tester, find.text('Provider scorecards (2)'));
    expect(find.textContaining('Provider scorecards'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new admin sections fit a 320px screen without overflow',
      (tester) async {
    await _completeBooking(db, actors);
    await db.requestPayout(providerUserId: actors.providerId, amount: 200);
    await loginAndPump(
      tester,
      db,
      login: 'root',
      password: 'secret123',
      role: 'admin',
      home: const AdminPortal(),
      size: const Size(320, 640),
    );
    expect(tester.takeException(), isNull);

    for (final label in const [
      'Payouts',
      'Disputes',
      'Demo studio',
      'Ops & exports',
    ]) {
      await tester.tap(find.byTooltip('All sections'));
      await tester.pumpAndSettle();
      final sheetItem = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(label),
      );
      await tester.scrollUntilVisible(
        sheetItem,
        90,
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.pumpAndSettle();
      await tester.tap(sheetItem.last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$label at 320px');
      expect(find.text(label), findsWidgets);
    }
  });
}
