import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/pages/agents_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';

import 'support/fake_mizan_api.dart';

/// Plan F2 screens on the Agents page: Q2 (advice on one stock) and Q3 (the
/// portfolio review), driven by the recorded backend replies through a fake
/// API. No network.

final _clock = DateTime(2026, 12, 9, 10);

AppState _live(FakeMizanApi api, {Duration poll = Duration.zero, PortfolioRepository? repository}) => AppState(
      agentApi: api,
      repository: repository,
      starterPollInterval: poll,
      clock: () => _clock,
    );

Holding _equity(String ticker, double shares, double invested) => Holding(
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

Future<void> _addStocks(AppState s) async {
  for (final h in [
    _equity('OGDC', 800, 96000),
    _equity('HUBC', 300, 27000),
    _equity('LUCK', 100, 60000),
    _equity('KEL', 2000, 10000),
  ]) {
    await s.addManualHolding(h);
  }
}

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1280, 9000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppTheme(
      palette: AppPalette.light,
      prefs: const AppPrefs(),
      setPrefs: (_) {},
      child: AppScope(
        state: state,
        child: MaterialApp(theme: buildMaterialTheme(AppPalette.light), home: const Scaffold(body: AgentsPage())),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextFormField));

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.enterText(_field(key), text);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

String _text(WidgetTester tester, String key) {
  final f = find.byKey(ValueKey(key));
  return [
    for (final e in find.descendant(of: f, matching: find.byType(Text), matchRoot: true).evaluate())
      (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '',
  ].join(' ');
}

Future<void> _askStock(WidgetTester tester, {String ticker = 'OGDC', String cash = '100000'}) async {
  await _type(tester, 'stock-ticker', ticker);
  await _type(tester, 'stock-new-cash', cash);
  await _tap(tester, 'stock-goal-Growth');
  await _tap(tester, 'stock-submit');
}

/// The recorded weak-debate reply with nothing recommended.
StockAdviceReply _nothingRecommended() {
  final body = recordedAdvisorFile('stock_finished_weak')['body']! as Map<String, Object?>;
  final advice = Map<String, Object?>.of(body['advice']! as Map<String, Object?>);
  final plan = Map<String, Object?>.of(advice['plan']! as Map<String, Object?>);
  plan['recommended'] = null;
  plan['recommendation_reason'] = 'No option fits the Balanced band with a passing debate.';
  plan['options'] = [
    for (final o in plan['options']! as List) {...(o as Map<String, Object?>), 'recommended': false},
  ];
  advice['plan'] = plan;
  return StockAdviceReply.fromJson({...body, 'advice': advice});
}

void main() {
  group('hidden in demo mode', () {
    testWidgets('without the agent API neither advisor section is on the page', (tester) async {
      await _pump(tester, AppState());
      expect(find.byKey(const ValueKey('stock-advice')), findsNothing);
      expect(find.byKey(const ValueKey('portfolio-review')), findsNothing);
    });
  });

  group('Q2 advice on one stock', () {
    testWidgets('sends the question, shows the AI warning, the final options and the recommended one', (tester) async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_finished_down')];
      final s = _live(api);
      await _pump(tester, s);
      expect(find.byKey(const ValueKey('stock-advice')), findsOneWidget);
      await _askStock(tester);
      final sent = api.stockRequests.single;
      expect(sent.ticker, 'OGDC');
      expect(sent.goal, 'growth');
      expect(sent.newCashPkr, 100000);
      expect(sent.cashPkr, 0);
      expect(find.byKey(const ValueKey('stock-warning')), findsOneWidget);
      expect(_text(tester, 'stock-warning'), contains('This is AI'));
      expect(_text(tester, 'stock-stage'), 'Final');
      expect(find.byKey(const ValueKey('stock-finished')), findsOneWidget);
      expect(find.byKey(const ValueKey('choice-opt-exit_split-recommended')), findsOneWidget);
      expect(find.byKey(const ValueKey('choice-opt-keep_stop-recommended')), findsNothing);
      expect(_text(tester, 'choice-opt-exit_split-trade-0'), allOf(contains('Sell'), contains('OGDC'), contains('Close of')));
      expect(_text(tester, 'choice-opt-exit_split-range'), contains('not a forecast'));
      expect(find.byKey(const ValueKey('choice-opt-exit_split-band')), findsOneWidget);
      expect(find.byKey(const ValueKey('choice-opt-exit_split-stock-OGDC')), findsOneWidget);
      // D29: the stock line carries its PSX sector.
      expect(find.text('Oil & Gas Exploration Companies'), findsWidgets);
      expect(find.byKey(const ValueKey('stock-explanation-source')), findsOneWidget);
      expect(find.byKey(const ValueKey('stock-recommendation')), findsOneWidget);
      // The rules trace, in the backend's words.
      await _tap(tester, 'choice-opt-exit_split-trace');
      expect(find.textContaining('Q2_DEBATE_ROW: row down_confident'), findsOneWidget);
    });

    testWidgets('the code answer first, marked not final, with progress, waiting options and Stop', (tester) async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_running')];
      final s = _live(api, poll: const Duration(minutes: 1));
      await _pump(tester, s);
      await _askStock(tester);
      expect(find.byKey(const ValueKey('stock-running')), findsOneWidget);
      expect(_text(tester, 'stock-stage'), 'From code, not final');
      expect(find.byKey(const ValueKey('choice-opt-move_to_candidate-waiting')), findsOneWidget);
      expect(find.byKey(const ValueKey('choice-opt-move_to_candidate-recommended')), findsNothing);
      await _tap(tester, 'stock-stop');
      expect(find.byKey(const ValueKey('stock-failure')), findsOneWidget);
      expect(find.byKey(const ValueKey('stock-check-again')), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      api.stockJobReplies = [recordedStock('stock_finished_down')];
      api.stockJobChecks.clear();
      await _tap(tester, 'stock-check-again');
      await tester.pump(const Duration(minutes: 1));
      await _settle(tester);
      expect(find.byKey(const ValueKey('stock-finished')), findsOneWidget);
      expect(_text(tester, 'stock-stage'), 'Final');
    });

    testWidgets('a backend failure is shown with its text and Try again', (tester) async {
      final api = FakeMizanApi()
        ..stockFailure = MizanApiFailure.fromAdviceStatus(503, 'no prices for OGDC', route: AdviceRoute.stock);
      await _pump(tester, _live(api));
      await _askStock(tester);
      expect(find.byKey(const ValueKey('stock-failure')), findsOneWidget);
      expect(_text(tester, 'stock-failure'), allOf(contains('Prices or evidence not available'), contains('no prices for OGDC')));
      expect(find.byKey(const ValueKey('stock-try-again')), findsOneWidget);
      expect(find.byKey(const ValueKey('stock-warning')), findsNothing);
    });

    testWidgets('a job that failed on the model keeps its advice and says why', (tester) async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_failed')];
      await _pump(tester, _live(api));
      await _askStock(tester);
      expect(find.byKey(const ValueKey('stock-job-failed')), findsOneWidget);
      expect(find.byKey(const ValueKey('choice-opt-trim_to_cap-recommended')), findsOneWidget);
    });

    testWidgets('when nothing is recommended the reason is shown plainly', (tester) async {
      final api = FakeMizanApi()..onStock = (_) async => _nothingRecommended();
      await _pump(tester, _live(api));
      await _askStock(tester);
      expect(_text(tester, 'stock-recommendation'),
          allOf(contains('Nothing is recommended'), contains('No option fits the Balanced band')));
      for (final id in ['opt-keep', 'opt-trim_to_cap', 'opt-move_to_candidate']) {
        expect(find.byKey(ValueKey('choice-$id-recommended')), findsNothing);
      }
    });

    testWidgets('a template explanation and the stop plan', (tester) async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_template_fallback')];
      await _pump(tester, _live(api));
      await _askStock(tester);
      expect(_text(tester, 'stock-explanation-source'), 'Template built by code');
      expect(find.text('Stop price'), findsOneWidget);
    });

    testWidgets('a missing goal or ticker is refused in the form; nothing is sent', (tester) async {
      final api = FakeMizanApi();
      await _pump(tester, _live(api));
      await _tap(tester, 'stock-submit');
      expect(api.stockRequests, isEmpty);
      expect(find.text('Pick or type a ticker.'), findsOneWidget);
    });

    testWidgets('"Make this my default" saves the risk level for the account', (tester) async {
      final s = _live(FakeMizanApi(), repository: DemoRepository());
      await s.setDefaultRisk(RiskProfile.balanced);
      await _pump(tester, s);
      expect(_text(tester, 'stock-risk-default'), contains('Your default: Balanced'));
      expect(find.byKey(const ValueKey('stock-make-default')), findsNothing);
      final growth = find.descendant(of: find.byKey(const ValueKey('stock-risk')), matching: find.text('Growth-seeking'));
      await tester.ensureVisible(growth);
      await tester.tap(growth);
      await _settle(tester);
      await _tap(tester, 'stock-make-default');
      expect(s.riskProfile, RiskProfile.growth);
      expect(find.byKey(const ValueKey('stock-make-default')), findsNothing);
    });
  });

  group('Q3 portfolio review', () {
    testWidgets('lists what is sent and what is not analysed', (tester) async {
      final s = _live(FakeMizanApi(), repository: DemoRepository());
      await _addStocks(s);
      await _pump(tester, s);
      final note = _text(tester, 'review-holdings-note');
      expect(note, contains('Sent to the service: OGDC 800 shares'));
      expect(note, contains('not analysed (no ticker)'));
      expect(note, contains('not shares'));
    });

    testWidgets('asks the backend\'s questions, then shows three portfolios; Apply writes the recommended one', (tester) async {
      final api = FakeMizanApi()
        ..onPortfolio = ((r) async =>
            r.goal == null ? recordedPortfolio('portfolio_needs_intake') : recordedPortfolio('portfolio_started'))
        ..portfolioJobReplies = [recordedPortfolio('portfolio_finished')];
      final s = _live(api, repository: DemoRepository());
      await _addStocks(s);
      await _pump(tester, s);
      await _type(tester, 'review-new-cash', '2000000');
      await _tap(tester, 'review-submit');
      expect(find.byKey(const ValueKey('review-intake')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-warning')), findsOneWidget);
      await _tap(tester, 'intake-risk_level-Balanced');
      await _tap(tester, 'intake-goal-growth');
      await _tap(tester, 'intake-continue');
      expect(api.portfolioRequests.last.goal, 'growth');
      expect(api.portfolioRequests.last.newCashPkr, 2000000);
      expect(api.portfolioRequests.last.cashPkr, 0);
      expect(find.byKey(const ValueKey('review-intake')), findsNothing);
      for (final id in ['cand-minimal', 'cand-balanced', 'cand-goal_focused']) {
        expect(find.byKey(ValueKey('choice-$id')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('choice-cand-minimal-recommended')), findsOneWidget);
      // D29: weights summed by sector, from the backend's own weights.
      expect(find.byKey(const ValueKey('choice-cand-minimal-sectors'), skipOffstage: false), findsOneWidget);
      // The balanced portfolio used its turnover limit: the top-up is
      // invested over more than one review.
      expect(_text(tester, 'choice-cand-balanced-topup'), contains('more than one review can invest'));
      expect(_text(tester, 'review-apply-note'), contains('Nothing is traded'));
      await _tap(tester, 'review-apply');
      expect(find.byKey(const ValueKey('review-applied')), findsOneWidget);
      expect(s.holdings.firstWhere((h) => h.ticker == 'KEL').quantity, 1401);
      expect(_text(tester, 'review-apply-note'), contains('already applied'));
    });

    testWidgets('trades not yet fully checked are marked; "Check these too" checks them', (tester) async {
      final api = FakeMizanApi()..portfolioJobReplies = [recordedPortfolio('portfolio_not_fully_checked')];
      final s = _live(api, repository: DemoRepository());
      await _addStocks(s);
      await s.saveInvestor(const InvestorProfile(goal: InvestGoal.growth, horizon: InvestHorizon.oneToThree));
      await _pump(tester, s);
      await _tap(tester, 'review-submit');
      expect(find.byKey(const ValueKey('choice-cand-balanced-pending')), findsOneWidget);
      expect(_text(tester, 'review-not-checked'), contains('UBL, EFERT'));
      api.portfolioJobReplies = [recordedPortfolio('portfolio_check_finished')];
      api.portfolioJobChecks.clear();
      await _tap(tester, 'review-check-more');
      expect(api.checkCalls, hasLength(1));
      expect(find.byKey(const ValueKey('review-not-checked')), findsNothing);
      expect(find.byKey(const ValueKey('choice-cand-balanced-pending')), findsNothing);
      expect(find.byKey(const ValueKey('choice-cand-balanced-recommended')), findsOneWidget);
    });

    testWidgets('a refused review shows the backend\'s reason', (tester) async {
      final api = FakeMizanApi()
        ..portfolioFailure = MizanApiFailure.fromAdviceStatus(422, 'repeated: OGDC', route: AdviceRoute.portfolio);
      final s = _live(api, repository: DemoRepository());
      await _addStocks(s);
      await _pump(tester, s);
      await _tap(tester, 'review-submit');
      expect(_text(tester, 'review-failure'), contains('repeated: OGDC'));
    });

    testWidgets('with nothing to send the review is refused in the app', (tester) async {
      final api = FakeMizanApi();
      await _pump(tester, _live(api));
      await _tap(tester, 'review-submit');
      expect(api.portfolioRequests, isEmpty);
      expect(_text(tester, 'review-failure'), contains('nothing to review'));
    });
  });
}
