import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/app/app_shell.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/main.dart' show sessionRefusedNotice;
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/pages/landing_page.dart';
import 'package:portfolio_app/pages/onboarding_page.dart';
import 'package:portfolio_app/pages/portfolio_page.dart';
import 'package:portfolio_app/pages/sign_in_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/committee_form.dart';
import 'package:portfolio_app/widgets/goal_form.dart';
import 'package:portfolio_app/widgets/holding_form.dart';
import 'package:portfolio_app/widgets/liability_form.dart';
import 'package:portfolio_app/widgets/load_gate.dart';
import 'package:portfolio_app/widgets/nav_bar.dart';
import 'package:portfolio_app/widgets/rates_panel.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_mizan_api.dart';
import 'support/fake_supabase_gateway.dart';

/// Layout smoke tests.
///
/// A RenderFlex overflow, an unbounded-constraint error or a failed assertion
/// all surface as an exception during pump, so pumping every page at every
/// breakpoint in both themes is a cheap mechanical check for the class of bug
/// that is otherwise only found by resizing a browser by hand.

const _sizes = <String, Size>{
  'phone': Size(390, 844),
  'phone-small': Size(340, 720),
  'tablet': Size(834, 1112),
  'laptop': Size(1280, 800),
  'desktop': Size(1680, 1050),
};

