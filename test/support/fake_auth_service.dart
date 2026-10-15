import 'dart:async';

import 'package:portfolio_app/core/auth_service.dart';

/// In-memory [AuthService] for tests. Accounts are email to password. Set
/// [nextError] to make the next call fail with that message,
/// [requireConfirmation] to make sign-up behave like a project that confirms
/// email first, or [latency] to keep calls pending long enough to see a
/// loading state.
class FakeAuthService implements AuthService {
  FakeAuthService({
    Map<String, String>? accounts,
    AuthSession? signedInAs,
    this.requireConfirmation = false,
    this.latency = Duration.zero,
  })  : accounts = accounts ?? {},
        _session = signedInAs;

  final Map<String, String> accounts;
  bool requireConfirmation;
  Duration latency;
  String? nextError;
  AuthSession? _session;
  final _changes = StreamController<AuthSession?>.broadcast();

  int signOutCalls = 0;

  @override
  AuthSession? get currentSession => _session;

  @override
  Stream<AuthSession?> get sessionChanges => _changes.stream;

  void _set(AuthSession? s) {
    _session = s;
    _changes.add(s);
  }

  /// Simulates a session that expired and could not be refreshed.
  void expireSession() => _set(null);

  Future<AuthResult?> _takeError() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final e = nextError;
    if (e == null) return null;
    nextError = null;
    return AuthResult.failure(e);
  }

  @override
  Future<AuthResult> signUp({required String email, required String password}) async {
    final error = await _takeError();
    if (error != null) return error;
    if (accounts.containsKey(email)) {
      return const AuthResult.failure('An account with this email already exists. Sign in instead.');
    }
    accounts[email] = password;
    if (requireConfirmation) return AuthResult.needsConfirmation(email);
    _set(AuthSession(userId: 'fake-${accounts.length}', email: email));
    return const AuthResult.success();
  }

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    final error = await _takeError();
    if (error != null) return error;
    if (accounts[email] != password) return const AuthResult.failure('Wrong email or password.');
    _set(AuthSession(userId: 'fake-$email', email: email));
    return const AuthResult.success();
  }

  @override
  Future<AuthResult> signOut() async {
    signOutCalls++;
    final error = await _takeError();
    if (error != null) return error;
    _set(null);
    return const AuthResult.success();
  }

  Future<void> dispose() => _changes.close();
}
