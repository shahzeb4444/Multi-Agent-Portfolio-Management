import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:portfolio_app/core/auth_service.dart';
import 'package:portfolio_app/main.dart';

import 'support/fake_auth_service.dart';

/// Sign-in and the auth gate (plan step 3). Everything runs on
/// [FakeAuthService]; nothing here touches the network or a Supabase project.

const _email = 'ayesha@example.com';
const _password = 'correct-horse';

Future<void> _start(WidgetTester tester, FakeAuthService auth) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(auth.dispose);

  await tester.pumpWidget(MizanApp(auth: auth));
  await tester.pump(const Duration(milliseconds: 600));
}

/// With sign-in the landing button says "Get started"; the demo keeps
/// "Open the demo".
Future<void> _enter(WidgetTester tester, {String label = 'Get started'}) async {
  await tester.tap(find.text(label).first);
  await tester.pump(const Duration(milliseconds: 600));
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextFormField));

Future<void> _fill(WidgetTester tester, String email, String password) async {
  await tester.enterText(_field('sign-in-email'), email);
  await tester.enterText(_field('sign-in-password'), password);
}

/// Fills the form and presses whichever submit button the current tab shows.
Future<void> _fillAndSubmit(WidgetTester tester, String email, String password) async {
  await _fill(tester, email, password);
  await tester.tap(find.textContaining(RegExp(r'^(Sign in to Mizan|Create my account)$')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

final _onLanding = find.textContaining('not just the part with an API');
final _onSignIn = find.text('Welcome back');
final _onQuiz = find.textContaining('drops 20%');

/// Skips the quiz and, unless [keepPrompts], answers "Not now" to the
/// first-run auto-log prompts the dashboard opens.
Future<void> _skipQuiz(WidgetTester tester, {bool keepPrompts = false}) async {
  await tester.tap(find.text('Skip for now').first);
  await tester.pumpAndSettle(const Duration(seconds: 1));
  if (keepPrompts) return;
  while (find.text('Not now').evaluate().isNotEmpty) {
    await tester.tap(find.text('Not now').first);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }
  // Let the feedback snack bars time out so no timer outlives the test.
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle();
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.text('Sources & settings').first);
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

void main() {
  group('describeAuthError', () {
    test('a wrong password reads as one', () {
      expect(
        describeAuthError(const sb.AuthApiException('Invalid login credentials',
            statusCode: '400', code: 'invalid_credentials')),
        'Wrong email or password.',
      );
      // Older servers send no code.
      expect(describeAuthError(const sb.AuthException('Invalid login credentials')),
          'Wrong email or password.');
    });

    test('network failures say so', () {
      expect(describeAuthError(sb.AuthRetryableFetchException()), contains('internet connection'));
      expect(describeAuthError(Exception('XMLHttpRequest error')), contains('internet connection'));
    });

    test('an unconfirmed email and an existing account are explained', () {
      expect(describeAuthError(const sb.AuthException('x', code: 'email_not_confirmed')),
          contains('not confirmed'));
      expect(describeAuthError(const sb.AuthException('x', code: 'user_already_exists')),
          contains('already exists'));
    });

    test('a timeout says so', () {
      expect(describeAuthError(TimeoutException('slow')), authTimeoutMessage);
    });

    test('SupabaseAuthService gives up on a server that never answers', () async {
      final auth = SupabaseAuthService(_HangingGoTrue(), const Duration(milliseconds: 40));
      final signIn = await auth.signIn(email: _email, password: _password);
      expect(signIn.outcome, AuthOutcome.failure);
      expect(signIn.message, authTimeoutMessage);
      expect((await auth.signUp(email: _email, password: _password)).message, authTimeoutMessage);
      expect((await auth.signOut()).message, authTimeoutMessage);
    });

    test('unknown codes fall back to the server message', () {
      expect(describeAuthError(const sb.AuthException('Something odd', code: 'new_code')),
          'Something odd');
    });
  });

  group('auth gate', () {
    testWidgets('no session: landing, then the sign-in page, not MFA', (tester) async {
      await _start(tester, FakeAuthService());
      expect(_onLanding, findsOneWidget);

      await _enter(tester);

      expect(_onSignIn, findsOneWidget);
      expect(find.text('Enter the code we sent'), findsNothing);
      expect(find.textContaining('Sending a verification code'), findsNothing);
    });

    testWidgets('a restored session skips sign-in: quiz first time, app after', (tester) async {
      final auth = FakeAuthService(
        accounts: {_email: _password},
        signedInAs: const AuthSession(userId: 'u1', email: _email),
      );
      await _start(tester, auth);
      await _enter(tester);

      expect(_onSignIn, findsNothing);
      expect(_onQuiz, findsOneWidget);
      await _skipQuiz(tester);
      expect(find.text('Overview'), findsWidgets);

      // Leave to the landing page and come back: still signed in, profile set.
      await _openSettings(tester);
      await tester.scrollUntilVisible(
        find.text('Exit to landing'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('Exit to landing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exit to landing'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_onLanding, findsOneWidget);
      await _enter(tester);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(_onQuiz, findsNothing);
      expect(find.text('Overview'), findsWidgets);
    });

    testWidgets('signing in moves on to onboarding', (tester) async {
      await _start(tester, FakeAuthService(accounts: {_email: _password}));
      await _enter(tester);

      await _fillAndSubmit(tester, _email, _password);

      expect(_onSignIn, findsNothing);
      expect(_onQuiz, findsOneWidget);
    });

    testWidgets('sign out in Settings returns to landing and clears the session',
        (tester) async {
      final auth = FakeAuthService(
        accounts: {_email: _password},
        signedInAs: const AuthSession(userId: 'u1', email: _email),
      );
      await _start(tester, auth);
      await _enter(tester);
      await _skipQuiz(tester);
      await _openSettings(tester);

      expect(find.text(_email), findsOneWidget);
      expect(find.byKey(const ValueKey('data-not-saved-note')), findsOneWidget);

      await tester.tap(find.text('Sign out'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(auth.signOutCalls, 1);
      expect(auth.currentSession, isNull);
      expect(_onLanding, findsOneWidget);

      // Entering again asks for sign-in.
      await _enter(tester);
      expect(_onSignIn, findsOneWidget);
    });

    testWidgets('a failed sign-out is shown and keeps you in', (tester) async {
      final auth = FakeAuthService(signedInAs: const AuthSession(userId: 'u1', email: _email));
      await _start(tester, auth);
      await _enter(tester);
      await _skipQuiz(tester);
      await _openSettings(tester);

      auth.nextError = 'Could not reach the sign-in server.';
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(find.text('Could not sign out'), findsOneWidget);
      expect(auth.currentSession, isNotNull);
      expect(_onLanding, findsNothing);
    });

    // Step 6: an expired session goes to sign-in with a message (it used to
    // go to the landing page silently).
    testWidgets('an expired session returns to sign-in with a message and closes open dialogs',
        (tester) async {
      final auth = FakeAuthService(signedInAs: const AuthSession(userId: 'u1', email: _email));
      await _start(tester, auth);
      await _enter(tester);
      await _skipQuiz(tester, keepPrompts: true);
      expect(find.text('Not now'), findsOneWidget);

      auth.expireSession();
      await tester.pump();
      // The dialog closes after the switch; give its exit animation frames.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(_onSignIn, findsOneWidget);
      expect(find.byKey(const ValueKey('session-notice')), findsOneWidget);
      expect(find.text(sessionEndedNotice), findsOneWidget);
      expect(find.text('Not now'), findsNothing);
      expect(find.text('Overview'), findsNothing);
    });

    testWidgets('the session notice goes once the user signs in again', (tester) async {
      final auth = FakeAuthService(
        accounts: {_email: _password},
        signedInAs: const AuthSession(userId: 'u1', email: _email),
      );
      await _start(tester, auth);
      await _enter(tester);
      await _skipQuiz(tester);

      auth.expireSession();
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('session-notice')), findsOneWidget);

      await _fillAndSubmit(tester, _email, _password);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('session-notice')), findsNothing);
      expect(_onSignIn, findsNothing);
    });

    testWidgets('signing out yourself goes to landing with no expiry message', (tester) async {
      final auth = FakeAuthService(signedInAs: const AuthSession(userId: 'u1', email: _email));
      await _start(tester, auth);
      await _enter(tester);
      await _skipQuiz(tester);
      await _openSettings(tester);

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(_onLanding, findsOneWidget);
      await _enter(tester);
      expect(_onSignIn, findsOneWidget);
      expect(find.byKey(const ValueKey('session-notice')), findsNothing);
    });

    testWidgets('demo mode has no sign-out and no account panel', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MizanApp());
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Get started'), findsNothing);
      await _enter(tester, label: 'Open the demo');
      // Demo mode still goes through the fake MFA.
      expect(find.textContaining('Sending a verification code'), findsOneWidget);
      expect(_onSignIn, findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('sign-in page', () {
    testWidgets('empty fields show inline validation and call nothing', (tester) async {
      final auth = FakeAuthService(accounts: {_email: _password});
      await _start(tester, auth);
      await _enter(tester);

      await tester.tap(find.text('Sign in to Mizan'));
      await tester.pump();

      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      expect(_onSignIn, findsOneWidget);
    });

    testWidgets('a malformed email is caught before sending', (tester) async {
      await _start(tester, FakeAuthService());
      await _enter(tester);

      await _fillAndSubmit(tester, 'not-an-email', _password);

      expect(find.text('That does not look like an email address.'), findsOneWidget);
    });

    testWidgets('a wrong password shows an error and stays on the page', (tester) async {
      await _start(tester, FakeAuthService(accounts: {_email: _password}));
      await _enter(tester);

      await _fillAndSubmit(tester, _email, 'wrong-password');

      expect(find.byKey(const ValueKey('sign-in-error')), findsOneWidget);
      expect(find.text('Wrong email or password.'), findsOneWidget);
      expect(_onSignIn, findsOneWidget);
    });

    testWidgets('a network error is shown', (tester) async {
      final auth = FakeAuthService(accounts: {_email: _password})
        ..nextError = describeAuthError(Exception('XMLHttpRequest error'));
      await _start(tester, auth);
      await _enter(tester);

      await _fillAndSubmit(tester, _email, _password);

      expect(find.textContaining('Check your internet connection'), findsOneWidget);
      expect(_onSignIn, findsOneWidget);
    });

    testWidgets('a sign-up that needs confirmation says to check email', (tester) async {
      final auth = FakeAuthService(requireConfirmation: true);
      await _start(tester, auth);
      await _enter(tester);

      await tester.tap(find.text('Create account'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Create your Mizan account'), findsOneWidget);

      await _fillAndSubmit(tester, _email, _password);

      expect(find.byKey(const ValueKey('sign-in-notice')), findsOneWidget);
      expect(find.textContaining('Check your email to confirm'), findsOneWidget);
      expect(auth.currentSession, isNull);
      // Back on the sign-in tab for after the link is opened.
      expect(_onSignIn, findsOneWidget);
    });

    testWidgets('create account checks password length', (tester) async {
      await _start(tester, FakeAuthService());
      await _enter(tester);
      await tester.tap(find.text('Create account'));
      await tester.pump(const Duration(milliseconds: 300));

      await _fillAndSubmit(tester, _email, '123');

      expect(find.text('Use at least 6 characters.'), findsOneWidget);
    });

    for (final size in const [Size(340, 720), Size(390, 844), Size(1680, 1050)]) {
      testWidgets('lays out cleanly at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        final auth = FakeAuthService();
        await _start(tester, auth);
        await _enter(tester);
        tester.view.physicalSize = size;
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Sign in to Mizan'));
        await tester.pump();
        await tester.tap(find.text('Create account'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows a loading state while the call is pending', (tester) async {
      final auth = FakeAuthService(
        accounts: {_email: _password},
        latency: const Duration(seconds: 1),
      );
      await _start(tester, auth);
      await _enter(tester);

      await _fill(tester, _email, _password);
      await tester.tap(find.text('Sign in to Mizan'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('sign-in-busy')), findsOneWidget);
      expect(find.text('Signing in…'), findsOneWidget);
      expect(find.text('Sign in to Mizan'), findsNothing);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_onQuiz, findsOneWidget);
    });
  });
}

/// A GoTrue client whose calls never answer. Nothing reaches the network.
class _HangingGoTrue extends sb.GoTrueClient {
  _HangingGoTrue() : super(url: 'http://localhost:9', autoRefreshToken: false);

  @override
  Future<sb.AuthResponse> signInWithPassword({
    String? email,
    String? phone,
    required String password,
    String? captchaToken,
  }) =>
      Completer<sb.AuthResponse>().future;

  @override
  Future<sb.AuthResponse> signUp({
    String? email,
    String? phone,
    required String password,
    String? emailRedirectTo,
    Map<String, dynamic>? data,
    String? captchaToken,
    sb.OtpChannel channel = sb.OtpChannel.sms,
  }) =>
      Completer<sb.AuthResponse>().future;

  @override
  Future<void> signOut({sb.SignOutScope scope = sb.SignOutScope.local}) => Completer<void>().future;
}
