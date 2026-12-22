import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/features/provider/presentation/pages/provider_portal.dart';

import '../../helpers/test_db.dart';
import '../../helpers/widget_harness.dart';

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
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
      'provider dashboard shows live earnings/availability from SQLite and '
      'the online toggle persists', (tester) async {
    // One completed job (creates an earning) and one active assigned job.
    final done = await createTestBooking(db, customerUserId: actors.customerId);
    for (final status in ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS', 'COMPLETED']) {
      expect(
        await db.updateBookingStatusV2(
          bookingId: done,
          status: status,
          actorRole: 'provider',
          actorUserId: actors.providerId,
        ),
        isNull,
      );
    }
    await createTestBooking(db, customerUserId: actors.customerId);
    // Weekly availability rows drive the "Availability this week" section.
    for (final day in ['Mon', 'Tue', 'Wed']) {
      await db.setAvailabilityDay(
        userId: actors.providerId,
        day: day,
        start: '09:00',
        end: '18:00',
        available: true,
      );
    }

    await loginAndPump(
      tester,
      db,
      login: 'proprovider',
      password: 'secret123',
      role: 'provider',
      home: const ProviderPortal(),
    );

    expect(find.text('Provider Portal'), findsOneWidget);
    expect(find.text('Provider dashboard'), findsOneWidget);
    expect(find.textContaining('Welcome back, Pro'), findsOneWidget);
    expect(find.text('You are online'), findsOneWidget);
    expect(find.text("Today's earnings"), findsOneWidget);
    expect(find.textContaining('₹550.65'), findsWidgets,
        reason: '15% commission on ₹647.82 leaves ₹550.65 net');
    expect(find.text('Completed jobs'), findsOneWidget);

    await scrollBodyTo(tester, find.text('Availability this week'),
        anchor: find.text('Provider dashboard'));
    expect(find.text('Availability this week'), findsOneWidget);

    await scrollBodyTo(tester, find.text('Weekly net earnings (demo)'),
        anchor: find.text('Provider dashboard'));
    expect(find.text('Weekly net earnings (demo)'), findsOneWidget);

    await scrollBodyTo(tester, find.text('Active jobs (1)'),
        anchor: find.text('Provider dashboard'));
    expect(find.text('Active jobs (1)'), findsOneWidget);
    expect(find.text('AC Deep Cleaning & Service'), findsWidgets);

    // Toggle availability off through the real switch. Scroll back to the top
    // of the dashboard list first (the switch card is lazily disposed).
    final bodyScrollable = find
        .ancestor(
          of: find.text('Active jobs (1)'),
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(bodyScrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    await scrollBodyTo(tester, find.byType(Switch),
        anchor: find.text('Provider dashboard'));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsOneWidget);
    expect(
        (await db.getProviderProfile(actors.providerId))!['is_available'], 0);
    expect(find.text('You are now offline.'), findsOneWidget);
    await flushSnackBars(tester);

    // And back online.
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('You are online'), findsOneWidget);
    expect(
        (await db.getProviderProfile(actors.providerId))!['is_available'], 1);
    expect(find.text('You are now available for jobs.'), findsOneWidget);
    await flushSnackBars(tester);
  });

  testWidgets(
      'provider job workflow: accept, arrive, reject wrong OTP, verify real '
      'OTP, complete and see earnings', (tester) async {
    final bookingId =
        await createTestBooking(db, customerUserId: actors.customerId);
    final otp = '${(await db.getBookingById(bookingId))!['otp_code']}';
    await loginAndPump(
      tester,
      db,
      login: 'proprovider',
      password: 'secret123',
      role: 'provider',
      home: const ProviderPortal(),
    );

    await _tapVisible(tester, find.text('Jobs'));
    expect(find.text('Jobs'), findsWidgets);
    expect(find.text('AC Deep Cleaning & Service'), findsWidgets);
    expect(find.text('Accept job'), findsOneWidget);

    // Accept the assigned job.
    await _tapVisible(tester, find.text('Accept job'));
    expect((await db.getBookingById(bookingId))!['status'], 'ACCEPTED');
    expect(find.text('Mark arrived'), findsOneWidget);

    // Mark arrived.
    await _tapVisible(tester, find.text('Mark arrived'));
    expect((await db.getBookingById(bookingId))!['status'], 'ARRIVED');
    expect(find.text('Verify OTP & start'), findsOneWidget);

    // Wrong OTP is rejected with a real error and no status change.
    await _tapVisible(tester, find.text('Verify OTP & start'));
    expect(find.text('Enter customer OTP'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'OTP'), '0000');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Verify & start'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid OTP. Please try again.'), findsOneWidget);
    expect((await db.getBookingById(bookingId))!['status'], 'ARRIVED');
    await flushSnackBars(tester);

    // Correct OTP moves the job to IN_PROGRESS.
    await _tapVisible(tester, find.text('Verify OTP & start'));
    await tester.enterText(find.widgetWithText(TextField, 'OTP'), otp);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Verify & start'));
    await tester.pumpAndSettle();
    expect((await db.getBookingById(bookingId))!['status'], 'IN_PROGRESS');
    expect(find.text('Complete job'), findsOneWidget);
    await flushSnackBars(tester);

    // Complete with work notes.
    await _tapVisible(tester, find.text('Complete job'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Work notes (optional)'),
      'Cleaned coils and replaced filter',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Mark completed'));
    await tester.pumpAndSettle();

    final completed = (await db.getBookingById(bookingId))!;
    expect(completed['status'], 'COMPLETED');
    expect(find.textContaining('Job completed'), findsOneWidget);
    final timeline = await db.bookingTimeline(bookingId);
    expect(
      timeline.map((t) => t['status']),
      containsAllInOrder([
        'REQUESTED',
        'ASSIGNED',
        'ACCEPTED',
        'ARRIVED',
        'IN_PROGRESS',
        'COMPLETED'
      ]),
    );
    expect('${timeline.last['note']}', contains('Cleaned coils'));
    final earnings = await db.getProviderEarnings(actors.providerId);
    expect(earnings.length, 1);
    expect((earnings.first['net_amount'] as num).toDouble(),
        closeTo(550.647, 0.001));
    expect(await db.getLoyaltyPoints(actors.customerId), 64);
    expect(find.text('Invoice PDF'), findsOneWidget);
    await flushSnackBars(tester);

    // Earnings tab reflects the newly created payout.
    await _tapVisible(tester, find.text('Earnings'));
    expect(find.text('Earnings'), findsWidgets);
    expect(find.textContaining('Earnings history (1)'), findsOneWidget);
    expect(find.textContaining('₹550.65'), findsWidgets);
  });

  testWidgets('provider mobile layout uses bottom nav without overflow',
      (tester) async {
    await createTestBooking(db, customerUserId: actors.customerId);
    await loginAndPump(
      tester,
      db,
      login: 'proprovider',
      password: 'secret123',
      role: 'provider',
      home: const ProviderPortal(),
      size: const Size(390, 844),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Provider Portal'), findsOneWidget);
    expect(find.byTooltip('Dashboard'), findsOneWidget);
    expect(find.byTooltip('Jobs'), findsOneWidget);
    expect(find.byTooltip('Earnings'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsOneWidget);
    expect(find.text('Provider dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _tapVisible(tester, find.byTooltip('Jobs'));
    expect(find.text('Jobs'), findsWidgets);
    expect(find.text('Accept job'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _tapVisible(tester, find.byTooltip('Profile'));
    expect(find.text('Profile & settings'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
