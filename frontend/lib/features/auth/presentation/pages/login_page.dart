import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../app/servia_app.dart';
import '../../../../core/l10n/servia_localizations.dart';
import '../../../../core/providers/session_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/servia_theme.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/servia_ui.dart';

/// Login / registration screen with three separate role-based login tabs:
/// Customer, Provider and Admin. Accounts are never pre-seeded; every user
/// creates an account first (the first administrator can only be created
/// while no administrator exists) and then logs in through the matching tab.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _createMode = false;
  bool _hidePassword = true;
  bool _busy = false;
  bool? _adminExists;
  String _role = 'customer';

  static const _roles = <({String value, String label, IconData icon})>[
    (value: 'customer', label: 'Customer', icon: Icons.person_outline),
    (value: 'provider', label: 'Provider', icon: Icons.engineering_outlined),
    (value: 'admin', label: 'Admin', icon: Icons.admin_panel_settings_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _loadAdminState();
  }

  Future<void> _loadAdminState() async {
    try {
      final exists = await ref.read(dbProvider).hasAdmin();
      if (mounted) setState(() => _adminExists = exists);
    } catch (_) {
      if (mounted) setState(() => _adminExists = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String get _roleLabel => switch (_role) {
        'admin' => 'Admin',
        'provider' => 'Provider',
        _ => 'Customer',
      };

  /// Admin self-registration is only allowed for the very first administrator.
  /// Customer and provider accounts can always be created from their tab.
  bool get _canCreate => _role != 'admin' || _adminExists == false;

  void _message(String v) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(v)));
  }

  void _selectRole(String role) {
    if (role == _role) return;
    setState(() {
      _role = role;
      _createMode = false;
      _hidePassword = true;
      _formKey = GlobalKey<FormState>();
      _name.clear();
      _username.clear();
      _phone.clear();
      _email.clear();
      _password.clear();
      _confirm.clear();
    });
  }

  void _toggleCreateMode() {
    if (!_canCreate) return;
    setState(() {
      _createMode = !_createMode;
      _hidePassword = true;
      _formKey = GlobalKey<FormState>();
      _password.clear();
      _confirm.clear();
    });
  }

  String? _validateUsername(String? v) => Validators.username(v);

  String? _validatePhone(String? v) => Validators.phone(v);

  String? _validateEmail(String? v) => Validators.email(v);

  String? _validatePassword(String? v) => Validators.password(v);

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_createMode && !_canCreate) {
      _message(
          'An administrator already exists. Ask that administrator to create your account.');
      return;
    }
    setState(() => _busy = true);
    try {
      final ctrl = ref.read(sessionProvider.notifier);
      if (_createMode) {
        final err = await ctrl.register(
          fullName: _name.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          role: _role,
          username: _username.text.trim(),
        );
        if (!mounted) return;
        if (err != null) {
          _message(err);
          return;
        }
        _message('Account created. Please log in with your new credentials.');
        setState(() {
          _createMode = false;
          _hidePassword = true;
          _formKey = GlobalKey<FormState>();
          _password.clear();
          _confirm.clear();
        });
        await _loadAdminState();
      } else {
        final err = await ctrl.login(
          _username.text.trim(),
          _password.text,
          expectedRole: _role,
        );
        if (!mounted) return;
        if (err != null) {
          _message(err);
          return;
        }
        final session = ref.read(sessionProvider);
        if (session.role != _role) {
          await ctrl.logout();
          _message('This account is not registered as a $_roleLabel.');
          return;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('servia_session_token', session.token ?? '');
      }
    } catch (e) {
      if (mounted) _message('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleTheme() async {
    final m = ref.read(themeModeProvider);
    final next = m == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    ref.read(themeModeProvider.notifier).state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'servia_theme', next == ThemeMode.dark ? 'dark' : 'light');
  }

  Future<void> _openPreferences() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _LoginPreferencesSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);
    final mode = ref.watch(themeModeProvider);
    final isAdmin = _role == 'admin';
    final roleLabel = tr(context, _roleLabel);
    final formTitle = _createMode
        ? (isAdmin
            ? tr(context, 'Create first administrator')
            : tr(context, 'Create $_roleLabel account'))
        : tr(context, '$_roleLabel login');
    final submitLabel = _createMode
        ? (isAdmin
            ? tr(context, 'Create administrator account')
            : trArgs(context, 'Create {role} account', {'role': roleLabel}))
        : trArgs(context, 'Log in as {role}', {'role': roleLabel});
    final toggleLabel = _createMode
        ? tr(context, 'Already have an account? Log in')
        : (isAdmin
            ? tr(
                context, 'No administrator yet? Create the first admin account')
            : trArgs(context, 'New to Servia? Create {role} account',
                {'role': roleLabel}));
    final compact = MediaQuery.sizeOf(context).width < 380;

    return Scaffold(
      body: Stack(
        children: [
          // Soft brand backdrop blobs (decorative, non-interactive).
          Positioned(
            top: -110,
            right: -90,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      ServiaTheme.tealSoft.withValues(alpha: 0.22),
                      ServiaTheme.tealSoft.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      ServiaTheme.coral.withValues(alpha: 0.14),
                      ServiaTheme.coral.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  compact ? 16 : 24, 56, compact ? 16 : 24, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ServiaLogo(
                            size: compact ? 64 : 76,
                            animate: true,
                            showPlate: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Reveal(
                          index: 1,
                          child: Text(
                            tr(context, 'Welcome to Servia'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: scheme.onSurface,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Reveal(
                          index: 2,
                          child: Text(
                            tr(
                              context,
                              'Choose your portal and log in. New here? Create your account first.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Reveal(
                          index: 3,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: _roles
                                .map(
                                  (r) => ChoiceChip(
                                    avatar: Icon(r.icon, size: 18),
                                    label: Text(tr(context, r.label)),
                                    selected: _role == r.value,
                                    onSelected: _busy
                                        ? null
                                        : (_) => _selectRole(r.value),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Reveal(
                          index: 4,
                          offsetY: 20,
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: scheme.primary
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          _roles
                                              .firstWhere(
                                                  (r) => r.value == _role)
                                              .icon,
                                          color: scheme.primary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          formTitle,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                            color: scheme.onSurface,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _createMode
                                        ? 'Fill in your details. After creating the account you can log in right away.'
                                        : switch (_role) {
                                            'admin' =>
                                              'Sign in to the Admin portal with your administrator credentials.',
                                            'provider' =>
                                              'Sign in to manage your jobs, schedule and payouts.',
                                            _ =>
                                              'Sign in to book and manage home services.',
                                          },
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12.5,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  if (_createMode) ...[
                                    TextFormField(
                                      controller: _name,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                          labelText: tr(context, 'Full name'),
                                          prefixIcon:
                                              const Icon(Icons.person_outline)),
                                      validator: Validators.fullName,
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _username,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                          labelText: tr(context, 'Username'),
                                          prefixIcon: const Icon(
                                              Icons.alternate_email)),
                                      validator: _validateUsername,
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _phone,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                          labelText:
                                              tr(context, 'Phone number'),
                                          prefixIcon:
                                              const Icon(Icons.phone_outlined)),
                                      validator: _validatePhone,
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _email,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                          labelText:
                                              tr(context, 'Email (optional)'),
                                          prefixIcon:
                                              const Icon(Icons.email_outlined)),
                                      validator: _validateEmail,
                                    ),
                                  ] else
                                    TextFormField(
                                      controller: _username,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                        labelText: tr(
                                          context,
                                          isAdmin
                                              ? 'Admin username or phone'
                                              : 'Username or phone',
                                        ),
                                        prefixIcon:
                                            const Icon(Icons.person_outline),
                                      ),
                                      validator: Validators.loginIdentifier,
                                    ),
                                  const SizedBox(height: 10),
                                  TextFormField(
                                    controller: _password,
                                    obscureText: _hidePassword,
                                    textInputAction: _createMode
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    onFieldSubmitted: (_) {
                                      if (!_busy) _submit();
                                    },
                                    decoration: InputDecoration(
                                      labelText: tr(context, 'Password'),
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: tr(
                                          context,
                                          _hidePassword
                                              ? 'Show password'
                                              : 'Hide password',
                                        ),
                                        onPressed: () => setState(() =>
                                            _hidePassword = !_hidePassword),
                                        icon: Icon(_hidePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined),
                                      ),
                                    ),
                                    validator: _validatePassword,
                                  ),
                                  if (_createMode) ...[
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _confirm,
                                      obscureText: true,
                                      decoration: InputDecoration(
                                          labelText:
                                              tr(context, 'Confirm password'),
                                          prefixIcon: const Icon(
                                              Icons.lock_reset_outlined)),
                                      validator: (v) => v != _password.text
                                          ? 'Passwords do not match'
                                          : null,
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    height: 50,
                                    child: ElevatedButton(
                                      onPressed: _busy ? null : _submit,
                                      child: _busy
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white))
                                          : Text(submitLabel),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (_canCreate)
                                    TextButton(
                                      onPressed:
                                          _busy ? null : _toggleCreateMode,
                                      child: Text(
                                        toggleLabel,
                                      ),
                                    )
                                  else if (isAdmin)
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                          color: scheme.surfaceContainerHigh,
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      child: Text(
                                        'An administrator account already exists. Admin accounts cannot be self-registered. Ask an existing administrator to create your account from the Admin portal.',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: scheme.onSurfaceVariant),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Local-only app: data is stored in SQLite on this device. No real payments or external backend are used.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Top-right utility controls (language, appearance).
          Positioned(
            top: 6,
            right: 8,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    button: true,
                    label: tr(context, 'Language'),
                    child: Tooltip(
                      message: tr(context, 'Language'),
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () async {
                          await ref.read(settingsProvider.notifier).setLocale(
                              settings.isHindi
                                  ? const Locale('en')
                                  : const Locale('hi'));
                        },
                        icon: const Icon(Icons.translate_rounded, size: 18),
                        label: Text(
                          settings.isHindi ? 'EN' : 'हिंदी',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: tr(context, 'Language & accessibility'),
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _openPreferences,
                      icon: const Icon(Icons.tune_rounded, size: 20),
                    ),
                  ),
                  Tooltip(
                    message: tr(context, 'Toggle theme'),
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _toggleTheme,
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          mode == ThemeMode.dark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_outlined,
                          key: ValueKey<bool>(mode == ThemeMode.dark),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginPreferencesSheet extends ConsumerWidget {
  const _LoginPreferencesSheet();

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
            Text(
              tr(context, 'Language & accessibility'),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 17,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr(context, 'Choose your language'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tr(context, 'English')),
                  selected: !settings.isHindi,
                  onSelected: (_) => ctrl.setLocale(const Locale('en')),
                ),
                ChoiceChip(
                  label: Text(tr(context, 'Hindi')),
                  selected: settings.isHindi,
                  onSelected: (_) => ctrl.setLocale(const Locale('hi')),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tr(context, 'Text size'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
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
