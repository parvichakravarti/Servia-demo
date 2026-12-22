import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/core/providers/session_provider.dart';
import 'package:servia/core/theme/servia_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Logs in through the real session controller (which uses the auth
/// repository + SQLite) and pumps [home] inside an [UncontrolledProviderScope]
/// so the test can inspect providers and trigger real actions.
Future<ProviderContainer> loginAndPump(
  WidgetTester tester,
  ServiaDatabase db, {
  required String login,
  required String password,
  required String role,
  required Widget home,
  Size size = const Size(1400, 900),
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [dbProvider.overrideWithValue(db)],
  );
  addTearDown(container.dispose);

  final err = await container
      .read(sessionProvider.notifier)
      .login(login, password, expectedRole: role);
  if (err != null) {
    throw StateError('Test login failed: $err');
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ServiaTheme.light,
        home: home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  return container;
}

/// Pumps a plain widget with a [ProviderScope] override (no login).
Future<void> pumpPlain(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1400, 900),
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ServiaTheme.light,
      home: child,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

/// Scrolls the vertical list that contains [anchor] until [target] is built
/// and visible on screen. Works with lazy `ListView(children: [...])` bodies.
Future<void> scrollBodyTo(
  WidgetTester tester,
  Finder target, {
  Finder? anchor,
  double step = 280,
}) async {
  if (target.evaluate().isEmpty) {
    final Finder scrollableFinder = anchor != null &&
            anchor.evaluate().isNotEmpty
        ? find.ancestor(of: anchor, matching: find.byType(Scrollable)).first
        : find
            .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .last;
    final state = tester.state<ScrollableState>(scrollableFinder);
    final pos = state.position;
    double offset = pos.pixels;
    var guard = 0;
    while (target.evaluate().isEmpty && guard < 80) {
      if (offset >= pos.maxScrollExtent) {
        await tester.pump(const Duration(milliseconds: 16));
        if (offset >= pos.maxScrollExtent) break;
      }
      offset = (offset + step).clamp(0.0, pos.maxScrollExtent);
      pos.jumpTo(offset);
      await tester.pump();
      guard++;
    }
    await tester.pumpAndSettle();
  }
  if (target.evaluate().isNotEmpty) {
    await tester.ensureVisible(target.first);
    await tester.pumpAndSettle();
  }
}

/// Lets any visible snack bar time out so its timer is not left pending
/// when the test ends or so queued snack bars can be shown.
Future<void> flushSnackBars(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}
