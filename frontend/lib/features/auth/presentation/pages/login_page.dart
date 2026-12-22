import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/providers/session_provider.dart';
import '../../../../core/theme/servia_theme.dart';
import '../../../../core/validation/validators.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAdmin = _role == 'admin';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [Color(0xFFFF9A62), ServiaTheme.orange]),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(Icons.home_repair_service_rounded,
                            color: Colors.white, size: 34),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Welcome to Servia',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900, color: ServiaTheme.deep),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Choose your portal and log in. New here? Create your account first.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ServiaTheme.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: _roles
                          .map(
                            (r) => ChoiceChip(
                              avatar: Icon(r.icon, size: 18),
                              label: Text(r.label),
                              selected: _role == r.value,
                              onSelected:
                                  _busy ? null : (_) => _selectRole(r.value),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _roles
                                      .firstWhere((r) => r.value == _role)
                                      .icon,
                                  color: ServiaTheme.orange,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _createMode
                                        ? (isAdmin
                                            ? 'Create first administrator'
                                            : 'Create $_roleLabel account')
                                        : '$_roleLabel login',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                            color: ServiaTheme.deep),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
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
                              style: const TextStyle(
                                  color: ServiaTheme.muted, fontSize: 12),
                            ),
                            const SizedBox(height: 14),
                            if (_createMode) ...[
                              TextFormField(
                                controller: _name,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                    labelText: 'Full name',
                                    prefixIcon: Icon(Icons.person_outline)),
                                validator: Validators.fullName,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _username,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                    labelText: 'Username',
                                    prefixIcon: Icon(Icons.alternate_email)),
                                validator: _validateUsername,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _phone,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                    labelText: 'Phone number',
                                    prefixIcon: Icon(Icons.phone_outlined)),
                                validator: _validatePhone,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                    labelText: 'Email (optional)',
                                    prefixIcon: Icon(Icons.email_outlined)),
                                validator: _validateEmail,
                              ),
                            ] else
                              TextFormField(
                                controller: _username,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: isAdmin
                                      ? 'Admin username or phone'
                                      : 'Username or phone',
                                  prefixIcon: const Icon(Icons.person_outline),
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
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _hidePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () => setState(
                                      () => _hidePassword = !_hidePassword),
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
                                decoration: const InputDecoration(
                                    labelText: 'Confirm password',
                                    prefixIcon:
                                        Icon(Icons.lock_reset_outlined)),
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
                                    : Text(
                                        _createMode
                                            ? (isAdmin
                                                ? 'Create administrator account'
                                                : 'Create $_roleLabel account')
                                            : 'Log in as $_roleLabel',
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_canCreate)
                              TextButton(
                                onPressed: _busy ? null : _toggleCreateMode,
                                child: Text(
                                  _createMode
                                      ? 'Already have an account? Log in'
                                      : (isAdmin
                                          ? 'No administrator yet? Create the first admin account'
                                          : 'New to Servia? Create $_roleLabel account'),
                                ),
                              )
                            else if (isAdmin)
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFFF6EE),
                                    borderRadius: BorderRadius.circular(10)),
                                child: const Text(
                                  'An administrator account already exists. Admin accounts cannot be self-registered. Ask an existing administrator to create your account from the Admin portal.',
                                  style: TextStyle(
                                      fontSize: 12, color: ServiaTheme.muted),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Local-only app: data is stored in SQLite on this device. No real payments or external backend are used.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: ServiaTheme.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
