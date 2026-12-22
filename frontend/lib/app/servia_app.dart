import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/providers/session_provider.dart';
import '../core/theme/servia_theme.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/pages/portal_shell.dart';

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

class ServiaApp extends ConsumerStatefulWidget {
  const ServiaApp({super.key});
  @override
  ConsumerState<ServiaApp> createState() => _ServiaAppState();
}

class _ServiaAppState extends ConsumerState<ServiaApp> {
  bool _booting = true;
  late final GoRouter _router;
  final _refresh = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _router = GoRouter(
      initialLocation: '/',
      refreshListenable: _refresh,
      redirect: (context, state) {
        final loggedIn = ref.read(sessionProvider).isLoggedIn;
        final loggingIn = state.matchedLocation == '/login';
        if (_booting) return null;
        if (!loggedIn) return '/login';
        if (loggingIn) return '/';
        return null;
      },
      routes: [
        GoRoute(path: '/login', builder: (c, s) => const LoginPage()),
        GoRoute(path: '/', builder: (c, s) => const PortalShell()),
      ],
    );
    ref.listenManual(sessionProvider, (_, __) => _refresh.value++);
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('servia_session_token');
    final theme = prefs.getString('servia_theme');
    if (theme == 'dark') {
      ref.read(themeModeProvider.notifier).state = ThemeMode.dark;
    }
    if (theme == 'light') {
      ref.read(themeModeProvider.notifier).state = ThemeMode.light;
    }
    if (token != null && token.isNotEmpty) {
      await ref.read(sessionProvider.notifier).restore(token);
    }
    if (mounted) {
      setState(() => _booting = false);
      _refresh.value++;
    }
  }

  @override
  void dispose() {
    _refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    if (_booting) {
      return MaterialApp(
          theme: ServiaTheme.light,
          darkTheme: ServiaTheme.dark,
          themeMode: mode,
          home:
              const Scaffold(body: Center(child: CircularProgressIndicator())));
    }
    return MaterialApp.router(
      title: 'Servia',
      debugShowCheckedModeBanner: false,
      theme: ServiaTheme.light,
      darkTheme: ServiaTheme.dark,
      themeMode: mode,
      routerConfig: _router,
    );
  }
}
