import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../app/servia_app.dart';
import '../../../../core/l10n/servia_localizations.dart';
import '../../../../core/providers/session_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/servia_theme.dart';
import '../../../../core/widgets/servia_ui.dart';
import '../../../customer/presentation/pages/customer_portal.dart';
import '../../../provider/presentation/pages/provider_portal.dart';
import '../../../admin/presentation/pages/admin_portal.dart';

class PortalShell extends ConsumerWidget {
  const PortalShell({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('servia_session_token');
    await ref.read(sessionProvider.notifier).logout();
    if (context.mounted) context.go('/login');
  }

  Future<void> _toggleTheme(WidgetRef ref) async {
    final m = ref.read(themeModeProvider);
    final next = m == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    ref.read(themeModeProvider.notifier).state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'servia_theme', next == ThemeMode.dark ? 'dark' : 'light');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final settings = ref.watch(settingsProvider);
    final mode = ref.watch(themeModeProvider);
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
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

    final showRolePill = width >= 520;
    final showLogout = width >= 560;
    final roleLabel = switch (role) {
      'admin' => tr(context, 'Admin'),
      'provider' => tr(context, 'Provider'),
      'customer' => tr(context, 'Customer'),
      _ => role,
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleSpacing: 14,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ServiaLogo(size: 34),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                tr(context, 'Servia'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                  color: scheme.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            if (showRolePill) ...[
              const SizedBox(width: 10),
              Container(
                constraints: const BoxConstraints(maxWidth: 130),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  role.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (width >= 900)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: Text(
                  session.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: tr(context, 'Toggle theme'),
            child: Tooltip(
              message: tr(context, 'Toggle theme'),
              child: IconButton(
                onPressed: () => _toggleTheme(ref),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, anim) => RotationTransition(
                    turns: Tween(begin: 0.75, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: Icon(
                    mode == ThemeMode.dark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_outlined,
                    key: ValueKey<bool>(mode == ThemeMode.dark),
                    color: mode == ThemeMode.dark
                        ? const Color(0xFFFFC46B)
                        : scheme.primary,
                  ),
                ),
              ),
            ),
          ),
          if (showLogout)
            IconButton(
              tooltip: tr(context, 'Logout'),
              onPressed: () => _logout(context, ref),
              icon: const Icon(Icons.logout_rounded),
            ),
          PopupMenuButton<String>(
            tooltip: tr(context, 'Account'),
            position: PopupMenuPosition.under,
            offset: const Offset(0, 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) async {
              if (value == 'settings') {
                await showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  isScrollControlled: true,
                  builder: (_) => const _PreferencesSheet(),
                );
              } else if (value == 'language') {
                final ctrl = ref.read(settingsProvider.notifier);
                await ctrl.setLocale(
                  settings.isHindi ? const Locale('en') : const Locale('hi'),
                );
              } else if (value == 'theme') {
                await _toggleTheme(ref);
              } else if (value == 'logout') {
                await _logout(context, ref);
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      '$roleLabel • ${session.username.isNotEmpty ? session.username : session.phone}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'settings',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.tune_rounded, size: 20),
                  title: Text(tr(context, 'Language & accessibility')),
                ),
              ),
              PopupMenuItem<String>(
                value: 'language',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.translate_rounded, size: 20),
                  title: Text(
                    settings.isHindi
                        ? 'View in English'
                        : 'भाषा: हिंदी में देखें',
                  ),
                ),
              ),
              if (!showLogout)
                PopupMenuItem<String>(
                  value: 'logout',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(Icons.logout_rounded, size: 20),
                    title: Text(tr(context, 'Logout')),
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [scheme.primary, ServiaTheme.tealSoft],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    _initials(session.name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: body,
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return 'S';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.elementAt(1)[0]).toUpperCase();
  }
}

/// Bottom sheet with language, text size and reduced-motion controls.
class _PreferencesSheet extends ConsumerWidget {
  const _PreferencesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(context, 'Language & accessibility'),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              tr(context, 'Choose your language'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.language_rounded, size: 17),
                  label: Text(tr(context, 'English')),
                  selected: !settings.isHindi,
                  onSelected: (_) => ctrl.setLocale(const Locale('en')),
                ),
                ChoiceChip(
                  avatar: const Icon(Icons.translate_rounded, size: 17),
                  label: Text(tr(context, 'Hindi')),
                  selected: settings.isHindi,
                  onSelected: (_) => ctrl.setLocale(const Locale('hi')),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              tr(context, 'Text size'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: settings.textScale,
                    min: 0.9,
                    max: 1.35,
                    divisions: 9,
                    label: '${(settings.textScale * 100).round()}%',
                    onChanged: (v) => ctrl.setTextScale(v),
                  ),
                ),
                SizedBox(
                  width: 46,
                  child: Text(
                    '${(settings.textScale * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.motion_photos_off_rounded),
              title: Text(tr(context, 'Reduce motion')),
              subtitle: Text(
                tr(context, 'Minimise animations across the app'),
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              value: settings.reduceMotion,
              onChanged: (v) => ctrl.setReduceMotion(v),
            ),
          ],
        ),
      ),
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
