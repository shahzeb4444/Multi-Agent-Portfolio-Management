import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:portfolio_app/app/app_shell.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/core/auth_service.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/main.dart';
import 'package:portfolio_app/widgets/common_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_supabase_gateway.dart';

/// The app in Supabase mode (plan step 4): sign-in through [FakeAuthService],
/// data through [SupabaseRepository] on an in-memory gateway. No network and
/// no Supabase project are involved.

const _email = 'ayesha@example.com';
const _user = AuthSession(userId: 'u1', email: _email);

final _onQuiz = find.textContaining('drops 20%');
final _emptyOverview = find.byKey(const ValueKey('empty-overview'));

Future<void> _start(
  WidgetTester tester,
  FakeSupabaseGateway db, {
  FakeAuthService? auth,
  Size size = const Size(1440, 1000),
  Duration timeout = SupabaseRepository.defaultTimeout,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final a = auth ?? FakeAuthService(signedInAs: _user);
  addTearDown(a.dispose);

  await tester.pumpWidget(MizanApp(auth: a, repository: () => SupabaseRepository(db, timeout: timeout)));
  await tester.pump(const Duration(milliseconds: 600));
  expect(find.text('Open the demo'), findsNothing);
  // On a phone the nav bar's short label is the one on screen.
  await tester.tap(find.text(size.width < 600 ? 'Start' : 'Get started').first);
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

/// A gateway whose profile has finished onboarding.
FakeSupabaseGateway _onboarded() => FakeSupabaseGateway()..profile!['risk_profile'] = 'balanced';

void main() {
  group('onboarding is saved', () {
    testWidgets('no risk profile: the quiz runs and its answer is saved; a refresh skips it',
        (tester) async {
      final db = FakeSupabaseGateway();
      await _start(tester, db);
      expect(_onQuiz, findsOneWidget);

      await tester.tap(find.text('Skip for now').first);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(db.profile!['risk_profile'], 'balanced');
      expect(db.profile!['islamic_only'], isTrue);
      // No demo Inbox prompts on saved data.
      expect(find.text('Not now'), findsNothing);
      expect(_emptyOverview, findsOneWidget);

      // A refresh: a new app on the same saved data goes straight in.
      await tester.pumpWidget(const SizedBox());
      await _start(tester, db);
      expect(_onQuiz, findsNothing);
      expect(_emptyOverview, findsOneWidget);
    });
  });

  group('empty portfolio', () {
    testWidgets('shows the empty state with both buttons', (tester) async {
      await _start(tester, _onboarded());

      expect(_emptyOverview, findsOneWidget);
      expect(find.text('Your portfolio is empty'), findsOneWidget);
      expect(find.text('Load demo portfolio'), findsOneWidget);
      expect(find.text('Add manually'), findsOneWidget);
      expect(tester.widget<AppButton>(find.byKey(const ValueKey('load-demo-portfolio'))).onPressed, isNotNull);
      // Since step 5, "Add manually" opens the holding form.
      await tester.tap(find.byKey(const ValueKey('add-manually')));
      await tester.pumpAndSettle();
      expect(find.text('Add a holding'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('"Load demo portfolio" seeds the account and shows it', (tester) async {
      final db = _onboarded()..seedRows = [for (final h in demoHoldings) holdingToRow(h)];
      await _start(tester, db);

      await tester.tap(find.text('Load demo portfolio'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(db.rpcCalls, 1);
      expect(db.tables['holdings'], hasLength(demoHoldings.length));
      expect(_emptyOverview, findsNothing);
      expect(find.text('Your portfolio is empty'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed seed is shown and the empty state stays', (tester) async {
      final db = _onboarded();
      await _start(tester, db);

      db.nextError = Exception('XMLHttpRequest error');
      await tester.tap(find.text('Load demo portfolio'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(find.byKey(const ValueKey('seed-error')), findsOneWidget);
      expect(find.textContaining('Could not load the demo portfolio'), findsOneWidget);
      expect(find.textContaining('internet connection'), findsOneWidget);
      expect(_emptyOverview, findsOneWidget);
      // The button is usable again for a retry.
      expect(find.text('Load demo portfolio'), findsOneWidget);
    });

    testWidgets('a holding that already exists means no empty state', (tester) async {
      final db = _onboarded()..store('holdings', holdingToRow(demoHoldings.first));
      await _start(tester, db);
      expect(_emptyOverview, findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final size in const [Size(340, 720), Size(390, 844)]) {
      testWidgets('lays out on a phone ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await _start(tester, _onboarded(), size: size);
        expect(_emptyOverview, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('not demo mode', () {
    testWidgets('Settings hides "Reset the demo" and the not-saved note', (tester) async {
      final db = _onboarded()..store('holdings', holdingToRow(demoHoldings.first));
      await _start(tester, db);

      await tester.tap(find.text('Sources & settings').first);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(find.text(_email), findsOneWidget);
      expect(find.text('Reset the demo'), findsNothing);
      expect(find.byKey(const ValueKey('data-not-saved-note')), findsNothing);
    });

    testWidgets('a load failure shows the reason and a retry', (tester) async {
      final db = _onboarded()..nextError = Exception('XMLHttpRequest error');
      await _start(tester, db);

      expect(find.text('Your portfolio could not be loaded'), findsOneWidget);
      expect(find.textContaining('internet connection'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(_emptyOverview, findsOneWidget);
    });

    testWidgets('a load that never answers shows the timeout and a working retry', (tester) async {
      final db = _onboarded()..hang = true;
      await _start(tester, db, timeout: const Duration(seconds: 5));

      // pumpAndSettle in _start ran past the timeout: no spinner is left.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Your portfolio could not be loaded'), findsOneWidget);
      expect(find.textContaining('did not answer within 5 seconds'), findsOneWidget);

      db.hang = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(_emptyOverview, findsOneWidget);
    });

    testWidgets('a session the server refuses sends the user to sign-in with a message',
        (tester) async {
      final db = _onboarded()
        ..nextError = const sb.PostgrestException(message: 'JWT expired', code: 'PGRST301');
      final auth = FakeAuthService(signedInAs: _user);
      await _start(tester, db, auth: auth);

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text(sessionRefusedNotice), findsOneWidget);
      expect(auth.signOutCalls, 1);
      expect(auth.currentSession, isNull);
      expect(find.text('Your portfolio could not be loaded'), findsNothing);
    });

    testWidgets('a session refused during a save also goes to sign-in', (tester) async {
      final db = _onboarded()..store('holdings', holdingToRow(demoHoldings.first));
      final auth = FakeAuthService(signedInAs: _user);
      await _start(tester, db, auth: auth);
      final app = AppScope.read(tester.element(find.byType(AppShell)));

      db.nextError = const sb.PostgrestException(message: 'JWT expired', code: 'PGRST301');
      await app.setFiler(true);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(find.text(sessionRefusedNotice), findsOneWidget);
      expect(auth.currentSession, isNull);
    });

    testWidgets('a save that fails offline shows the banner and is rolled back', (tester) async {
      final db = _onboarded()..store('holdings', holdingToRow(demoHoldings.first));
      await _start(tester, db);
      final app = AppScope.read(tester.element(find.byType(AppShell)));

      db.nextError = Exception('XMLHttpRequest error');
      await app.setFiler(true);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(find.text('Not saved'), findsOneWidget);
      expect(find.textContaining('internet connection'), findsOneWidget);
      expect(app.isFiler, isFalse);
      expect(db.profile!['is_filer'], isFalse);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Not saved'), findsNothing);
    });

    testWidgets('signing out and in as another user loads that user\'s data', (tester) async {
      final db = _onboarded()..store('holdings', holdingToRow(demoHoldings.first));
      final auth = FakeAuthService(signedInAs: _user, accounts: {'b@example.com': 'password-b'});
      await _start(tester, db, auth: auth);
      expect(_emptyOverview, findsNothing);

      // The second account's data, in the same fake database for simplicity.
      db.tables['holdings']!.clear();
      await tester.tap(find.text('Sources & settings').first);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await tester.tap(find.text('Get started').first);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await tester.enterText(
          find.descendant(of: find.byKey(const ValueKey('sign-in-email')), matching: find.byType(TextFormField)),
          'b@example.com');
      await tester.enterText(
          find.descendant(of: find.byKey(const ValueKey('sign-in-password')), matching: find.byType(TextFormField)),
          'password-b');
      await tester.tap(find.text('Sign in to Mizan'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      expect(_emptyOverview, findsOneWidget);
    });
  });
}
