import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import 'repository_providers.dart';

export 'database_provider.dart' show dbProvider;

class SessionState {
  final Map<String, Object?>? user;
  final AppUser? account;
  final String? token;
  const SessionState({this.user, this.account, this.token});
  bool get isLoggedIn => user != null && token != null;
  int? get userId => account?.id ?? (user?['id'] as num?)?.toInt();
  String get role => account?.role ?? '${user?['role'] ?? ''}';
  String get name =>
      account?.fullName ?? '${user?['full_name'] ?? 'Servia User'}';
  String get phone => account?.phone ?? '${user?['phone'] ?? ''}';
  String get email => account?.email ?? '${user?['email'] ?? ''}';
  String get username => account?.username ?? '${user?['username'] ?? ''}';
}

class SessionController extends StateNotifier<SessionState> {
  SessionController(this.ref) : super(const SessionState());
  final Ref ref;

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  Future<String?> login(String usernameOrPhone, String password,
      {String? expectedRole}) async {
    try {
      final account = await _auth.login(
        usernameOrPhone: usernameOrPhone,
        password: password,
        expectedRole: expectedRole,
      );
      if (account == null) return 'Invalid username/phone or password.';
      state = SessionState(
        account: account,
        token: account.sessionToken,
        user: account.toMap(),
      );
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<String?> register(
      {required String fullName,
      required String phone,
      required String email,
      required String password,
      required String role,
      required String username}) async {
    return _auth.register(
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
      role: role,
      username: username,
    );
  }

  Future<void> restore(String token) async {
    final account = await _auth.restoreSession(token);
    if (account == null) return;
    state = SessionState(
      account: account,
      token: token,
      user: {...account.toMap(), 'session_token': token},
    );
  }

  Future<void> logout() async {
    final t = state.token;
    if (t != null) await _auth.logout(t);
    state = const SessionState();
  }

  Future<void> refresh() async {
    final t = state.token;
    if (t == null) return;
    await restore(t);
  }
}

final sessionProvider = StateNotifierProvider<SessionController, SessionState>(
    (ref) => SessionController(ref));
