import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servia/features/auth/presentation/pages/login_page.dart';

void main() {
  testWidgets('login page has separate Customer, Provider and Admin logins',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginPage()),
      ),
    );
    await tester.pumpAndSettle();

    // Three role choices are visible on the login page.
    expect(find.widgetWithText(ChoiceChip, 'Customer'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Provider'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Admin'), findsOneWidget);

    // Customer is the default login form.
    expect(find.text('Customer login'), findsOneWidget);
    expect(find.text('Log in as Customer'), findsOneWidget);

    // Switching to Provider shows the provider login form and its registration.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Provider'));
    await tester.pumpAndSettle();
    expect(find.text('Provider login'), findsOneWidget);
    expect(find.text('Log in as Provider'), findsOneWidget);
    await tester
        .ensureVisible(find.text('New to Servia? Create Provider account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New to Servia? Create Provider account'));
    await tester.pumpAndSettle();
    expect(find.text('Create Provider account'), findsWidgets);
    await tester.ensureVisible(find.text('Create Provider account').first);
    await tester.pumpAndSettle();

    // Switching to Admin shows the admin login form.
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Admin login'), findsOneWidget);
    expect(find.text('Log in as Admin'), findsOneWidget);
  });
}
