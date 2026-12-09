import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/models/profile.dart';
import 'package:portfolio_app/services/mizan_api.dart';

import 'support/fake_mizan_api.dart';

/// The starter-portfolio calls (plan F1) against replies recorded from the
/// real debate service (`test/fixtures/advisor/`, fake model, synthetic
/// snapshot): request shape, where it goes, every field the preview reads,
/// and each error mapped to a readable failure.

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

Future<MizanApiFailure> _failureOf(Future<Object?> f) async {
  try {
    await f;
  } on MizanApiFailure catch (e) {
    return e;
  }
  fail('expected a MizanApiFailure');
}

/// The request the recorded `starter_started` case sent.
StarterRequest _recordedRequest() => StarterRequest(
      amountPkr: 1000000,
      risk: RiskProfile.balanced,
      goal: InvestGoal.growth,
      horizon: InvestHorizon.oneToThree,
      experience: InvestExperience.beginner,
    );

void main() {
  group('StarterRequest', () {
    test('sends the documented fields, with the app risk names', () {
      final r = StarterRequest(
        amountPkr: 500000,
        risk: RiskProfile.growth,
        goal: InvestGoal.income,
        horizon: InvestHorizon.threePlus,
        experience: InvestExperience.expert,
        monthlyTopup: 20000,
        backend: 'codex',
      );
      expect(r.toJson(), {
        'amount_pkr': 500000.0,
        'risk_level': 'Growth',
        'goal': 'income',
        'horizon': '3y_plus',
        'experience': 'expert',
        'monthly_topup': 20000.0,
        'backend': 'codex',
      });
    });

    test('matches the recorded request apart from the goal the app never sends (balanced)', () {
      final recorded = Map<String, Object?>.from(recordedAdvisorFile('starter_started')['request']! as Map);
      final sent = _recordedRequest().toJson();
      expect(sent['amount_pkr'], recorded['amount_pkr']);
      expect(sent['risk_level'], recorded['risk_level']);
      expect(sent['horizon'], recorded['horizon']);
      expect(sent['experience'], recorded['experience']);
      expect(sent.keys.toSet().difference({'amount_pkr', 'risk_level', 'goal', 'horizon', 'experience'}), isEmpty);
    });

    test('every app risk level has a name the backend accepts', () {
      expect(RiskProfile.values.map(starterRiskName), ['Conservative', 'Balanced', 'Growth']);
    });

    test('says what is wrong before anything is sent', () {
      final r = StarterRequest(
        amountPkr: 0,
        risk: RiskProfile.balanced,
        goal: InvestGoal.growth,
        horizon: InvestHorizon.oneToThree,
        experience: InvestExperience.beginner,
      );
      expect(r.problem, contains('more than zero'));
    });

    test('is built from the onboarding answers only when the route has what it needs', () {
      const full = InvestorProfile(
        goal: InvestGoal.preserve,
        horizon: InvestHorizon.underOneYear,
        investableAmount: 250000,
        experience: InvestExperience.intermediate,
      );
      expect(StarterRequest.fromAnswers(RiskProfile.conservative, full)!.toJson()['goal'], 'preserve');
      expect(StarterRequest.fromAnswers(RiskProfile.conservative, const InvestorProfile(goal: InvestGoal.growth)), isNull);
    });
  });

  group('POST /advise/starter', () {
    test('goes to the debate service and reads the code answer and its running job', () async {
      late http.Request sent;
      final api = _api((req) async {
        sent = req;
        return _recorded('starter_started');
      });
      final reply = await api.adviseStarter(_recordedRequest());
      expect(sent.method, 'POST');
      expect(sent.url.toString(), 'http://localhost:8001/advise/starter');
      expect(jsonDecode(sent.body)['risk_level'], 'Balanced');

      expect(reply.job.status, 'running');
      expect(reply.job.finished, isFalse);
      expect(reply.job.progress, contains('round 1'));
      expect(reply.job.step, 1);
      expect(reply.job.total, 8);
      expect(reply.warning, contains('This is AI'));
      final advice = reply.advice!;
      expect(advice.stage, 'code');
      expect(advice.isFinal, isFalse);
      expect(advice.explanation, isNull);
      expect(advice.plan.picks, hasLength(8));
      expect(advice.plan.picks.first.ticker, 'PPL');
    });

    test('a pick carries lots, lot size, a dated and sourced price, weight and fees', () {
      final plan = recordedStarter('starter_finished').advice!.plan;
      final efert = plan.picks.firstWhere((p) => p.ticker == 'EFERT');
      expect(efert.name, 'Engro Fertilizers Limited');
      expect(efert.lots, 115);
      expect(efert.lotSize, 1);
      expect(efert.lotSizeAssumed, isTrue);
      expect(efert.quantity, 115);
      expect(efert.pricePkr, 1195.24);
      expect(efert.priceDate, '2026-12-08');
      expect(efert.priceSource, 'mizan:advisor price items');
      expect(efert.valuePkr, 137452.6);
      expect(efert.costPkr, 137744.69);
      expect(efert.fees.totalPkr, 292.09);
      expect(efert.fees.note, contains('TO CONFIRM'));
      expect(efert.weight, closeTo(0.137, 0.001));
      expect(efert.why, contains('fit score'));
      expect(efert.scorecardId, 'EFERT-SCORE-2026-12-08');
      expect(efert.evidenceDepth, 'titles_only');
      expect(efert.debated, isTrue);
      expect(efert.debate!.direction, 'up');
      expect(efert.debate!.composite, 0.6);

      final ogdc = plan.picks.firstWhere((p) => p.ticker == 'OGDC');
      expect(ogdc.debated, isFalse);
      expect(ogdc.debate, isNull);
    });

    test('the plan carries cash, band, range, chance of loss, not-scored families and variants', () {
      final advice = recordedStarter('starter_finished').advice!;
      final plan = advice.plan;
      expect(plan.asOf, '2026-12-08');
      expect(plan.riskLevel, 'moderate');
      expect(plan.recommended, isTrue);
      expect(plan.investedPkr, 896543.0);
      expect(plan.totalFeesPkr, 1905.15);
      expect(plan.cashLeftPkr, 101551.85);
      expect(plan.cash.reservePkr, 100000.0);
      expect(plan.cash.lotRoundingPkr, 1551.85);
      expect(plan.cash.unallocatedByCapsPkr, 0);
      expect(plan.risk!.bandLabel, 'below');
      expect(plan.risk!.bandText, 'Below your risk');
      expect(plan.risk!.volatilityPct, 14.22);
      expect(plan.risk!.volLow, 17.5);
      expect(plan.outcomes!.p10Pct, 3.25);
      expect(plan.outcomes!.p90Pct, 53.69);
      expect(plan.outcomes!.shareLoss, 0.067);
      expect(plan.notScored.map((n) => n.family), containsAll(['beta', 'income', 'shariah']));
      expect(plan.scoredNotDebated.map((s) => s.ticker), ['KEL', 'PAEL']);
      expect(plan.tranches, hasLength(3));
      expect(plan.safer!.riskLevel, 'conservative');
      expect(plan.riskier!.riskLevel, 'aggressive');
      expect(plan.safer!.risk!.bandLabel, 'fits');
      expect(plan.riskier!.picks, hasLength(10));
      expect(plan.safer!.variants, isEmpty);
      expect(plan.somePicksWillLose, contains('Some picks will lose money'));
      expect(plan.aiWarning, contains('This is AI'));
    });

    test('the final advice says which picks were debated, swapped or left out, and who wrote the explanation', () {
      final advice = recordedStarter('starter_finished').advice!;
      expect(advice.stage, 'final');
      expect(advice.debatedPicks, ['EFERT', 'LUCK', 'FFC']);
      expect(advice.notDebatedPicks.map((p) => p.ticker), contains('OGDC'));
      expect(advice.notDebatedPicks.first.reason, contains('cap of 3 new debate'));
      expect(advice.swaps.single.ticker, 'PPL');
      expect(advice.swaps.single.replacedBy, 'HUBC');
      expect(advice.swaps.single.reason, contains('down'));
      expect(advice.leftPlan.single.ticker, 'MCB');
      expect(advice.newDebates, 3);
      expect(advice.storedDebates, 1);
      expect(advice.maxNewDebates, 3);
      expect(advice.debateNote, contains('5 trading days'));
      expect(advice.explanationSource, 'model');
      expect(advice.explanation, contains('Some picks will lose money'));
      expect(advice.explanationDetail.checkPassed, isTrue);
      expect(advice.explanationDetail.citedIds, ['EFERT-SCORE-2026-12-08']);
      expect(advice.debateFor('FFC')!.source, 'new');
    });

    test('a template explanation says why the model text was refused', () {
      final advice = recordedStarter('starter_template_fallback').advice!;
      expect(advice.explanationSource, 'template');
      expect(advice.explanationDetail.modelProblems.single, contains('37.5'));
      expect(advice.explanationDetail.note, contains('Template explanation'));
      expect(advice.plan.notes.single, contains('stays in cash'));
    });

    test('a failed job keeps its advice and says why it stopped', () {
      final reply = recordedStarter('starter_failed');
      expect(reply.job.isFailed, isTrue);
      expect(reply.job.finished, isTrue);
      expect(reply.job.errorKind, 'quota_exhausted');
      expect(reply.job.error, contains('daily quota'));
      expect(reply.job.resetsAt, '2026-12-10T00:00:00+00:00');
      expect(reply.advice!.modelNote, contains('stopped'));
      expect(reply.advice!.plan.picks.every((p) => !p.debated), isTrue);
    });

    test('422 keeps the backend\'s message', () async {
      final api = _api((_) async => _recorded('starter_bad_input'));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.badRequest);
      expect(f.statusCode, 422);
      expect(f.detail, contains("unknown risk level 'reckless'"));
      expect(f.title, 'Request not accepted');
    });

    test('an as_of after the data is a readable 422', () async {
      final api = _api((_) async => _recorded('starter_as_of_after_data'));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.badRequest);
      expect(f.detail, contains('nothing is fetched to fill the gap'));
    });

    test('503 says prices or evidence are not usable', () async {
      final api = _api((_) async => _json({'detail': 'no prices in the snapshot'}, 503));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.modelUnavailable);
      expect(f.title, 'Prices or evidence not available');
      expect(f.detail, 'no prices in the snapshot');
    });

    test('a service with no advice route says so', () async {
      final api = _api((_) async => _json({'detail': 'Not Found'}, 404));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.debateServiceMissing);
      expect(f.explanation, contains('POST /advise/starter'));
    });

    test('a stopped service is "not reachable"', () async {
      final api = _api((_) async => throw http.ClientException('Connection refused'));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.unreachable);
      expect(f.explanation, contains('localhost:8001'));
    });

    test('a reply without the AI warning is not shown', () async {
      final body = Map<String, Object?>.from(recordedAdvisorFile('starter_started')['body']! as Map)..remove('warning');
      final api = _api((_) async => _json(body, 200));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.badResponse);
      expect(f.detail, contains('warning'));
    });

    test('a pick without its price date is refused, naming the field', () async {
      final body = jsonDecode(jsonEncode(recordedAdvisorFile('starter_started')['body'])) as Map<String, dynamic>;
      (body['advice']['plan']['picks'] as List).first.remove('price_date');
      final api = _api((_) async => _json(body, 200));
      final f = await _failureOf(api.adviseStarter(_recordedRequest()));
      expect(f.kind, MizanFailureKind.badResponse);
      expect(f.detail, contains('advice.plan.picks[0].price_date'));
    });
  });

  group('GET /advise/jobs/{id}', () {
    test('reads the finished job from the debate service', () async {
      late Uri url;
      final api = _api((req) async {
        url = req.url;
        return _recorded('starter_finished');
      });
      final reply = await api.adviceJob('c51d199ddc244480b7207501c4fac40d');
      expect(url.toString(), 'http://localhost:8001/advise/jobs/c51d199ddc244480b7207501c4fac40d');
      expect(reply.job.isDone, isTrue);
      expect(reply.advice!.isFinal, isTrue);
      expect(reply.raw['job'], isA<Map>());
    });

    test('an unknown job says the service no longer has it', () async {
      final api = _api((_) async => _recorded('starter_unknown_job'));
      final f = await _failureOf(api.adviceJob('nope'));
      expect(f.kind, MizanFailureKind.adviceJobMissing);
      expect(f.title, 'The advice job is gone');
      expect(f.detail, contains('kept in memory'));
    });
  });

  group('GET /tickers/{t}/prices', () {
    test('asks the debate service from a start day and reads the newest close', () async {
      late Uri url;
      final api = _api((req) async {
        url = req.url;
        return _json({
          'ticker': 'OGDC',
          'source': 'psxdata',
          'source_url': null,
          'snapshot': 'demo-v5',
          'note': 'unadjusted',
          'corporate_actions': [],
          'rows': [
            {'date': '2026-12-05', 'open': 1, 'high': 1, 'low': 1, 'close': 520.0, 'volume': 10, 'is_anomaly': false},
            {'date': '2026-12-08', 'open': 1, 'high': 1, 'low': 1, 'close': 524.23, 'volume': 10, 'is_anomaly': false},
          ],
        }, 200);
      });
      final p = await api.prices(' ogdc ', start: DateTime(2026, 10, 25));
      expect(url.toString(), 'http://localhost:8001/tickers/OGDC/prices?start=2026-10-25');
      expect(p.source, 'psxdata');
      expect(p.snapshot, 'demo-v5');
      expect(p.latest!.date, '2026-12-08');
      expect(p.latest!.close, 524.23);
    });

    test('no rows means no latest close', () {
      final p = TickerPrices.fromJson({'ticker': 'OGDC', 'source': 'psxdata', 'rows': []});
      expect(p.latest, isNull);
    });
  });

  test('demo mode sends nothing', () async {
    const api = DemoMizanApi();
    expect((await _failureOf(api.adviseStarter(_recordedRequest()))).kind, MizanFailureKind.notConfigured);
    expect((await _failureOf(api.adviceJob('x'))).kind, MizanFailureKind.notConfigured);
    expect((await _failureOf(api.prices('OGDC'))).kind, MizanFailureKind.notConfigured);
  });
}
