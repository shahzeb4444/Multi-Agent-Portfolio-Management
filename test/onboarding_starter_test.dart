import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/pages/onboarding_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/common_widgets.dart';

import 'support/fake_mizan_api.dart';
import 'support/fake_supabase_gateway.dart';

/// Plan F1 screens: the investor questions after the risk and Shariah
/// questions, the four choices, the starter preview on recorded replies, the
/// PSX demo stocks and "I already own stocks". Fakes only, no network.

typedef _Done = ({RiskProfile profile, bool islamicOnly, InvestorProfile? investor});

Future<List<_Done>> _pump(WidgetTester tester, AppState state, {Size size = const Size(1280, 4000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final done = <_Done>[];
  await tester.pumpWidget(
    AppTheme(
      palette: AppPalette.dark,
      prefs: const AppPrefs(),
      setPrefs: (_) {},
      child: AppScope(
        state: state,
        child: MaterialApp(
          theme: buildMaterialTheme(AppPalette.dark),
          home: Scaffold(
            body: RiskOnboardingFlow(
              onComplete: (p, i, inv) => done.add((profile: p, islamicOnly: i, investor: inv)),
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  return done;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

Finder _field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextFormField));

/// Answers the five original questions (scores 2 + 1 + 1 + 0 = 4: "Conservative").
Future<void> _answerRisk(WidgetTester tester) async {
  for (final answer in [
    'Hold and wait it out',
    '1 to 3 years',
    'Steady growth, nothing dramatic',
    'None — this is new to me',
  ]) {
    await _tapText(tester, answer);
    await _tapText(tester, 'Next');
  }
  await _tapText(tester, 'Yes, strictly');
  await _tapText(tester, 'Next');
}

/// Answers everything, with [amount] typed on the amount question.
Future<void> _answerAll(WidgetTester tester, {String amount = '10,00,000', String topup = ''}) async {
  await _answerRisk(tester);
  await _tapKey(tester, 'goal-growth');
  await _tapText(tester, 'Next');
  // Horizon starts from the second risk answer (1 to 3 years).
  await _tapText(tester, 'Next');
  await tester.enterText(_field('invest-amount'), amount);
  if (topup.isNotEmpty) await tester.enterText(_field('invest-topup'), topup);
  await _tapText(tester, 'Next');
  // Experience starts from the fourth risk answer (none: beginner).
  await _tapText(tester, 'Next');
}

AppState _live(FakeMizanApi api, {SupabaseRepository? repository}) => AppState(
      agentApi: api,
      repository: repository,
      starterPollInterval: Duration.zero,
      clock: () => DateTime(2026, 12, 9, 10),
    );

void main() {
  testWidgets('"Skip for now" on the first question still completes as before', (tester) async {
    final done = await _pump(tester, AppState());
    await _tapText(tester, 'Skip for now');
    expect(done.single.profile, RiskProfile.balanced);
    expect(done.single.islamicOnly, isTrue);
    expect(done.single.investor, isNull);
  });

  testWidgets('the investor questions follow the Shariah one; horizon and experience start from the risk answers',
      (tester) async {
    final done = await _pump(tester, AppState());
    await _answerRisk(tester);
    expect(find.text('QUESTION 6 OF 9'), findsOneWidget);
    expect(find.text('What is this money for?'), findsOneWidget);
    await _tapKey(tester, 'goal-income');
    await _tapText(tester, 'Next');
    expect(find.text('How long can it stay invested?'), findsOneWidget);
    await _tapText(tester, 'Next');
    await tester.enterText(_field('invest-amount'), '0');
    await _tapText(tester, 'Next');
    expect(find.text('Must be more than zero.'), findsOneWidget);
    expect(find.text('How much do you want to invest?'), findsOneWidget);
    await tester.enterText(_field('invest-amount'), '5,00,000');
    await tester.enterText(_field('invest-topup'), '-1');
    await _tapText(tester, 'Next');
    expect(find.text('Cannot be negative.'), findsOneWidget);
    await tester.enterText(_field('invest-topup'), '20000');
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Next');

    expect(find.byKey(const ValueKey('onboarding-result')), findsOneWidget);
    expect(find.textContaining('Goal: Income'), findsOneWidget);
    // Demo mode: no debate service, so no starter choice.
    expect(find.byKey(const ValueKey('choice-starter')), findsNothing);
    expect(find.byKey(const ValueKey('choice-own')), findsOneWidget);
    expect(find.byKey(const ValueKey('choice-psx')), findsOneWidget);
    await _tapKey(tester, 'choice-skip');
    final d = done.single;
    expect(d.profile, RiskProfile.conservative);
    expect(d.investor, const InvestorProfile(
      goal: InvestGoal.income,
      horizon: InvestHorizon.oneToThree,
      investableAmount: 500000,
      monthlyTopup: 20000,
      experience: InvestExperience.beginner,
    ));
  });

  testWidgets('"Skip for now" on an investor question goes on to the choices with the risk answers kept',
      (tester) async {
    final done = await _pump(tester, AppState());
    await _answerRisk(tester);
    await _tapText(tester, 'Skip for now');
    expect(find.byKey(const ValueKey('onboarding-result')), findsOneWidget);
    expect(done, isEmpty);
  });

  testWidgets('starter: the code answer at once, the final plan, then Accept adds the picks and finishes',
      (tester) async {
    final api = FakeMizanApi();
    final state = _live(api);
    final before = state.holdings.length;
    final done = await _pump(tester, state);
    await _answerAll(tester);
    await _tapKey(tester, 'choice-starter');

    expect(api.starters.single.toJson(), containsPair('amount_pkr', 1000000.0));
    expect(api.starters.single.toJson()['backend'], 'local');
    expect(find.byKey(const ValueKey('starter-preview')), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-warning')), findsOneWidget);
    expect(find.textContaining('This is AI'), findsWidgets);
    expect(find.byKey(const ValueKey('starter-finished')), findsOneWidget);
    expect(find.textContaining('Final plan'), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-pick-EFERT')), findsOneWidget);
    // D29: the pick sits under its PSX sector heading and carries the sector tag.
    expect(find.byKey(const ValueKey('starter-sector-Fertilizer')), findsOneWidget);
    expect(find.text('Fertilizer'), findsWidgets);
    expect(find.textContaining('PKR 1,195.24, the close of 2026-12-08 (mizan:advisor price items)'), findsOneWidget);
    expect(find.text('Lot size assumed'), findsWidgets);
    expect(find.text('Below your risk'), findsOneWidget);
    expect(find.text('+3.3% to +53.7%'), findsOneWidget);
    expect(find.text('6.7%'), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-swap-PPL')), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-not-scored-shariah')), findsOneWidget);
    expect(find.text('Written by the model, checked by code'), findsOneWidget);
    expect(find.textContaining('guarantee'), findsNothing);

    // The riskier variant can be looked at.
    await _tapText(tester, 'One step riskier');
    expect(find.byKey(const ValueKey('starter-summary-riskier')), findsOneWidget);
    await _tapText(tester, 'Suggested');

    await _tapKey(tester, 'starter-accept');
    expect(state.holdings.length, before + 8);
    expect(state.holdings.last.tags, contains('Starter plan'));
    expect(done.single.investor!.investableAmount, 1000000);
  });

  testWidgets('starter: Accept waits while the checks run, and Stop keeps the code answer', (tester) async {
    final api = FakeMizanApi()..jobReplies = [recordedStarter('starter_running')];
    final state = AppState(agentApi: api, starterPollInterval: const Duration(seconds: 30));
    await _pump(tester, state);
    await _answerAll(tester);
    await _tapKey(tester, 'choice-starter');
    expect(find.byKey(const ValueKey('starter-running')), findsOneWidget);
    expect(find.textContaining('It is not final'), findsOneWidget);
    expect(find.text('Wait for the checks to finish: the picks can still change.'), findsOneWidget);
    final accept = tester.widget<AppButton>(find.byKey(const ValueKey('starter-accept')));
    expect(accept.onPressed, isNull);
    await _tapKey(tester, 'starter-stop');
    expect(find.byKey(const ValueKey('starter-failure')), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-check-again')), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-pick-PPL')), findsOneWidget);
    // Let the stopped follow loop's pending wait run out; it checks nothing more.
    final checks = api.jobChecks.length;
    await tester.pump(const Duration(seconds: 31));
    expect(api.jobChecks.length, checks);
  });

  testWidgets('starter: a refused request shows the backend message and Not now keeps nothing', (tester) async {
    final api = FakeMizanApi()
      ..starterFailure = MizanApiFailure.fromAdviceStatus(503, 'no prices in the snapshot for 2026-12-08');
    final state = _live(api);
    final before = state.holdings.length;
    final done = await _pump(tester, state);
    await _answerAll(tester);
    await _tapKey(tester, 'choice-starter');
    expect(find.text('Prices or evidence not available'), findsOneWidget);
    expect(find.textContaining('no prices in the snapshot'), findsOneWidget);
    expect(find.byKey(const ValueKey('starter-try-again')), findsOneWidget);
    await _tapKey(tester, 'starter-not-now');
    expect(find.byKey(const ValueKey('onboarding-result')), findsOneWidget);
    expect(state.starterReply, isNull);
    expect(state.holdings.length, before);
    expect(done, isEmpty);
  });

  testWidgets('starter: a failed write rolls back, says so, and stays on the preview', (tester) async {
    final db = FakeSupabaseGateway()..profile!['risk_profile'] = 'balanced';
    final state = _live(FakeMizanApi(), repository: SupabaseRepository(db));
    await state.load();
    final done = await _pump(tester, state);
    await _answerAll(tester);
    await _tapKey(tester, 'choice-starter');
    db.nextError = Exception('XMLHttpRequest error');
    await _tapKey(tester, 'starter-accept');
    expect(state.holdings, isEmpty);
    expect(find.byKey(const ValueKey('starter-save-error')), findsOneWidget);
    expect(done, isEmpty);
  });

  testWidgets('the starter choice says what it needs when the amount was left out', (tester) async {
    final done = await _pump(tester, _live(FakeMizanApi()));
    await _answerAll(tester, amount: '');
    expect(find.textContaining('Needs your goal, horizon, amount and experience'), findsOneWidget);
    await _tapKey(tester, 'choice-starter');
    expect(find.byKey(const ValueKey('starter-preview')), findsNothing);
    expect(done, isEmpty);
  });

  testWidgets('PSX demo stocks: dated prices shown, added in one go, then finished', (tester) async {
    final db = FakeSupabaseGateway()..profile!['risk_profile'] = 'balanced';
    final api = FakeMizanApi()..onPrices = (t, _) async => t == 'SYS'
        ? throw MizanApiFailure.unreachable(null)
        : samplePrices(t);
    final state = _live(api, repository: SupabaseRepository(db));
    await state.load();
    final done = await _pump(tester, state);
    await _answerAll(tester);
    await _tapKey(tester, 'choice-psx');
    expect(find.byKey(const ValueKey('psx-demo-preview')), findsOneWidget);
    expect(find.byKey(const ValueKey('psx-demo-OGDC')), findsOneWidget);
    expect(find.textContaining('Close of 2026-12-08, test-feed, snapshot test-snapshot'), findsWidgets);
    expect(find.byKey(const ValueKey('psx-demo-fallback')), findsOneWidget);
    expect(find.text('Demo price'), findsOneWidget);
    await _tapKey(tester, 'psx-demo-add');
    expect(db.batches.single.$2, hasLength(7));
    expect(state.holdings, hasLength(7));
    expect(done, hasLength(1));
  });

  testWidgets('PSX demo stocks in demo mode: already held, nothing to add', (tester) async {
    final done = await _pump(tester, AppState());
    await _answerAll(tester);
    await _tapKey(tester, 'choice-psx');
    expect(find.byKey(const ValueKey('psx-demo-empty')), findsOneWidget);
    expect(tester.widget<AppButton>(find.byKey(const ValueKey('psx-demo-add'))).onPressed, isNull);
    await _tapKey(tester, 'psx-demo-back');
    expect(find.byKey(const ValueKey('onboarding-result')), findsOneWidget);
    expect(done, isEmpty);
  });

  testWidgets('I already own stocks: the holding form opens on equities with a ticker field', (tester) async {
    final state = AppState();
    final before = state.holdings.length;
    final done = await _pump(tester, state);
    await _answerAll(tester);
    await _tapKey(tester, 'choice-own');
    expect(find.byKey(const ValueKey('holding-ticker')), findsOneWidget);
    await tester.enterText(_field('holding-name'), 'Engro Fertilizers');
    await tester.enterText(_field('holding-ticker'), 'efert');
    await tester.enterText(_field('holding-value'), '150000');
    await _tapKey(tester, 'entry-save');
    expect(state.holdings.length, before + 1);
    expect(state.holdings.last.ticker, 'EFERT');
    expect(state.holdings.last.assetClass, AssetClass.equity);
    expect(find.byKey(const ValueKey('own-stocks-added')), findsOneWidget);
    await _tapKey(tester, 'own-stocks-done');
    expect(done, hasLength(1));
  });
}
