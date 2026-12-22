import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servia/app/servia_app.dart';

void main() {
  testWidgets('ServiaApp renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: ServiaApp()));
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
