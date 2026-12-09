import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/models/profile.dart';
import 'package:portfolio_app/services/mizan_api.dart';

import 'support/fake_mizan_api.dart';

/// The Q2 and Q3 advisor calls (plan F2) against replies recorded from the
/// real debate service (`test/fixtures/advisor/stock_*.json` and
/// `portfolio_*.json`, fake model, synthetic snapshot): request shape, where
/// each call goes, every field the screens read, and each error mapped to a
/// readable failure.

final _base = Uri.parse('http://localhost:8000');
final _debateBase = Uri.parse('http://localhost:8001');

HttpMizanApi _api(MockClientHandler handler) =>
    HttpMizanApi(_base, debateUrl: _debateBase, client: MockClient(handler));

http.Response _json(Object? body, int status) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _recorded(String name) {
  final rec = recordedAdvisorFile(name);
  return _json(rec['body'], rec['status']! as int);
}

/// A recorded body with one change made to its JSON.
Map<String, dynamic> _edited(String name, void Function(Map<String, dynamic> body) edit) {
  final body = jsonDecode(jsonEncode(recordedAdvisorFile(name)['body'])) as Map<String, dynamic>;
  edit(body);
  return body;
}

Future<MizanApiFailure> _failureOf(Future<Object?> f) async {
  try {
    await f;
  } on MizanApiFailure catch (e) {
    return e;
  }
  fail('expected a MizanApiFailure');
}

const _holdings = [
  AdvisedHoldingIn(ticker: 'OGDC', lots: 800, avgCostPkr: 120),
  AdvisedHoldingIn(ticker: 'HUBC', lots: 300, avgCostPkr: 90),
  AdvisedHoldingIn(ticker: 'KEL', lots: 2000, avgCostPkr: 5),
];

/// The request the recorded `stock_started` case sent.
StockAdviceRequest _stockRequest() => const StockAdviceRequest(
      ticker: 'OGDC',
      risk: RiskProfile.balanced,
      goal: 'balanced',
      horizon: InvestHorizon.oneToThree,
      holdings: _holdings,
      cashPkr: 50000,
      newCashPkr: 100000,
    );

/// The request the recorded `portfolio_started` case sent.
PortfolioAdviceRequest _reviewRequest({String? risk = 'Balanced', String? goal = 'balanced'}) => PortfolioAdviceRequest(
      holdings: const [
        AdvisedHoldingIn(ticker: 'OGDC', lots: 800, avgCostPkr: 120),
        AdvisedHoldingIn(ticker: 'HUBC', lots: 300, avgCostPkr: 90),
        AdvisedHoldingIn(ticker: 'LUCK', lots: 100, avgCostPkr: 600),
        AdvisedHoldingIn(ticker: 'KEL', lots: 2000, avgCostPkr: 5),
      ],
      cashPkr: 50000,
      newCashPkr: 2000000,
      riskLevel: risk,
      goal: goal,
      horizon: '1_3y',
    );