Future<void> _pumpApp(
  WidgetTester tester,
  Widget child, {
  required Size size,
  AppBrightness brightness = AppBrightness.dark,
  AppState? state,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final appState = state ?? AppState();
  var prefs = AppPrefs(brightness: brightness);
  final palette = brightness == AppBrightness.dark ? AppPalette.dark : AppPalette.light;

  await tester.pumpWidget(
    StatefulBuilder(
      builder: (context, setState) => AppTheme(
        palette: prefs.brightness == AppBrightness.dark ? AppPalette.dark : AppPalette.light,
        prefs: prefs,
        setPrefs: (p) => setState(() => prefs = p),
        child: AppScope(
          state: appState,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildMaterialTheme(palette),
            home: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
}

/// pumpAndSettle can spin on a blinking cursor; a few fixed pumps cannot.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// A blank page with one button that opens a form.
class _Opener extends StatelessWidget {
  const _Opener(this.show);

  final void Function(BuildContext) show;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(onPressed: () => show(context), child: const Text('open')),
        ),
      );
}

void main() {
  group('every destination lays out cleanly', () {
    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          for (final destination in Destination.values) {
            // A fresh tree each time: otherwise AppShell keeps its state and
            // ignores `initial`, so only the Overview was ever laid out
            // (found and fixed in step 6).
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(
              tester,
              AppShell(initial: destination, onExit: () {}),
              size: entry.value,
              brightness: brightness,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${destination.label} overflowed at ${entry.key} (${brightness.name})',
            );
          }
        });
      }
    }
  });

  group('entry forms lay out cleanly', () {
    // Each form is opened over a plain page, walked through the states that
    // change its layout (every asset class, the estimated range, every
    // validation message, the delete confirmation), and checked for errors.
    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          Future<void> open(String what, void Function(BuildContext) show) async {
            // A fresh tree, so the previous form's dialog is gone.
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(tester, _Opener(show), size: entry.value, brightness: brightness);
            await tester.tap(find.text('open'));
            await _settle(tester);
            expect(tester.takeException(), isNull,
                reason: '$what overflowed at ${entry.key} (${brightness.name})');
          }

          Future<void> tapKey(String key, String what) async {
            final f = find.byKey(ValueKey(key));
            await tester.ensureVisible(f);
            await tester.pump();
            await tester.tap(f);
            await _settle(tester);
            expect(tester.takeException(), isNull,
                reason: '$what ($key) overflowed at ${entry.key} (${brightness.name})');
          }

          final demo = AppState();

          await open('holding form', (c) => showHoldingForm(c));
          for (final ac in AssetClass.values) {
            await tapKey('holding-class-${ac.name}', 'holding form');
          }
          await tapKey('holding-source-estimated', 'holding form');
          await tapKey('entry-save', 'holding form errors');

          await open('holding edit', (c) => showHoldingForm(c, holding: demo.holdings.first));
          await tapKey('entry-delete', 'delete confirmation');

          await open('revalue', (c) => showRevalueForm(c, demo.holdingById('prop-gulberg')!));
          await open('liability form', (c) => showLiabilityForm(c));
          await tapKey('entry-save', 'liability form errors');
          await open('liability edit', (c) => showLiabilityForm(c, liability: demo.liabilities.first));
          await open('goal form', (c) => showGoalForm(c));
          await tapKey('entry-save', 'goal form errors');
          await open('goal edit', (c) => showGoalForm(c, goal: demo.goals.first));
          await open('committee form', (c) => showCommitteeForm(c));
          await tapKey('entry-save', 'committee form errors');
          await open('committee edit', (c) => showCommitteeForm(c, committee: demo.committees.first));
        });
      }
    }
  });

  group('pages with nothing entered lay out cleanly', () {
    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          // Some holdings, but no liabilities, goals or committee.
          final state = AppState();
          for (final l in state.liabilities) {
            await state.deleteLiability(l.id);
          }
          for (final g in state.goals) {
            await state.deleteGoal(g.id);
          }
          await state.deleteCommittee(state.committees.single.id);

          for (final destination in [Destination.portfolio, Destination.goals]) {
            await _pumpApp(
              tester,
              AppShell(initial: destination, onExit: () {}),
              size: entry.value,
              brightness: brightness,
              state: state,
            );
            expect(tester.takeException(), isNull,
                reason: '${destination.label} overflowed at ${entry.key} (${brightness.name})');
          }
        });
      }
    }
  });

  // Step 6: the states that only appear on a real (Supabase) account, and
  // the failure and empty states, on the in-memory gateway.
  group('account states lay out cleanly', () {
    Future<AppState> account({bool seeded = false}) async {
      final db = FakeSupabaseGateway()
        ..profile!['risk_profile'] = 'balanced'
        ..profile!['view_density'] = 'detailed';
      if (seeded) {
        for (final h in demoHoldings) {
          db.store('holdings', holdingToRow(h));
        }
        for (final l in demoLiabilities) {
          db.store('liabilities', liabilityToRow(l));
        }
        for (final g in demoGoals) {
          db.store('goals', goalToRow(g));
        }
        db.store('committees', committeeToRow(demoCommittee));
      }
      final s = AppState(repository: SupabaseRepository(db), clock: () => DateTime(2026, 10, 15, 10));
      await s.load();
      return s;
    }

    void noop(Destination d, {String? sessionId, String? classKey}) {}

    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          Future<void> check(String what, Widget page, AppState state) async {
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(tester, page, size: entry.value, brightness: brightness, state: state);
            expect(tester.takeException(), isNull,
                reason: '$what overflowed at ${entry.key} (${brightness.name})');
          }

          // Sample labels, coming-later notices, pre-run examples.
          final seeded = await account(seeded: true);
          for (final d in Destination.values) {
            await check('seeded ${d.label}', AppShell(initial: d, onExit: () {}), seeded);
          }

          // Nothing entered: every empty state, including class views.
          final empty = await account();
          for (final d in Destination.values) {
            await check('empty ${d.label}', AppShell(initial: d, onExit: () {}), empty);
          }
          for (final key in ['gold', 'committee', 'property']) {
            await check('empty class $key',
                Scaffold(body: PortfolioPage(initialClassKey: key, onNavigate: noop)), empty);
          }

          // A failed save: the banner over the Overview.
          final failing = FakeSupabaseGateway()..store('holdings', holdingToRow(demoHoldings.first));
          final saving = AppState(repository: SupabaseRepository(failing));
          await saving.load();
          failing.nextError = Exception('XMLHttpRequest error');
          await saving.setFiler(true);
          expect(saving.saveError, isNotNull);
          await check('save banner', AppShell(onExit: () {}), saving);

          // A load that timed out: the error screen with its retry.
          final slow = AppState(
            repository: SupabaseRepository(FakeSupabaseGateway()..nextError = Exception('x')),
          );
          await slow.load();
          expect(slow.loadState, LoadState.error);
          await check('load error', const LoadGate(child: SizedBox()), slow);

          // Sign-in after the session ended.
          final auth = FakeAuthService();
          addTearDown(auth.dispose);
          await check(
            'sign-in notice',
            SignInPage(auth: auth, onSignedIn: () {}, notice: sessionRefusedNotice),
            empty,
          );
        });
      }
    }
  });

  // Step 6b: "My rates" in Settings, and the pages that show which rates
  // they use, with sample rates, with the user's own, and with the panel's
  // validation and save-failure messages showing.
  group('My rates lay out cleanly', () {
    Future<(AppState, FakeSupabaseGateway)> account({DbRow rates = const {}}) async {
      final db = FakeSupabaseGateway()
        ..profile!['risk_profile'] = 'balanced'
        ..profile!['view_density'] = 'detailed'
        ..profile!.addAll(rates);
      for (final h in demoHoldings) {
        db.store('holdings', holdingToRow(h));
      }
      final s = AppState(repository: SupabaseRepository(db), clock: () => DateTime(2026, 10, 15, 10));
      await s.load();
      return (s, db);
    }

    const mine = {
      'gold_per_tola': 250000,
      'silver_per_tola': 3000,
      'usd_pkr': 280.5,
      'policy_rate': 10.5,
      'rates_updated_at': '2026-10-14T05:00:00+00:00',
    };

    void noop(Destination d, {String? sessionId, String? classKey}) {}

    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          Future<void> check(String what, Widget page, AppState state) async {
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(tester, page, size: entry.value, brightness: brightness, state: state);
            expect(tester.takeException(), isNull,
                reason: '$what overflowed at ${entry.key} (${brightness.name})');
          }

          final (sample, _) = await account();
          final (own, _) = await account(rates: mine);
          for (final (label, state) in [('sample', sample), ('own', own)]) {
            await check('$label Settings', AppShell(initial: Destination.settings, onExit: () {}), state);
            await check('$label Zakat', AppShell(initial: Destination.zakat, onExit: () {}), state);
            await check('$label Overview', AppShell(onExit: () {}), state);
            for (final key in ['gold', 'savings', 'foreign']) {
              await check('$label class $key',
                  Scaffold(body: PortfolioPage(initialClassKey: key, onNavigate: noop)), state);
            }
          }

          // The panel with every validation message, then after a failed save.
          final (failing, db) = await account();
          await check('rates panel', Scaffold(body: ListView(children: const [MyRatesPanel()])), failing);
          Finder field(String k) =>
              find.descendant(of: find.byKey(ValueKey('rate-$k')), matching: find.byType(TextFormField));
          await tester.enterText(field('gold'), '0');
          await tester.enterText(field('silver'), 'abc');
          await tester.enterText(field('usd'), '-1');
          await tester.enterText(field('policy'), '150');
          await tester.ensureVisible(find.byKey(const ValueKey('rates-save')));
          await tester.tap(find.byKey(const ValueKey('rates-save')));
          await _settle(tester);
          expect(find.text('Must be more than zero.'), findsNWidgets(2));
          expect(tester.takeException(), isNull,
              reason: 'rates panel errors overflowed at ${entry.key} (${brightness.name})');

          await tester.enterText(field('gold'), '250000');
          await tester.enterText(field('silver'), '');
          await tester.enterText(field('usd'), '');
          await tester.enterText(field('policy'), '');
          db.nextError = Exception('XMLHttpRequest error');
          await tester.ensureVisible(find.byKey(const ValueKey('rates-save')));
          await tester.tap(find.byKey(const ValueKey('rates-save')));
          await _settle(tester);
          expect(find.byKey(const ValueKey('rates-error')), findsOneWidget);
          expect(tester.takeException(), isNull,
              reason: 'rates save failure overflowed at ${entry.key} (${brightness.name})');
        });
      }
    }
  });

  // Step 6b: the Overview net worth chart from saved snapshots, in each of
  // its states (none, one day, several days, history failed to load).
  group('net worth history lays out cleanly', () {
    Future<AppState> account({int days = 0, bool failSave = false, bool failLoad = false}) async {
      final db = FakeSupabaseGateway()
        ..profile!['risk_profile'] = 'balanced'
        ..profile!['view_density'] = 'detailed';
      for (final h in demoHoldings) {
        db.store('holdings', holdingToRow(h));
      }
      for (var i = days; i > 0; i--) {
        db.store('net_worth_snapshots', snapshotToRow(NetWorthSnapshot(
          date: DateTime(2026, 10, 15 - i),
          totalAssets: 50000000.0 + i * 100000,
          totalLiabilities: 2000000,
          netWorth: 48000000.0 + i * 100000,
        )));
      }
      if (failSave) db.upsertError = Exception('XMLHttpRequest error');
      if (failLoad) db.failingSelects.add('net_worth_snapshots');
      final s = AppState(repository: SupabaseRepository(db), clock: () => DateTime(2026, 10, 15, 10));
      await s.load();
      await s.pendingSnapshotSaves;
      return s;
    }

    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          final states = {
            'no points': await account(failSave: true),
            'one point': await account(),
            'thirty points': await account(days: 29),
            'load failed': await account(failLoad: true, failSave: true),
          };
          for (final MapEntry(key: what, value: state) in states.entries) {
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(tester, AppShell(onExit: () {}),
                size: entry.value, brightness: brightness, state: state);
            expect(tester.takeException(), isNull,
                reason: 'Overview with $what overflowed at ${entry.key} (${brightness.name})');
            final shown = switch (what) {
              'one point' => 'history-one-point',
              'thirty points' => 'history-chart',
              'load failed' => 'history-error',
              _ => 'history-building',
            };
            expect(find.byKey(ValueKey(shown)), findsOneWidget, reason: what);
          }
        });
      }
    }
  });

  // Step 9: the Agents page with a live backend, in every state of the ask,
  // scrolled top to bottom (the page is a lazy list, so content below the
  // fold is only laid out once scrolled to), plus the evidence dialog.
  group('live agent session lays out cleanly', () {
    final q = AskRequest(ticker: 'SYS', asOf: DateTime(2026, 10, 15), question: 'Is revenue growing?');
    AppState live(FakeMizanApi api) =>
        AppState(agentApi: api, clock: () => DateTime(2026, 10, 16, 9, 30));

    // A long backend message, to check the error panel wraps.
    final longDetail = 'Model output rejected: claim 3 cites evidence id E17, which was not among the '
        '12 items retrieved for SYS as of 2026-10-15; ${'x' * 120}';

    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          /// Lays out [state] and scrolls to the bottom; [mustSee] is a key
          /// that has to be built on the way, so the check is not vacuous.
          Future<void> check(String what, AppState state, String mustSee) async {
            String reason(String step) => '$what ($step) overflowed at ${entry.key} (${brightness.name})';
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(tester, AppShell(initial: Destination.agents, onExit: () {}),
                size: entry.value, brightness: brightness, state: state);
            await tester.pump(const Duration(milliseconds: 300));
            expect(tester.takeException(), isNull, reason: reason('top'));
            expect(find.byKey(const ValueKey('live-ask')), findsOneWidget, reason: what);
            var seen = find.byKey(ValueKey(mustSee)).evaluate().isNotEmpty;
            final scroll = find.byKey(const Key('agents-page-scroll'));
            // Scroll to the end of the page (the advisor sections, plan F2,
            // made it longer than 12 drags on a phone).
            final position = tester
                .state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first)
                .position;
            for (var i = 0; i < 80; i++) {
              final before = position.pixels;
              await tester.drag(scroll, const Offset(0, -600), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 100));
              expect(tester.takeException(), isNull, reason: reason('scrolled ${i + 1}'));
              seen = seen || find.byKey(ValueKey(mustSee)).evaluate().isNotEmpty;
              if (i >= 11 && position.pixels == before) break;
            }
            expect(seen, isTrue, reason: '$what: $mustSee was never built');
          }

          await check('no question yet', live(FakeMizanApi()), 'ask-empty');

          final runningApi = FakeMizanApi()..hold = Completer<void>();
          final running = live(runningApi);
          unawaited(running.ask(q));
          await check('loading', running, 'ask-cancel');

          final answered = live(FakeMizanApi());
          await answered.ask(q);
          await check('answer', answered, 'ask-run-details');

          final insufficient = live(FakeMizanApi(onAsk: (r) async => insufficientAskResult()));
          await insufficient.ask(q);
          await check('insufficient evidence', insufficient, 'ask-insufficient');

          final missing = live(FakeMizanApi(onAsk: (r) async {
            final s = sampleAskResult();
            return AskResult(
              ticker: s.ticker, asOf: s.asOf, answer: s.answer,
              claims: const [Claim(text: 'A claim with no citation.', evidenceIds: []),
                Claim(text: 'A claim citing a missing id.', evidenceIds: ['E1', 'E99-LONG-ID'])],
              evidence: s.evidence, citedIds: const ['E1', 'E99-LONG-ID'],
              insufficientEvidence: false, model: 'a-very-long-model-name:with-a-tag-32b-q4_K_M',
            );
          }));
          await missing.ask(q);
          await check('missing evidence', missing, 'ask-missing-evidence');

          final rejected = live(FakeMizanApi(failure: MizanApiFailure.fromStatus(502, longDetail)));
          await rejected.ask(q);
          await check('502 error', rejected, 'ask-error-detail');

          final down = live(FakeMizanApi(
            failure: MizanApiFailure.unreachable(Uri.parse('http://localhost:8000'), 'XMLHttpRequest error'),
            healthFailure: MizanApiFailure.unreachable(Uri.parse('http://localhost:8000')),
            tickersFailure: MizanApiFailure.unreachable(Uri.parse('http://localhost:8000')),
          ));
          await down.ask(q);
          await check('backend down', down, 'tickers-error');

          final cancelledApi = FakeMizanApi()..hold = Completer<void>();
          final cancelled = live(cancelledApi);
          unawaited(cancelled.ask(q));
          cancelled.cancelAsk();
          await check('cancelled', cancelled, 'ask-error');

          // On a signed-in account: the pre-run callout sits above the examples.
          final db = FakeSupabaseGateway()
            ..profile!['risk_profile'] = 'balanced'
            ..profile!['view_density'] = 'detailed';
          final account = AppState(
            repository: SupabaseRepository(db),
            agentApi: FakeMizanApi(),
            clock: () => DateTime(2026, 10, 16, 9, 30),
          );
          await account.load();
          await account.ask(q);
          await check('account with answer', account, 'agents-pre-run');

          // The evidence dialog over the answer.
          await tester.pumpWidget(const SizedBox());
          await _pumpApp(tester, AppShell(initial: Destination.agents, onExit: () {}),
              size: entry.value, brightness: brightness, state: answered);
          final chip = find.byKey(const ValueKey('ask-ev-1-E2'));
          await tester.ensureVisible(chip);
          await tester.pump();
          await tester.tap(chip);
          await _settle(tester);
          expect(find.byKey(const ValueKey('evidence-dialog')), findsOneWidget);
          expect(tester.takeException(), isNull,
              reason: 'evidence dialog overflowed at ${entry.key} (${brightness.name})');
        });
      }
    }
  });

  group('advisor Q2 and Q3 lay out cleanly (plan F2)', () {
    final clock = DateTime(2026, 12, 9, 10);

    Holding stock(String ticker, double shares, double invested) => Holding(
          id: 'h-${ticker.toLowerCase()}',
          name: ticker,
          subtitle: '$ticker Ltd',
          assetClass: AssetClass.equity,
          value: shares * 100,
          invested: invested,
          valuationSource: ValuationSource.manual,
          liquidity: Liquidity.days,
          lastPriced: DateTime(2026, 12, 1),
          quantity: shares,
          unit: 'shares',
          unitPrice: 100,
          ticker: ticker,
        );

    Future<AppState> account(FakeMizanApi api, {Duration poll = Duration.zero}) async {
      final s = AppState(repository: DemoRepository(), agentApi: api, starterPollInterval: poll, clock: () => clock);
      for (final h in [stock('OGDC', 800, 96000), stock('HUBC', 300, 27000), stock('LUCK', 100, 60000), stock('KEL', 2000, 10000)]) {
        await s.addManualHolding(h);
      }
      return s;
    }

    const stockQ = StockAdviceRequest(
        ticker: 'OGDC', risk: RiskProfile.balanced, goal: 'growth', horizon: InvestHorizon.oneToThree, newCashPkr: 100000);
    PortfolioAdviceRequest reviewQ(AppState s, {String? goal = 'growth'}) => PortfolioAdviceRequest(
        holdings: s.advisorHoldings.request, newCashPkr: 2000000, riskLevel: 'Balanced', goal: goal, horizon: '1_3y');

    StockAdviceReply nothingRecommended() {
      final body = recordedAdvisorFile('stock_finished_weak')['body']! as Map<String, Object?>;
      final advice = Map<String, Object?>.of(body['advice']! as Map<String, Object?>);
      final plan = Map<String, Object?>.of(advice['plan']! as Map<String, Object?>)
        ..['recommended'] = null
        ..['recommendation_reason'] = 'No option fits the band with a passing debate.';
      plan['options'] = [for (final o in plan['options']! as List) {...(o as Map<String, Object?>), 'recommended': false}];
      return StockAdviceReply.fromJson({...body, 'advice': {...advice, 'plan': plan}});
    }

    final longDetail = 'No close in the last 30 days for OGDC in snapshot mizan-2026-12-08; ${'x' * 140}';

    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          /// Lays out [state] on the Agents page and scrolls to the end;
          /// every key in [mustSee] has to be built on the way.
          Future<void> check(String what, AppState state, List<String> mustSee) async {
            String reason(String step) => 'advisor $what ($step) overflowed at ${entry.key} (${brightness.name})';
            await tester.pumpWidget(const SizedBox());
            await _pumpApp(tester, AppShell(initial: Destination.agents, onExit: () {}),
                size: entry.value, brightness: brightness, state: state);
            await tester.pump(const Duration(milliseconds: 300));
            expect(tester.takeException(), isNull, reason: reason('top'));
            final seen = <String>{};
            void look() => seen.addAll(mustSee.where((k) => find.byKey(ValueKey(k)).evaluate().isNotEmpty));
            look();
            final scroll = find.byKey(const Key('agents-page-scroll'));
            final position = tester
                .state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first)
                .position;
            for (var i = 0; i < 80; i++) {
              final before = position.pixels;
              await tester.drag(scroll, const Offset(0, -700), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 100));
              expect(tester.takeException(), isNull, reason: reason('scrolled ${i + 1}'));
              look();
              if (position.pixels == before) break;
            }
            expect(seen, mustSee.toSet(), reason: '$what: some keys were never built');
          }

          await check('before a question', await account(FakeMizanApi()),
              ['stock-advice', 'stock-holdings-note', 'review-holdings-note']);

          // The code answers while the checks run, and the review's questions.
          final runningApi = FakeMizanApi()
            ..stockJobReplies = [recordedStock('stock_running')]
            ..onPortfolio = ((_) async => recordedPortfolio('portfolio_needs_intake'));
          final running = await account(runningApi, poll: const Duration(hours: 1));
          unawaited(running.requestStockAdvice(stockQ));
          await running.requestPortfolioReview(reviewQ(running, goal: null));
          await check('running', running,
              ['stock-running', 'choice-opt-move_to_candidate-waiting', 'review-intake', 'intake-goal-balanced']);
          running.stopStockAdvice();
          await tester.pump(const Duration(hours: 1));

          // Both final; the review applied, with the top-up note.
          final finalApi = FakeMizanApi()..portfolioJobReplies = [recordedPortfolio('portfolio_finished')];
          // Real timers for the set-up: the 0 s job checks never fire on the
          // test's fake clock.
          final done = (await tester.runAsync(() async {
            final s = await account(finalApi);
            await s.requestStockAdvice(stockQ);
            await s.requestPortfolioReview(reviewQ(s));
            await s.applyPortfolioCandidate(s.portfolioReview!.plan.recommendedCandidate!);
            return s;
          }))!;
          await check('final and applied', done, [
            'choice-opt-exit_split-recommended',
            'choice-opt-exit_split-trade-0',
            'stock-explanation',
            'choice-cand-balanced-topup',
            'review-applied',
            'review-apply',
          ]);

          // A refused stock question with a long reason; a review that left
          // trades unchecked.
          final mixedApi = FakeMizanApi()
            ..stockFailure = MizanApiFailure.fromAdviceStatus(503, longDetail, route: AdviceRoute.stock)
            ..portfolioJobReplies = [recordedPortfolio('portfolio_not_fully_checked')];
          final mixed = (await tester.runAsync(() async {
            final s = await account(mixedApi);
            await s.requestStockAdvice(stockQ);
            await s.requestPortfolioReview(reviewQ(s));
            return s;
          }))!;
          await check('failure and not fully checked', mixed,
              ['stock-failure', 'review-check-more', 'choice-cand-balanced-pending']);

          // Nothing recommended; a review whose job failed on the model.
          final emptyApi = FakeMizanApi()
            ..onStock = ((_) async => nothingRecommended())
            ..portfolioJobReplies = [recordedPortfolio('portfolio_failed')];
          final empty = (await tester.runAsync(() async {
            final s = await account(emptyApi);
            await s.requestStockAdvice(stockQ);
            await s.requestPortfolioReview(reviewQ(s));
            return s;
          }))!;
          await check('nothing recommended, failed job', empty, ['stock-recommendation', 'review-job-failed']);
        });
      }
    }
  });

  group('onboarding with a starter portfolio lays out cleanly (plan F1)', () {
    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          String reason(String step) => 'onboarding $step overflowed at ${entry.key} (${brightness.name})';
          final db = FakeSupabaseGateway()..profile!['risk_profile'] = 'balanced';
          final api = FakeMizanApi()
            ..jobReplies = [recordedStarter('starter_finished')]
            ..onPrices = (t, _) async => t == 'SYS' ? throw MizanApiFailure.unreachable(null) : samplePrices(t);
          final state = AppState(
            repository: SupabaseRepository(db),
            agentApi: api,
            starterPollInterval: const Duration(seconds: 30),
            clock: () => DateTime(2026, 12, 9, 10),
          );
          await state.load();
          await _pumpApp(tester, RiskOnboardingFlow(onComplete: (_, _, _) {}),
              size: entry.value, brightness: brightness, state: state);

          Future<void> tap(Finder f) async {
            await tester.ensureVisible(f.last);
            await tester.pump();
            // Let a screen change finish first: until it does, ensureVisible
            // scrolls to where the button was.
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(f.last);
            await _settle(tester);
          }

          /// Scrolls the flow to the bottom and back, checking for errors on
          /// the way; [mustSee] has to be built at some point.
          Future<void> scrollThrough(String step, String mustSee) async {
            expect(tester.takeException(), isNull, reason: reason(step));
            final scroll = find.byType(SingleChildScrollView).first;
            var seen = find.byKey(ValueKey(mustSee)).evaluate().isNotEmpty;
            for (var i = 0; i < 14; i++) {
              await tester.drag(scroll, const Offset(0, -500), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 60));
              expect(tester.takeException(), isNull, reason: reason('$step, scrolled ${i + 1}'));
              seen = seen || find.byKey(ValueKey(mustSee)).evaluate().isNotEmpty;
            }
            expect(seen, isTrue, reason: '$step: $mustSee was never built');
            for (var i = 0; i < 14; i++) {
              await tester.drag(scroll, const Offset(0, 500), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 60));
            }
          }

          for (final answer in [
            'Hold and wait it out',
            '1 to 3 years',
            'Steady growth, nothing dramatic',
            'None — this is new to me',
            'Yes, strictly',
          ]) {
            await tap(find.text(answer));
            await tap(find.text('Next'));
          }
          await tap(find.byKey(const ValueKey('goal-stability')));
          await tap(find.text('Next'));
          await tap(find.text('Next'));
          // The amount question with both errors showing.
          await tester.enterText(find.descendant(of: find.byKey(const ValueKey('invest-amount')),
              matching: find.byType(TextFormField)), '0');
          await tester.enterText(find.descendant(of: find.byKey(const ValueKey('invest-topup')),
              matching: find.byType(TextFormField)), 'abc');
          await tap(find.text('Next'));
          await scrollThrough('amount errors', 'invest-topup');
          await tester.enterText(find.descendant(of: find.byKey(const ValueKey('invest-amount')),
              matching: find.byType(TextFormField)), '10,00,000');
          await tester.enterText(find.descendant(of: find.byKey(const ValueKey('invest-topup')),
              matching: find.byType(TextFormField)), '25,000');
          await tap(find.text('Next'));
          await tap(find.text('Next'));
          await scrollThrough('choices', 'choice-skip');

          // Starter: the code answer while the job runs, then the final plan.
          await tap(find.byKey(const ValueKey('choice-starter')));
          await scrollThrough('starter running', 'starter-accept');
          expect(find.byKey(const ValueKey('starter-running')), findsOneWidget);
          await tester.pump(const Duration(seconds: 31));
          await _settle(tester);
          await scrollThrough('starter final', 'starter-accept');
          expect(find.byKey(const ValueKey('starter-finished')), findsOneWidget);
          await tap(find.text('One step riskier'));
          await scrollThrough('starter riskier', 'starter-summary-riskier');
          await tap(find.byKey(const ValueKey('starter-not-now')));

          // Starter refused, with a long backend message.
          api.starterFailure = MizanApiFailure.fromAdviceStatus(422, 'as_of 2027-01-01 is after the data: ${'x' * 160}');
          await tap(find.byKey(const ValueKey('choice-starter')));
          await scrollThrough('starter failure', 'starter-failure');
          await tap(find.byKey(const ValueKey('starter-not-now')));

          // PSX demo stocks, one at a demo price.
          await tap(find.byKey(const ValueKey('choice-psx')));
          await scrollThrough('psx demo', 'psx-demo-add');
          expect(find.byKey(const ValueKey('psx-demo-fallback')), findsOneWidget);
          await tap(find.byKey(const ValueKey('psx-demo-back')));

          // I already own stocks: the form, then the list behind it.
          await tap(find.byKey(const ValueKey('choice-own')));
          expect(find.byKey(const ValueKey('holding-ticker')), findsOneWidget);
          expect(tester.takeException(), isNull, reason: reason('holding form'));
          Navigator.of(tester.element(find.byKey(const ValueKey('holding-name')))).pop();
          await _settle(tester);
          await scrollThrough('own stocks', 'own-stocks-done');

          // Let the stopped follow loop's wait run out.
          await tester.pump(const Duration(seconds: 31));
        });
      }
    }
  });

  group('landing page with accounts lays out cleanly', () {
    for (final entry in _sizes.entries) {
      for (final brightness in AppBrightness.values) {
        testWidgets('${entry.key} · ${brightness.name}', (tester) async {
          await _pumpApp(tester, LandingPage(onEnter: () {}, accounts: true),
              size: entry.value, brightness: brightness);
          expect(tester.takeException(), isNull);
          await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2400));
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('landing page lays out cleanly', () {
    for (final entry in _sizes.entries) {
      testWidgets(entry.key, (tester) async {
        await _pumpApp(tester, LandingPage(onEnter: () {}), size: entry.value);
        expect(tester.takeException(), isNull);

        // And it scrolls to the bottom without breaking.
        await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('core journeys', () {
    testWidgets('confirming from the inbox updates net worth', (tester) async {
      final state = AppState();
      final before = state.netWorth;

      await _pumpApp(
        tester,
        const AppShell(initial: Destination.inbox),
        size: const Size(1440, 900),
        state: state,
      );

      // Select the broker contract note, then confirm it.
      await tester.tap(find.textContaining('Bought 300 LUCK').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      final confirm = find.text('Confirm and add').first;
      await tester.ensureVisible(confirm);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(confirm);
      await tester.pump(const Duration(milliseconds: 300));

      expect(state.netWorth, greaterThan(before));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the faithfulness lab runs an intervention', (tester) async {
      await _pumpApp(
        tester,
        const AppShell(initial: Destination.agents),
        size: const Size(1440, 900),
      );

      // Faithfulness lives behind Technical mode now, not as a top-level tab.
      final technical = find.text('Technical').first;
      await tester.ensureVisible(technical);
      await tester.pump();
      await tester.tap(technical);
      await tester.pumpAndSettle();

      final faithfulnessTab = find.text('Faithfulness lab').first;
      await tester.ensureVisible(faithfulnessTab);
      await tester.pump();
      await tester.tap(faithfulnessTab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // The scoreboard withholds its own number until the harness has been
      // re-run here, even though the session card shows the recorded score.
      expect(find.textContaining('Reproduce it'), findsOneWidget);

      final run = find.text('Run').first;
      await tester.ensureVisible(run);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(run);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
    });

    testWidgets('agent views all render', (tester) async {
      await _pumpApp(
        tester,
        const AppShell(initial: Destination.agents),
        size: const Size(1280, 900),
      );

      final technical = find.text('Technical').first;
      await tester.ensureVisible(technical);
      await tester.pump();
      await tester.tap(technical);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'switching to Technical failed');

      for (final tab in ['Debate', 'Evidence', 'Faithfulness lab']) {
        final finder = find.text(tab).first;
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$tab view failed');
      }

      // The hero's mode toggle is now scrolled well out of the cache range
      // after paging through a long faithfulness lab — a plain ensureVisible
      // can't target an element that isn't mounted, so drag back to the top
      // in bounded steps first.
      final pageScroll = find.byKey(const Key('agents-page-scroll'));
      for (var i = 0; i < 6; i++) {
        await tester.drag(pageScroll, const Offset(0, 3000));
        await tester.pump();
      }
      final simple = find.text('Simple').first;
      await tester.pump();
      await tester.tap(simple);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'returning to Simple failed');
    });

    testWidgets('portfolio filters by asset class and opens a holding', (tester) async {
      await _pumpApp(
        tester,
        const AppShell(initial: Destination.portfolio),
        size: const Size(1440, 900),
      );

      for (final label in ['Committees', 'Property', 'Gold & metals', 'Equities']) {
        await tester.tap(find.text(label).first);
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: '$label filter failed');
      }
    });

    testWidgets('command palette opens and filters', (tester) async {
      await _pumpApp(
        tester,
        const AppShell(),
        size: const Size(1440, 900),
      );

      await tester.tap(find.text('Search or jump').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Jump to a page, or run something'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'zakat');
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });
  });
}
