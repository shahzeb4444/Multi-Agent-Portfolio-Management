import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Who is signed in. Only what the app needs, so nothing outside this file
/// depends on supabase_flutter's own types.
class AuthSession {
  const AuthSession({required this.userId, this.email});

  final String userId;
  final String? email;
}

enum AuthOutcome {
  /// Done. For sign-in and sign-up there is now a session.
  success,

  /// Sign-up worked but the project wants the email confirmed before the
  /// first sign-in, so there is no session yet.
  needsConfirmation,

  failure,
}

/// The result of an auth call. Auth calls never throw: a failure comes back
/// here with a message that can be shown to the user as it is.
class AuthResult {
  const AuthResult._(this.outcome, this.message);

  const AuthResult.success() : this._(AuthOutcome.success, null);
  const AuthResult.needsConfirmation(String email)
      : this._(
          AuthOutcome.needsConfirmation,
          'Check your email to confirm your account. We sent a link to $email; '
          'open it, then sign in here.',
        );
  const AuthResult.failure(String message) : this._(AuthOutcome.failure, message);

  final AuthOutcome outcome;

  /// Null on success.
  final String? message;

  bool get isSuccess => outcome == AuthOutcome.success;
}

/// Email and password sign-in. Pages and the gate in main.dart use this, never
/// Supabase directly, so tests can swap in a fake (test/support/fake_auth_service.dart).
abstract class AuthService {
  /// The current session, or null when signed out. Restored from storage at
  /// start-up, so it survives a browser refresh.
  AuthSession? get currentSession;

  /// Emits the new session (or null) whenever it changes: sign-in, sign-out,
  /// or a session that expired and could not be refreshed.
  Stream<AuthSession?> get sessionChanges;

  Future<AuthResult> signUp({required String email, required String password});
  Future<AuthResult> signIn({required String email, required String password});
  Future<AuthResult> signOut();
}

/// Supabase Auth. Needs `Supabase.initialize` to have run (main.dart does it
/// only when both dart-define keys are set). supabase_flutter keeps the
/// session in the browser's local storage and restores it in `initialize`.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService([sb.GoTrueClient? client, this.timeout = authTimeout])
      : _auth = client ?? sb.Supabase.instance.client.auth;

  final sb.GoTrueClient _auth;

  /// How long a sign-in, sign-up or sign-out may take before it fails with a
  /// timeout message, so the busy button never spins forever.
  final Duration timeout;

  static AuthSession? _map(sb.Session? s) =>
      s == null ? null : AuthSession(userId: s.user.id, email: s.user.email);

  @override
  AuthSession? get currentSession => _map(_auth.currentSession);

  @override
  Stream<AuthSession?> get sessionChanges => _auth.onAuthStateChange.map((e) => _map(e.session));

  @override
  Future<AuthResult> signUp({required String email, required String password}) async {
    try {
      final res = await _auth.signUp(email: email, password: password).timeout(timeout);
      if (res.session == null) return AuthResult.needsConfirmation(email);
      return const AuthResult.success();
    } catch (e) {
      return AuthResult.failure(describeAuthError(e));
    }
  }

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithPassword(email: email, password: password).timeout(timeout);
      return const AuthResult.success();
    } catch (e) {
      return AuthResult.failure(describeAuthError(e));
    }
  }

  @override
  Future<AuthResult> signOut() async {
    try {
      await _auth.signOut().timeout(timeout);
      return const AuthResult.success();
    } catch (e) {
      return AuthResult.failure(describeAuthError(e));
    }
  }
}

/// Turns an auth error into a sentence a user can act on. Codes are from
/// https://supabase.com/docs/guides/auth/debugging/error-codes; anything not
/// listed falls back to the server's own message.
String describeAuthError(Object error) {
  if (error is TimeoutException) return authTimeoutMessage;
  if (error is sb.AuthRetryableFetchException) return _network;
  if (error is sb.AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return 'Wrong email or password.';
      case 'email_not_confirmed':
        return 'Your email is not confirmed yet. Open the link we sent you, then sign in.';
      case 'user_already_exists':
      case 'email_exists':
        return 'An account with this email already exists. Sign in instead.';
      case 'weak_password':
        return 'That password is too weak. ${error.message}';
      case 'email_address_invalid':
        return 'That email address is not valid.';
      case 'signup_disabled':
      case 'email_provider_disabled':
        return 'New accounts cannot be created right now.';
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return 'Too many attempts. Wait a minute and try again.';
    }
    // Older servers send no code for a wrong password.
    if (error.message.toLowerCase().contains('invalid login credentials')) {
      return 'Wrong email or password.';
    }
    return error.message;
  }
  // The http client fails before Supabase answers: no network, DNS, CORS.
  return _network;
}

const Duration authTimeout = Duration(seconds: 20);

const String authTimeoutMessage = 'The sign-in server did not answer in time. '
    'Check your internet connection and try again.';

const String _network =
    'Could not reach the sign-in server. Check your internet connection and try again.';
