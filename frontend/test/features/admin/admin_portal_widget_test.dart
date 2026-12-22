import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/core/widgets/servia_ui.dart';
import 'package:servia/features/admin/presentation/pages/admin_portal.dart';

import '../../helpers/test_db.dart';
import '../../helpers/widget_harness.dart';

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Taps an item in the desktop sidebar. The sidebar is the first ListView in
/// the tree, so labels that also appear in the page body resolve to the nav.
Future<void> _tapSidebar(WidgetTester tester, String label) async {
  final finder = find.descendant(
    of: find.byType(ListView).first,
    matching: find.text(label),
  );
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _statValue(WidgetTester tester, String label) {
  final card = find.widgetWithText(StatCard, label);
  expect(card, findsOneWidget, reason: 'StatCard "$label" should be visible');
  return tester.widget<StatCard>(card).value;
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
      'admin dashboard shows live SQLite-derived stats, charts, KYC overview '
      'and recent activity', (tester) async {
    // A pending provider plus one completed, paid booking.
    expect(
      await db.createAccount(
        fullName: 'Pending Pro',
        username: 'pendingpro',
        phone: '9000000004',
        email: 'pending@servia.test',
        password: 'secret123',
        role: 'provider',
      ),
      isNull,
    );
    final bookingId =
        await createTestBooking(db, customerUserId: actors.customerId);
    await db.saveDemoPayment(
      id: db.newId(),
      bookingId: bookingId,
      amount: 647.82,
      method: 'Demo UPI',
      succeeded: true,
    );
    for (final status in ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS', 'COMPLETED']) {
      expect(
        await db.updateBookingStatusV2(
          bookingId: bookingId,
          status: status,
          actorRole: 'provider',
          actorUserId: actors.providerId,
        ),
        isNull,
      );
    }
    // Wallet top-ups must not be counted as demo revenue.
    await db.topUpDemoWallet(userId: actors.customerId, amount: 500);

    await loginAndPump(
      tester,
      db,
      login: 'root',
      password: 'secret123',
      role: 'admin',
      home: const AdminPortal(),
    );

    expect(find.text('Admin Portal'), findsOneWidget);
    expect(find.text('Admin dashboard'), findsOneWidget);
    expect(find.textContaining('Live operational data'), findsOneWidget);
    expect(find.text('Export summary PDF'), findsOneWidget);

    // Stat cards are fed by getAdminStats() over the local database.
    expect(_statValue(tester, 'Customers'), '1');
    expect(_statValue(tester, 'Providers'), '2');
    expect(_statValue(tester, 'Pending KYC'), '1');
    expect(_statValue(tester, 'Total bookings'), '1');
    expect(_statValue(tester, 'Active bookings'), '0');
    expect(_statValue(tester, 'Completed'), '1');
    expect(_statValue(tester, 'Cancelled'), '0');
    expect(_statValue(tester, 'Demo revenue'), '₹647.82');

    // Charts are built from real grouped queries.
    await scrollBodyTo(
      tester,
      find.text('Revenue — last 7 days (demo)'),
      anchor: find.text('Admin dashboard'),
    );
    expect(find.text('Revenue — last 7 days (demo)'), findsOneWidget);
    expect(find.text('Bookings by status'), findsOneWidget);

    // KYC overview lists the pending provider and links to the review page.
    await scrollBodyTo(
      tester,
      find.text('KYC overview'),
      anchor: find.text('Admin dashboard'),
    );
    expect(find.text('KYC overview'), findsOneWidget);
    expect(find.text('Pending Pro'), findsOneWidget);
    expect(find.text('KYC PENDING'), findsOneWidget);

    // Recent activity is rendered from the audit log.
    await scrollBodyTo(
      tester,
      find.text('Recent activity'),
      anchor: find.text('Admin dashboard'),
    );
    expect(find.text('Recent activity'), findsOneWidget);
    expect(find.text('No activity has been recorded yet.'), findsNothing);
    expect(find.text('All logs'), findsOneWidget);

    // Top services section is derived from bookings.
    await scrollBodyTo(
      tester,
      find.text('Top services'),
      anchor: find.text('Admin dashboard'),
    );
    expect(find.text('Top services'), findsOneWidget);
    expect(find.text('AC Deep Cleaning & Service'), findsWidgets);

    // Review providers shortcut opens the real Providers & KYC page.
    await scrollBodyTo(
      tester,
      find.text('KYC overview'),
      anchor: find.text('Admin dashboard'),
    );
    await _tapVisible(tester, find.text('Review providers'));
    expect(find.text('Providers & KYC'), findsOneWidget);
    expect(find.text('Pending KYC (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'admin approves pending KYC, confirms destructive suspend/block actions '
      'and creates a user who can authenticate with a hashed password',
      (tester) async {
    expect(
      await db.createAccount(
        fullName: 'Pending Pro',
        username: 'pendingpro',
        phone: '9000000004',
        email: 'pending@servia.test',
        password: 'secret123',
        role: 'provider',
      ),
      isNull,
    );
    await loginAndPump(
      tester,
      db,
      login: 'root',
      password: 'secret123',
      role: 'admin',
      home: const AdminPortal(),
    );

    // --- Approve KYC ---
    await _tapSidebar(tester, 'Providers');
    expect(find.text('Providers & KYC'), findsOneWidget);
    expect(find.text('Pending KYC (1)'), findsOneWidget);
    expect(find.text('KYC PENDING'), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Approve'));
    expect(
        find.text('Pending Pro verification set to APPROVED.'), findsOneWidget);
    final pendingPro =
        (await db.listUsers()).firstWhere((u) => u['username'] == 'pendingpro');
    final pendingProId = pendingPro['id'] as int;
    expect(
      (await db.getProviderProfile(pendingProId))!['verification_status'],
      'APPROVED',
    );
    final audit = await db.getAuditLogs(limit: 10);
    expect(
      audit.any((a) =>
          a['action'] == 'provider_verification_APPROVED' &&
          a['actor_user_id'] == actors.adminId),
      isTrue,
    );
    await flushSnackBars(tester);
    expect(find.text('Pending KYC (0)'), findsOneWidget);

    // --- Destructive Suspend asks for confirmation first ---
    final pendingCard = find.ancestor(
      of: find.textContaining('Pending Pro'),
      matching: find.byType(SoftCard),
    );
    final suspendButton = find.descendant(
      of: pendingCard,
      matching: find.widgetWithText(OutlinedButton, 'Suspend'),
    );
    await _tapVisible(tester, suspendButton);
    expect(find.text('Suspend provider?'), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(
      (await db.getProviderProfile(pendingProId))!['verification_status'],
      'APPROVED',
    );
    await _tapVisible(tester, suspendButton);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Suspend'));
    expect(find.text('Pending Pro verification set to SUSPENDED.'),
        findsOneWidget);
    expect(
      (await db.getProviderProfile(pendingProId))!['verification_status'],
      'SUSPENDED',
    );
    await flushSnackBars(tester);
    // Re-approve so the provider is in a clean state.
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Approve'));
    await flushSnackBars(tester);

    // --- Create a user from the admin Users page ---
    await _tapSidebar(tester, 'Users');
    expect(find.text('Users'), findsWidgets);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Add user'));
    expect(find.text('Add user'), findsWidgets);
    final dialog = find.byType(AlertDialog);
    Future<void> fill(String label, String value) async {
      await tester.enterText(
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(TextField, label),
        ),
        value,
      );
      await tester.pump();
    }

    await fill('Full name', 'Nina New');
    await fill('Username', 'ninanew');
    await fill('Phone', '9000000005');
    await fill('Email (optional)', 'nina@servia.test');
    await fill('Temporary password (min 6 chars)', 'nina123');
    await _tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Create user'));
    expect(
      find.text(
          'User created. They can now log in from the customer login tab.'),
      findsOneWidget,
    );
    final nina =
        (await db.listUsers()).firstWhere((u) => u['username'] == 'ninanew');
    expect(nina['role'], 'customer');
    expect(nina['password_hash'], isNot('nina123'));
    expect(nina['is_blocked'], 0);
    expect(
      await db.login(
          phone: 'ninanew', password: 'nina123', expectedRole: 'customer'),
      isNotNull,
    );
    await flushSnackBars(tester);

    // --- Blocking a user is confirmation-gated ---
    await scrollBodyTo(tester, find.text('Nina New'),
        anchor: find.text('Users'));
    final ninaCard = find.ancestor(
        of: find.text('Nina New'), matching: find.byType(SoftCard));
    final blockButton = find.descendant(
      of: ninaCard,
      matching: find.widgetWithText(OutlinedButton, 'Block'),
    );
    await _tapVisible(tester, blockButton);
    expect(find.text('Block user?'), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(
      (await db.listUsers())
          .firstWhere((u) => u['id'] == nina['id'])['is_blocked'],
      0,
    );
    await _tapVisible(tester, blockButton);
    await _tapVisible(tester, find.widgetWithText(ElevatedButton, 'Block'));
    expect(find.text('Nina New blocked and signed out.'), findsOneWidget);
    expect(
      (await db.listUsers())
          .firstWhere((u) => u['id'] == nina['id'])['is_blocked'],
      1,
    );
    await expectLater(
      db.login(phone: 'ninanew', password: 'nina123', expectedRole: 'customer'),
      throwsA(isA<Exception>()),
    );
    await flushSnackBars(tester);
  });

  testWidgets(
      'admin mobile layout uses bottom nav + More sheet, every section opens '
      'and no frame overflows', (tester) async {
    await loginAndPump(
      tester,
      db,
      login: 'root',
      password: 'secret123',
      role: 'admin',
      home: const AdminPortal(),
      size: const Size(390, 844),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Admin Portal'), findsOneWidget);
    expect(find.byTooltip('Dashboard'), findsOneWidget);
    expect(find.byTooltip('Bookings'), findsOneWidget);
    expect(find.byTooltip('Services'), findsOneWidget);
    expect(find.byTooltip('Providers'), findsOneWidget);
    expect(find.byTooltip('All sections'), findsOneWidget);
    expect(find.text('Admin dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Open the overflow sheet and navigate to a secondary destination.
    await tester.tap(find.byTooltip('All sections'));
    await tester.pumpAndSettle();
    expect(find.text('All sections'), findsWidgets);
    for (final label in const [
      'Users',
      'Coupons',
      'Refunds',
      'Support',
      'Safety & logs',
      'Settings',
    ]) {
      expect(find.text(label), findsWidgets, reason: '$label in More sheet');
    }
    await _tapVisible(tester, find.text('Users').last);
    expect(find.text('Users'), findsWidgets);
    expect(find.widgetWithText(ElevatedButton, 'Add user'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Every bottom-nav section builds without layout exceptions.
    await _tapVisible(tester, find.byTooltip('Bookings'));
    expect(find.text('Bookings'), findsWidgets);
    await _tapVisible(tester, find.byTooltip('Services'));
    expect(find.text('Services & categories'), findsOneWidget);
    await _tapVisible(tester, find.byTooltip('Providers'));
    expect(find.text('Providers & KYC'), findsOneWidget);
    await _tapVisible(tester, find.byTooltip('All sections'));
    await _tapVisible(tester, find.text('Settings').last);
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Save announcement'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
