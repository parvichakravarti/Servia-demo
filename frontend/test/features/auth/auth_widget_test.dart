import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servia/app/servia_app.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/core/providers/database_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_db.dart';

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
  await tester.pump();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapButton(WidgetTester tester, String text) async {
  final finder = find.widgetWithText(ElevatedButton, text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _flushSnackBars(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  late ServiaDatabase db;

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    db = await openTestDatabase(forWidgets: true);
  });

  tearDown(() async {
    await db.closeForTests();
  });

  testWidgets(
      'registration validates input, creates a customer, then login opens the '
      'customer portal with a persisted session', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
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
    expect(find.widgetWithText(ChoiceChip, 'Customer'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Provider'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Admin'), findsOneWidget);
    expect(find.text('Customer login'), findsOneWidget);

    // Switch to registration mode.
    await _tapText(tester, 'New to Servia? Create Customer account');
    expect(find.text('Customer login'), findsNothing);

    // Submitting an empty form shows field-level validation errors and
    // creates nothing.
    await _tapButton(tester, 'Create Customer account');
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Enter a username'), findsOneWidget);
    expect(
        find.text('Enter a valid phone number (10+ digits)'), findsOneWidget);
    expect(find.text('Enter a password'), findsOneWidget);
    expect(await db.listUsers(), isEmpty);

    // A weak password is rejected by the shared validator.
    await _enter(tester, 'Full name', 'Cara Customer');
    await _enter(tester, 'Username', 'cara');
    await _enter(tester, 'Phone number', '9000000003');
    await _enter(tester, 'Password', '123');
    await _enter(tester, 'Confirm password', '123');
    await _tapButton(tester, 'Create Customer account');
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    expect(await db.listUsers(), isEmpty);

    // Fix the password and create the account.
    await _enter(tester, 'Password', 'secret123');
    await _enter(tester, 'Confirm password', 'secret123');
    await _tapButton(tester, 'Create Customer account');
    expect(
      find.text('Account created. Please log in with your new credentials.'),
      findsOneWidget,
    );
    await _flushSnackBars(tester);
    // Back on the login form, with no demo account pre-filled.
    expect(find.text('Customer login'), findsOneWidget);
    var users = await db.listUsers();
    expect(users.length, 1);
    expect(users.first['role'], 'customer');
    expect(users.first['password_hash'], isNot('secret123'));

    // Wrong password is rejected and stays on the login page.
    await _enter(tester, 'Username or phone', 'cara');
    await _enter(tester, 'Password', 'wrong-password');
    await _tapButton(tester, 'Log in as Customer');
    expect(find.text('Invalid username/phone or password.'), findsOneWidget);
    expect(find.text('Welcome to Servia'), findsOneWidget);
    await _flushSnackBars(tester);

    // Correct credentials log in and navigate to the Customer portal.
    await _enter(tester, 'Password', 'secret123');
    await _tapButton(tester, 'Log in as Customer');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Customer Portal'), findsOneWidget);
    expect(find.textContaining('Hello, Cara'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.text('CUSTOMER'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('servia_session_token');
    expect(token, isNotNull);
    expect(token, isNotEmpty);
    final session = await db.getSession(token!);
    expect(session, isNotNull);
    expect(session!['user_role'], 'customer');

    await _flushSnackBars(tester);
  });

  testWidgets(
      'role tabs reject other roles, first admin self-registers and can log '
      'in to the admin dashboard; a second admin cannot self-register',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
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

    await tester.tap(find.widgetWithText(ChoiceChip, 'Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Admin login'), findsOneWidget);
    expect(find.text('No administrator yet? Create the first admin account'),
        findsOneWidget);

    // Create the first administrator.
    await _tapText(
        tester, 'No administrator yet? Create the first admin account');
    await _enter(tester, 'Full name', 'Root Admin');
    await _enter(tester, 'Username', 'root');
    await _enter(tester, 'Phone number', '9000000001');
    await _enter(tester, 'Email (optional)', 'root@servia.local');
    await _enter(tester, 'Password', 'secret123');
    await _enter(tester, 'Confirm password', 'secret123');
    await _tapButton(tester, 'Create administrator account');
    expect(
      find.text('Account created. Please log in with your new credentials.'),
      findsOneWidget,
    );
    await _flushSnackBars(tester);
    // Admin self-registration is now closed on this device.
    expect(find.text('Admin login'), findsOneWidget);
    expect(
      find.textContaining('An administrator account already exists.'),
      findsOneWidget,
    );
    expect(find.text('No administrator yet? Create the first admin account'),
        findsNothing);
    expect(await db.hasAdmin(), isTrue);

    // Trying to log in as Admin from the Customer tab is rejected.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Customer'));
    await tester.pumpAndSettle();
    expect(find.text('Customer login'), findsOneWidget);
    await _enter(tester, 'Username or phone', 'root');
    await _enter(tester, 'Password', 'secret123');
    await _tapButton(tester, 'Log in as Customer');
    expect(
      find.textContaining('registered as Admin. Please use the Admin login'),
      findsOneWidget,
    );
    expect(find.text('Welcome to Servia'), findsOneWidget);
    final sessionsRaw = await db.database;
    expect(await sessionsRaw.query('sessions'), isEmpty);
    await _flushSnackBars(tester);

    // The matching Admin tab logs in successfully.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Admin'));
    await tester.pumpAndSettle();
    await _enter(tester, 'Admin username or phone', 'root');
    await _enter(tester, 'Password', 'secret123');
    await _tapButton(tester, 'Log in as Admin');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Admin Portal'), findsOneWidget);
    expect(find.text('Admin dashboard'), findsOneWidget);

    await _flushSnackBars(tester);
  });
}