void main() {
  group('StockAdviceRequest', () {
    test('sends exactly the recorded request (the app risk names, ids, lots and average cost)', () {
      final recorded = recordedAdvisorFile('stock_started')['request']! as Map;
      expect(jsonDecode(jsonEncode(_stockRequest().toJson())), recorded);
    });

    test('sends the menu backend when set, and the ticker upper-cased', () {
      const r = StockAdviceRequest(
        ticker: ' ogdc ',
        risk: RiskProfile.growth,
        goal: 'income',
        horizon: InvestHorizon.threePlus,
        newCashPkr: 5000,
        backend: 'codex',
      );
      final json = r.toJson();
      expect(json['ticker'], 'OGDC');
      expect(json['risk_level'], 'Growth');
      expect(json['backend'], 'codex');
      expect(json['holdings'], isEmpty);
    });

    test('says what is wrong before anything is sent', () {
      StockAdviceRequest r({String ticker = 'OGDC', String goal = 'growth', double cash = 0, List<AdvisedHoldingIn> h = _holdings}) =>
          StockAdviceRequest(ticker: ticker, risk: RiskProfile.balanced, goal: goal, horizon: InvestHorizon.oneToThree,
              holdings: h, newCashPkr: cash);
      expect(r().problem, isNull);
      expect(r(ticker: '').problem, contains('Pick or type'));
      expect(r(ticker: 'OG DC').problem, contains('PSX ticker'));
      expect(r(goal: '').problem, contains('goal'));
      expect(r(cash: -1).problem, contains('negative'));
      expect(r(h: const []).problem, contains('needs something to work with'));
      expect(r(h: const [], cash: 1000).problem, isNull);
    });
  });

  group('PortfolioAdviceRequest', () {
    test('sends exactly the recorded request', () {
      final recorded = recordedAdvisorFile('portfolio_started')['request']! as Map;
      expect(jsonDecode(jsonEncode(_reviewRequest().toJson())), recorded);
    });

    test('leaves out a missing risk level and goal, as the recorded intake case did', () {
      final recorded = recordedAdvisorFile('portfolio_needs_intake')['request']! as Map;
      expect(jsonDecode(jsonEncode(_reviewRequest(risk: null, goal: null).toJson())), recorded);
    });

    test('takes the answers to the backend\'s questions', () {
      final r = _reviewRequest(risk: null, goal: null).withAnswers({'risk_level': 'Growth', 'goal': 'income'});
      expect(r.riskLevel, 'Growth');
      expect(r.goal, 'income');
      expect(r.horizon, '1_3y');
      expect(r.holdings, hasLength(4));
    });

    test('refuses an empty review and negative cash', () {
      expect(const PortfolioAdviceRequest().problem, contains('nothing to review'));
      expect(const PortfolioAdviceRequest(newCashPkr: -5).problem, contains('negative'));
      expect(const PortfolioAdviceRequest(newCashPkr: 5).problem, isNull);
    });
  });

  group('POST /advise/stock', () {
    test('goes to the debate service and reads the code answer and its running job', () async {
      late http.Request sent;
      final reply = await _api((req) async {
        sent = req;
        return _recorded('stock_started');
      }).adviseStock(_stockRequest());
      expect(sent.method, 'POST');
      expect(sent.url.toString(), 'http://localhost:8001/advise/stock');
      expect(jsonDecode(sent.body), recordedAdvisorFile('stock_started')['request']);
      expect(reply.job.status, 'running');
      expect(reply.job.kind, 'stock');
      expect(reply.job.progress, contains('debate of OGDC'));
      expect(reply.warning, contains('This is AI'));
      final advice = reply.advice!;
      expect(advice.stage, 'code');
      expect(advice.isFinal, isFalse);
      expect(advice.plan.status, 'preliminary');
      expect(advice.plan.toDebate, ['OGDC', 'PPL', 'EFERT']);
      expect(advice.plan.recommended, 'opt-trim_to_cap');
      final move = advice.plan.options.firstWhere((o) => o.kind == 'move_to_candidate');
      expect(move.waitingFor, ['EFERT']);
      expect(move.isWaiting, isTrue);
      expect(move.recommended, isFalse);
      expect(advice.explanation, isNull);
    });

    test('a finished down answer: trades with dated, sourced prices and fees, weights, band, range and chance of loss', () {
      final advice = recordedStock('stock_finished_down').advice!;
      expect(advice.isFinal, isTrue);
      final plan = advice.plan;
      expect(plan.asOf, '2026-12-08');
      expect(plan.debateRow, 'down_confident');
      expect(plan.debate!.direction, 'down');
      expect(plan.position!.overCap, isTrue);
      expect(plan.position!.cap, 0.15);
      final exit = plan.recommendedOption!;
      expect(exit.kind, 'exit_split');
      expect(exit.trades, hasLength(3));
      final sell = exit.trades.first;
      expect(sell.isSell, isTrue);
      expect(sell.ticker, 'OGDC');
      expect(sell.shares, 800);
      expect(sell.pricePkr, 524.23);
      expect(sell.priceDate, '2026-12-08');
      expect(sell.priceSource, 'mizan:advisor price items');
      expect(sell.fees.totalPkr, 807.31);
      expect(sell.fees.note, contains('TO CONFIRM'));
      expect(exit.feesPkr, 1451.13);
      expect(exit.weightsAfter['PPL'], 0.14978);
      expect(exit.weightsAfter['CASH'], 0.197071);
      expect(exit.bandLabel, 'fits');
      expect(exit.risk!.bandText, 'Fits your risk');
      expect(exit.outcomes!.p10Pct, 3.06);
      expect(exit.outcomes!.p90Pct, 61.76);
      expect(exit.chanceOfLoss, 0.0655);
      expect(exit.evidenceDepth, {'OGDC': 'titles_only', 'PPL': 'titles_only', 'EFERT': 'titles_only'});
      expect(exit.tickers, {'OGDC', 'PPL', 'EFERT'});
      expect(exit.rules, contains('Q2_FULL_SALE_GUARD'));
      expect(plan.ruleTexts['Q2_FULL_SALE_GUARD'], contains('do no harm'));
      expect(plan.trace.map((t) => t.rule), contains('Q2_COUNTERFACTUAL'));
      expect(plan.counterfactual!.dependsOnDebate, isTrue);
      expect(plan.counterfactual!.removedRecommended, 'trim_to_cap');
      expect(plan.counterfactual!.note, contains('depends on OGDC'));
      expect(plan.candidates.map((c) => c.status), ['offered', 'offered', 'not_needed', 'not_needed', 'not_needed']);
      expect(plan.notScored.map((n) => n.family), contains('shariah'));
      expect(advice.debateFor('PPL')!.source, 'stored');
      expect(advice.debateFor('OGDC')!.composite, 0.6);
      expect(advice.codeRecommended, 'trim_to_cap');
      expect(advice.recommendationChanged, isTrue);
      expect(advice.explanationSource, 'model');
      expect(advice.explanationDetail.checkPassed, isTrue);
      expect(advice.aiWarning, contains('not financial advice'));
      expect(advice.somePicksWillLose, contains('Some picks will lose'));
    });

    test('a template explanation says why the model text was refused, and keep_stop carries its stop', () {
      final advice = recordedStock('stock_template_fallback').advice!;
      expect(advice.explanationSource, 'template');
      expect(advice.explanationDetail.modelProblems.single, contains('37.5'));
      final stop = advice.plan.options.firstWhere((o) => o.kind == 'keep_stop').stop!;
      expect(stop.stopPricePkr, 503.02);
      expect(stop.priceDate, '2026-12-08');
      expect(stop.note, contains('not an order'));
    });

    test('a weak answer keeps unavailable options with their reason', () {
      final advice = recordedStock('stock_finished_weak').advice!;
      final trim = advice.plan.options.firstWhere((o) => o.kind == 'trim_to_cap');
      expect(trim.available, isFalse);
      expect(trim.notAvailableReason, contains('within the 15% cap'));
      expect(trim.risk, isNull);
      expect(advice.modelNote, contains('no new debate could be run'));
      expect(advice.plan.notes.single, startsWith('Preliminary'));
    });

    test('a stock that is not held says so', () {
      final plan = recordedStock('stock_not_held').advice!.plan;
      expect(plan.ticker, 'LUCK');
      expect(plan.position!.held, isFalse);
      expect(plan.options.where((o) => !o.available).map((o) => o.notAvailableReason).toSet(), {'you do not hold LUCK'});
    });

    test('a failed job keeps its advice and says why it stopped', () {
      final reply = recordedStock('stock_failed');
      expect(reply.job.isFailed, isTrue);
      expect(reply.job.errorKind, 'quota_exhausted');
      expect(reply.job.resetsAt, '2026-12-10T00:00:00+00:00');
      expect(reply.advice!.plan.recommended, 'opt-trim_to_cap');
    });

    test('422 keeps the backend\'s message', () async {
      final f = await _failureOf(_api((_) async => _recorded('stock_bad_input')).adviseStock(_stockRequest()));
      expect(f.kind, MizanFailureKind.badRequest);
      expect(f.title, 'Request not accepted');
      expect(f.explanation, contains('ticker'));
      expect(f.detail, contains('repeated: OGDC'));
      expect(f.statusCode, 422);
    });

    test('503 says prices or evidence are not usable', () async {
      final f = await _failureOf(
          _api((_) async => _json({'detail': 'no prices'}, 503)).adviseStock(_stockRequest()));
      expect(f.kind, MizanFailureKind.modelUnavailable);
      expect(f.title, 'Prices or evidence not available');
    });

    test('a 502 (the model\'s answer was rejected) is shown as such', () async {
      final f = await _failureOf(
          _api((_) async => _json({'detail': 'explanation refused'}, 502)).adviseStock(_stockRequest()));
      expect(f.kind, MizanFailureKind.answerRejected);
      expect(f.detail, 'explanation refused');
    });

    test('a service with no advice route says so, naming the route', () async {
      final f = await _failureOf(_api((_) async => _json({'detail': 'Not Found'}, 404)).adviseStock(_stockRequest()));
      expect(f.kind, MizanFailureKind.debateServiceMissing);
      expect(f.title, 'Stock advice not available');
      expect(f.explanation, contains('POST /advise/stock'));
    });

    test('a stopped service is "not reachable"', () async {
      final f = await _failureOf(
          _api((_) async => throw http.ClientException('Connection refused')).adviseStock(_stockRequest()));
      expect(f.kind, MizanFailureKind.unreachable);
    });

    test('a reply without the AI warning is not shown', () async {
      final f = await _failureOf(_api((_) async => _json(_edited('stock_started', (b) => b['warning'] = ''), 200))
          .adviseStock(_stockRequest()));
      expect(f.kind, MizanFailureKind.badResponse);
    });

    test('a trade without its price date is refused, naming the field', () async {
      final body = _edited('stock_finished_down', (b) {
        ((b['advice']['plan']['options'] as List).first['trades'] as List).first.remove('price_date');
      });
      final f = await _failureOf(_api((_) async => _json(body, 200)).stockAdviceJob('x'));
      expect(f.kind, MizanFailureKind.badResponse);
      expect(f.detail, contains('advice.plan.options[0].trades[0].price_date'));
    });

    test('a reply for another kind of advice is refused', () async {
      final f = await _failureOf(_api((_) async => _recorded('portfolio_finished')).stockAdviceJob('x'));
      expect(f.kind, MizanFailureKind.badResponse);
    });

    test('the job route reads the finished answer; an unknown job says the service no longer has it', () async {
      late Uri url;
      final reply = await _api((req) async {
        url = req.url;
        return _recorded('stock_finished_down');
      }).stockAdviceJob('cb93118caeb14515a4e5aac58fa3e1a8');
      expect(url.toString(), 'http://localhost:8001/advise/jobs/cb93118caeb14515a4e5aac58fa3e1a8');
      expect(reply.job.isDone, isTrue);
      final f = await _failureOf(
          _api((_) async => _json({'detail': "no advice job 'x'"}, 404)).stockAdviceJob('x'));
      expect(f.kind, MizanFailureKind.adviceJobMissing);
      expect(f.explanation, contains('Ask about the stock again'));
    });
  });

  group('POST /advise/portfolio', () {
    test('a missing risk level and goal come back as the backend\'s questions, with no job', () async {
      late http.Request sent;
      final reply = await _api((req) async {
        sent = req;
        return _recorded('portfolio_needs_intake');
      }).advisePortfolio(_reviewRequest(risk: null, goal: null));
      expect(sent.url.toString(), 'http://localhost:8001/advise/portfolio');
      expect(reply.needsIntake, isTrue);
      expect(reply.job, isNull);
      expect(reply.intake!.map((q) => q.field), ['risk_level', 'goal']);
      expect(reply.intake!.first.options, ['Conservative', 'Balanced', 'Growth']);
      expect(reply.intake!.first.note, contains('this review only'));
      expect(reply.warning, contains('This is AI'));
    });

    test('the code answer: three candidates, trades not yet fully checked left out', () async {
      final reply = await _api((_) async => _recorded('portfolio_started')).advisePortfolio(_reviewRequest());
      expect(reply.job!.status, 'running');
      expect(reply.job!.kind, 'portfolio');
      final advice = reply.advice!;
      expect(advice.stage, 'code');
      expect(advice.notYetChecked, ['PPL', 'EFERT', 'UBL']);
      expect(advice.plan.candidates.map((c) => c.kind), ['minimal', 'balanced', 'goal_focused']);
      final balanced = advice.plan.candidates[1];
      expect(balanced.pendingTrades.map((p) => p.ticker), ['PPL', 'EFERT']);
      expect(balanced.pendingTrades.first.reason, contains('not yet fully checked'));
      expect(balanced.pendingTrades.first.shareOfEquity, 0.14963);
      expect(balanced.tickers, containsAll(['PPL', 'EFERT']));
      expect(advice.plan.recommended, 'cand-minimal');
    });

    test('the finished review: diagnosis, holdings, trades with their rule and check, turnover and its limit', () {
      final advice = recordedPortfolio('portfolio_finished').advice!;
      final plan = advice.plan;
      expect(advice.isFinal, isTrue);
      final d = plan.diagnosis!;
      expect(d.breaches.single, contains('KEL is 21.41%'));
      expect(d.risk!.bandText, 'Below your risk');
      expect(d.cashReserve, 0.1);
      expect(plan.holdings.firstWhere((h) => h.ticker == 'HUBC').sectorProxy, contains('proxy'));
      final minimal = plan.recommendedCandidate!;
      expect(minimal.kind, 'minimal');
      expect(minimal.trades.single.rule, 'P3_TRIM_CAP');
      expect(minimal.trades.single.check, 'rule');
      expect(minimal.trades.single.reason, contains('trim to the 15% cap'));
      expect(minimal.turnoverPct, 6.41);
      expect(minimal.turnoverLimitPct, 30.0);
      expect(minimal.atTurnoverLimit, isFalse);
      final balanced = plan.candidates[1];
      expect(balanced.atTurnoverLimit, isTrue);
      expect(balanced.breachesLeft.single, contains('KEL stays above'));
      expect(balanced.destinations.map((x) => x.ticker), ['PPL', 'EFERT']);
      expect(balanced.destinations.first.debate!.composite, 0.6);
      expect(balanced.trades[1].check, 'debate_view');
      expect(plan.counterfactual!.dependsOnDebate, isFalse);
      expect(plan.warnings, hasLength(3));
      expect(advice.holdingDebates.firstWhere((x) => x.ticker == 'OGDC').source, 'stored');
      expect(advice.debateFor('UBL')!.passed, isTrue);
      expect(advice.k, 3);
    });

    test('a review left not fully checked recommends only checked trades', () {
      final advice = recordedPortfolio('portfolio_not_fully_checked').advice!;
      expect(advice.notYetChecked, ['UBL', 'EFERT']);
      final rec = advice.plan.recommendedCandidate!;
      expect(rec.kind, 'balanced');
      expect(rec.pendingTrades.single.ticker, 'UBL');
      expect(rec.trades.map((t) => t.ticker), isNot(contains('UBL')));
    });

    test('a failed review keeps its advice', () {
      final reply = recordedPortfolio('portfolio_failed');
      expect(reply.job!.isFailed, isTrue);
      expect(reply.job!.errorKind, 'quota_exhausted');
      expect(reply.advice!.explanationSource, 'template');
    });

    test('422 keeps the backend\'s message', () async {
      final f = await _failureOf(_api((_) async => _recorded('portfolio_bad_input')).advisePortfolio(_reviewRequest()));
      expect(f.kind, MizanFailureKind.badRequest);
      expect(f.explanation, contains('holdings'));
      expect(f.statusCode, 422);
    });

    test('"Check these too" posts to the review\'s check route and reads the new job', () async {
      late http.Request sent;
      final reply = await _api((req) async {
        sent = req;
        return _recorded('portfolio_check_started');
      }).checkPortfolio('af0fba67e6df49a0b277186cd5bbdf2d');
      expect(sent.method, 'POST');
      expect(sent.url.toString(), 'http://localhost:8001/advise/portfolio/af0fba67e6df49a0b277186cd5bbdf2d/check');
      expect(jsonDecode(sent.body), <String, Object?>{});
      expect(reply.job!.kind, 'portfolio_check');
      expect(reply.job!.status, 'queued');
      final done = recordedPortfolio('portfolio_check_finished');
      expect(done.advice!.notYetChecked, isEmpty);
      expect(done.advice!.checks, 1);
      expect(done.advice!.plan.recommendedCandidate!.pendingTrades, isEmpty);
    });

    test('409 on a check says there is nothing to check now; 404 says the job is gone', () async {
      final f = await _failureOf(
          _api((_) async => _json({'detail': 'nothing left to check'}, 409)).checkPortfolio('x'));
      expect(f.title, 'Nothing to check now');
      expect(f.detail, 'nothing left to check');
      final g = await _failureOf(_api((_) async => _json({'detail': "no advice job 'x'"}, 404)).checkPortfolio('x'));
      expect(g.kind, MizanFailureKind.adviceJobMissing);
      expect(g.explanation, contains('Run the review again'));
    });
  });

  test('demo mode sends nothing', () async {
    const api = DemoMizanApi();
    for (final call in <Future<Object?> Function()>[
      () => api.adviseStock(_stockRequest()),
      () => api.stockAdviceJob('x'),
      () => api.advisePortfolio(_reviewRequest()),
      () => api.portfolioAdviceJob('x'),
      () => api.checkPortfolio('x'),
    ]) {
      expect((await _failureOf(call())).kind, MizanFailureKind.notConfigured);
    }
  });
}
