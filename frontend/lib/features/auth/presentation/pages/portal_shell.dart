import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../app/servia_app.dart';
import '../../../../core/providers/session_provider.dart';
import '../../../../core/theme/servia_theme.dart';
import '../../../customer/presentation/pages/customer_portal.dart';
import '../../../provider/presentation/pages/provider_portal.dart';
import '../../../admin/presentation/pages/admin_portal.dart';

class PortalShell extends ConsumerWidget {
  const PortalShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final role = session.role;
    final Widget body;
    if (role == 'admin') {
      body = const AdminPortal();
    } else if (role == 'provider') {
      body = const ProviderPortal();
    } else if (role == 'customer') {
      body = const CustomerPortal();
    } else {
      body = const _UnknownRole();
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFFF9A62), ServiaTheme.orange]),
                  borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.home_repair_service_rounded,
                  color: Colors.white, size: 20)),
          const SizedBox(width: 10),
          Text('Servia',
              style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w900, color: ServiaTheme.deep)),
          const SizedBox(width: 10),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFEFE6),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(role.toUpperCase(),
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: ServiaTheme.deep))),
        ]),
        actions: [
          IconButton(
              tooltip: 'Toggle theme',
              onPressed: () async {
                final m = ref.read(themeModeProvider);
                final next =
                    m == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
                ref.read(themeModeProvider.notifier).state = next;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(
                    'servia_theme', next == ThemeMode.dark ? 'dark' : 'light');
              },
              icon: const Icon(Icons.brightness_6_outlined)),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                  child: Text(session.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)))),
          IconButton(
              tooltip: 'Logout',
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('servia_session_token');
                await ref.read(sessionProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout)),
          const SizedBox(width: 8),
        ],
      ),
      body: body,
    );
  }
}

class _UnknownRole extends ConsumerWidget {
  const _UnknownRole();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.error_outline, size: 48, color: Colors.red),
      const SizedBox(height: 12),
      const Text('Unknown or unauthorized role.'),
      const SizedBox(height: 12),
      ElevatedButton(
          onPressed: () async {
            await ref.read(sessionProvider.notifier).logout();
          },
          child: const Text('Logout')),
    ]));
  }
}
