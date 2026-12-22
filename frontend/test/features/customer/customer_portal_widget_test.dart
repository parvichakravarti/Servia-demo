import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/core/providers/session_provider.dart';
import 'package:servia/features/customer/presentation/pages/customer_portal.dart';

import '../../helpers/test_db.dart';
import '../../helpers/widget_harness.dart';

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Taps a control that triggers a transient loading indicator (for example
/// the checkout button while the demo payment dialog is open). `pumpAndSettle`
/// cannot be used while an indeterminate progress indicator is animating, so
/// frames are pumped manually instead.
Future<void> _tapWhileLoading(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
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
      'customer dashboard shows live greeting, wallet, quick actions, '
      'upcoming bookings and working service search', (tester) async {
    await db.topUpDemoWallet(
        userId: actors.customerId, amount: 250, method: 'UPI Demo');
    await createTestBooking(db, customerUserId: actors.customerId);
    await loginAndPump(
      tester,
      db,
      login: 'cara',
      password: 'secret123',
      role: 'customer',
      home: const CustomerPortal(),
    );

    expect(find.text('Customer Portal'), findsOneWidget);
    expect(find.textContaining('Hello, Cara'), findsOneWidget);
    expect(find.text('What do you need help with today?'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.text('Book a service'), findsWidgets);
    expect(find.text('My bookings'), findsWidgets);
    expect(find.text('Wallet & payments'), findsOneWidget);
    expect(find.text('Help & support'), findsOneWidget);
    expect(find.text('WELCOME OFFER'), findsOneWidget);
    expect(
        find.textContaining('Flat ₹50 off your first booking'), findsOneWidget);
    expect(find.text('Demo wallet'), findsOneWidget);
    expect(find.text('Loyalty & referrals'), findsOneWidget);

    // Home search jumps to the Services tab with a real, filtered query.
    await tester.enterText(find.byType(TextField).first, 'RO Water');
    await tester.pump();
    await _tapVisible(tester, find.byTooltip('Search services'));

    expect(find.text('Services'), findsWidgets);
    expect(find.text('RO Water Purifier Service'), findsWidgets);
    expect(find.text('AC Deep Cleaning & Service'), findsNothing);
    expect(find.byTooltip('Clear search'), findsOneWidget);

    // Clearing the search restores the full catalogue.
    await _tapVisible(tester, find.byTooltip('Clear search'));
    expect(find.text('AC Deep Cleaning & Service'), findsWidgets);
    expect(find.text('RO Water Purifier Service'), findsWidgets);

    // Back on Home the upcoming booking is rendered from SQLite.
    await _tapVisible(tester, find.text('Home'));
    expect(find.textContaining('Hello, Cara'), findsOneWidget);
    await scrollBodyTo(
      tester,
      find.text('Upcoming bookings'),
      anchor: find.textContaining('Hello, Cara'),
    );
    expect(find.text('Upcoming bookings'), findsOneWidget);
    expect(find.text('AC Deep Cleaning & Service'), findsWidgets);

    // Favourites can be toggled from a service card and persist locally.
    await _tapVisible(tester, find.text('Services').first);
    final favButton = find.byTooltip('Add to favourites').first;
    await _tapVisible(tester, favButton);
    final favs = await db.getFavorites(actors.customerId);
    expect(favs.map((f) => f['item_id']), contains('svc-ac'));
    expect(find.byTooltip('Remove from favourites'), findsWidgets);
    await flushSnackBars(tester);
  });

  testWidgets(
      'customer can book a service with a coupon, complete a demo payment, '
      'top up the wallet (failure + success) and request a refund',
      (tester) async {
    await loginAndPump(
      tester,
      db,
      login: 'cara',
      password: 'secret123',
      role: 'customer',
      home: const CustomerPortal(),
    );

    await _tapVisible(tester, find.text('Services'));
    expect(find.text('Services'), findsWidgets);

    // Open the booking sheet for the AC service.
    await _tapVisible(tester, find.text('Book now').first);
    expect(find.text('Book AC Deep Cleaning & Service'), findsOneWidget);
    expect(find.text('Coupon & offers'), findsOneWidget);
    expect(find.textContaining('Confirm booking'), findsOneWidget);

    // Invalid coupon shows a real validation error; a valid one is applied.
    await tester.enterText(
        find.widgetWithText(TextField, 'Coupon code'), 'BOGUS');
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Apply'));
    expect(find.text('Invalid coupon code.'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextField, 'Coupon code'), 'welcome50');
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Apply'));
    expect(find.textContaining('Coupon WELCOME50 applied'), findsOneWidget);

    // Confirm booking opens the local demo payment dialog.
    await _tapWhileLoading(tester, find.textContaining('Confirm booking'));
    expect(find.text('Demo UPI (Demo)'), findsOneWidget);
    expect(find.textContaining('This is a local simulation'), findsOneWidget);
    expect(find.text('Simulate failure'), findsOneWidget);
    expect(find.text('Simulate success'), findsOneWidget);

    await tester.tap(find.text('Simulate success'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('Booking created successfully'), findsOneWidget);
    expect(find.textContaining('Demo payment successful'), findsOneWidget);

    final bookings = await db.getBookings(customerUserId: actors.customerId);
    expect(bookings.length, 1);
    final booking = bookings.first;
    expect(booking['status'], 'ASSIGNED');
    expect(booking['provider_user_id'], actors.providerId);
    expect(booking['payment_status'], 'PAID');
    expect(booking['payment_method'], 'Demo UPI');
    expect(booking['coupon_code'], 'WELCOME50');
    expect((booking['discount_amount'] as num).toDouble(), 50.0);
    expect((booking['total_amount'] as num).toDouble(), closeTo(647.82, 0.01));
    final coupon =
        (await db.getCoupons()).firstWhere((c) => c['code'] == 'WELCOME50');
    expect(coupon['used_count'], 1);
    var payments = await db.paymentHistory(userId: actors.customerId);
    expect(payments.length, 1);
    expect(payments.first['status'], 'SUCCESS');
    expect((payments.first['amount'] as num).toDouble(), closeTo(647.82, 0.01));

    await flushSnackBars(tester);

    // Wallet: failed top-up is cancelled, successful top-up persists.
    await _tapVisible(tester, find.text('Wallet'));
    expect(find.text('Wallet & payments'), findsOneWidget);
    expect(find.text('DEMO WALLET BALANCE'), findsOneWidget);
    expect(find.textContaining('Payment history (1)'), findsOneWidget);

    await _tapVisible(tester, find.text('+ ₹100'));
    expect(find.text('Demo Wallet (Demo)'), findsOneWidget);
    await tester.tap(find.text('Simulate failure'));
    await tester.pumpAndSettle();
    expect(find.text('Top-up cancelled (demo).'), findsOneWidget);
    expect(await db.getDemoWalletBalance(actors.customerId), 0);
    await flushSnackBars(tester);

    await _tapVisible(tester, find.text('+ ₹199'));
    expect(find.text('Demo Wallet (Demo)'), findsOneWidget);
    await tester.tap(find.text('Simulate success'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wallet topped up'), findsOneWidget);
    expect(await db.getDemoWalletBalance(actors.customerId), 199);
    await flushSnackBars(tester);
    expect(find.textContaining('Payment history (2)'), findsOneWidget);
    expect(find.text('TOP-UP'), findsOneWidget);

    // Request a refund from the successful booking payment.
    await scrollBodyTo(
      tester,
      find.text('Request refund'),
      anchor: find.text('Wallet & payments'),
    );
    await _tapVisible(tester, find.text('Request refund'));
    expect(find.text('Request refund (demo)'), findsOneWidget);
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    expect(find.text('Refund request submitted (demo).'), findsOneWidget);
    final refunds = await db.getRefunds();
    expect(refunds.length, 1);
    expect(refunds.first['status'], 'PENDING');
    expect(await db.getCustomerRefunds(actors.customerId), isNotEmpty);
    await flushSnackBars(tester);
    expect(find.textContaining('Refund requests (1)'), findsOneWidget);
  });

  testWidgets(
      'failed demo payment during checkout still records the booking and a '
      'FAILED payment row', (tester) async {
    await loginAndPump(
      tester,
      db,
      login: 'cara',
      password: 'secret123',
      role: 'customer',
      home: const CustomerPortal(),
    );
    await _tapVisible(tester, find.text('Services').first);
    await _tapVisible(tester, find.text('Book now').first);
    await _tapWhileLoading(tester, find.textContaining('Confirm booking'));
    expect(find.text('Demo UPI (Demo)'), findsOneWidget);

    await tester.tap(find.text('Simulate failure'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('Booking created successfully'), findsOneWidget);
    expect(find.textContaining('Demo payment failed'), findsOneWidget);
    final bookings = await db.getBookings(customerUserId: actors.customerId);
    expect(bookings.length, 1);
    expect(bookings.first['status'], 'ASSIGNED');
    expect(bookings.first['payment_status'], 'FAILED');
    final payments = await db.paymentHistory(userId: actors.customerId);
    expect(payments.length, 1);
    expect(payments.first['status'], 'FAILED');
    final stats = await db.getAdminStats();
    expect((stats['demoRevenue'] as num).toDouble(), 0);
    await flushSnackBars(tester);
  });

  testWidgets('profile forms update account details and change password',
      (tester) async {
    final container = await loginAndPump(
      tester,
      db,
      login: 'cara',
      password: 'secret123',
      role: 'customer',
      home: const CustomerPortal(),
    );

    await _tapVisible(tester, find.text('Profile'));
    expect(find.text('Profile & settings'), findsOneWidget);
    expect(find.text('Cara Customer'), findsWidgets);

    // --- Edit profile ---
    await scrollBodyTo(tester, find.text('Edit profile'),
        anchor: find.text('Profile & settings'));
    await _tapVisible(tester, find.text('Edit profile'));
    expect(find.text('Edit account details'), findsOneWidget);
    final dialog = find.byType(AlertDialog);
    await tester.enterText(
      find.descendant(
          of: dialog, matching: find.widgetWithText(TextField, 'Full name')),
      'Cara Updated',
    );
    await tester.enterText(
      find.descendant(
          of: dialog, matching: find.widgetWithText(TextField, 'Email')),
      'cara.updated@servia.test',
    );
    await tester.enterText(
      find.descendant(
          of: dialog, matching: find.widgetWithText(TextField, 'Phone')),
      '9000000999',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Account details updated.'), findsOneWidget);
    final users = await db.listUsers();
    final me = users.firstWhere((u) => u['id'] == actors.customerId);
    expect(me['full_name'], 'Cara Updated');
    expect(me['email'], 'cara.updated@servia.test');
    expect(me['phone'], '9000000999');
    expect(container.read(sessionProvider).name, 'Cara Updated');
    await flushSnackBars(tester);

    // --- Change password (wrong current password rejected, then updated) ---
    await scrollBodyTo(tester, find.text('Change password'),
        anchor: find.text('Profile & settings'));
    await _tapVisible(tester, find.text('Change password'));
    expect(find.text('Change password'), findsWidgets);
    Finder pw(String label) => find.widgetWithText(TextField, label);
    await tester.enterText(pw('Current password'), 'not-the-password');
    await tester.enterText(pw('New password (min 6 chars)'), 'newsecret1');
    await tester.enterText(pw('Confirm new password'), 'newsecret1');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change password'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Current password is incorrect'), findsOneWidget);
    await flushSnackBars(tester);

    await _tapVisible(tester, find.text('Change password'));
    await tester.enterText(pw('Current password'), 'secret123');
    await tester.enterText(pw('New password (min 6 chars)'), 'newsecret1');
    await tester.enterText(pw('Confirm new password'), 'newsecret1');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change password'));
    await tester.pumpAndSettle();
    expect(find.text('Password changed successfully.'), findsOneWidget);
    expect(await db.login(phone: 'cara', password: 'secret123'), isNull);
    expect(await db.login(phone: 'cara', password: 'newsecret1'), isNotNull);
    await flushSnackBars(tester);
  });

  testWidgets(
      'mobile layout uses bottom navigation, keeps every tab usable and '
      'does not overflow', (tester) async {
    await createTestBooking(db, customerUserId: actors.customerId);
    await loginAndPump(
      tester,
      db,
      login: 'cara',
      password: 'secret123',
      role: 'customer',
      home: const CustomerPortal(),
      size: const Size(390, 844),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Customer Portal'), findsOneWidget);
    expect(find.byTooltip('Home'), findsOneWidget);
    expect(find.byTooltip('Services'), findsOneWidget);
    expect(find.byTooltip('Bookings'), findsOneWidget);
    expect(find.byTooltip('Wallet'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Services tab with search.
    await _tapVisible(tester, find.byTooltip('Services'));
    expect(find.text('Services'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'RO Water');
    await tester.pumpAndSettle();
    expect(find.text('RO Water Purifier Service'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Bookings tab lists the seeded booking.
    await _tapVisible(tester, find.byTooltip('Bookings'));
    expect(find.text('My bookings'), findsOneWidget);
    expect(find.text('AC Deep Cleaning & Service'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Wallet tab.
    await _tapVisible(tester, find.byTooltip('Wallet'));
    expect(find.text('Wallet & payments'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Profile tab.
    await _tapVisible(tester, find.byTooltip('Profile'));
    expect(find.text('Profile & settings'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
