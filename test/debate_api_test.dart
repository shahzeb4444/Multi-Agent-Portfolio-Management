import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/core/config.dart';
import 'package:portfolio_app/services/mizan_api.dart';

import 'support/fake_mizan_api.dart';

/// The debate calls (D14) against recorded replies of the real debate
/// service (FaithfulTrader API in the backend repo, fake model, synthetic
/// Mizan snapshot): request shape, where it is sent, every field the view
/// reads, and every error mapped to a readable failure.

final _base = Uri.parse('http://localhost:8000');
final _debateBase = Uri.parse('http://localhost:8001');

HttpMizanApi _api(MockClientHandler handler, {Uri? debateUrl, Duration? debateTimeout}) => HttpMizanApi(
  _base,
  debateUrl: debateUrl ?? _debateBase,
  client: MockClient(handler),
  debateTimeout: debateTimeout ?? const Duration(minutes: 10),
);

http.Response _json(Object? body, int status) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// Serves a recorded file with its recorded status.
http.Response _recorded(String name) {
  final rec = recordedFile(name);
  return _json(rec['body'], rec['status']! as int);
}

final _request = DebateRequest(ticker: ' ogdc ', asOf: DateTime(2026, 10, 9, 15), horizonDays: 2, level: 'L0');

Future<MizanApiFailure> _failureOf(Future<Object?> f) async {
  try {
    await f;
  } on MizanApiFailure catch (e) {
    return e;
  }
  fail('expected a MizanApiFailure');
}

void main() {
  group('DebateRequest', () {
    test('sends the recorded request shape', () {
      final recorded = recordedFile('debate_ok')['request'];
      expect(_request.toJson(), recorded);
      expect(_request.problem, isNull);
    });

    test('as_of and the question are left out when empty', () {
      final r = DebateRequest(ticker: 'OGDC', horizonDays: 5, question: '  ');
      expect(r.toJson(), {'ticker': 'OGDC', 'horizon_days': 5, 'faithful': true, 'level': 'L1'});
    });

    test('says what is wrong before anything is sent', () {
      expect(DebateRequest(ticker: ' ', horizonDays: 2).problem, contains('ticker'));
      expect(DebateRequest(ticker: 'OGDC', horizonDays: 3).problem, contains('1, 2 or 5'));
      expect(DebateRequest(ticker: 'OGDC', horizonDays: 2, level: 'L9').problem, contains('L0, L1 or L2'));
      expect(DebateRequest(ticker: 'OGDC', horizonDays: 2, question: 'x' * 501).problem, contains('500'));
    });
  });

  group('recorded runs parse', () {
    test('ok: both sides, the judge, both predictions and the report', () {
      final r = recordedDebate('ok');
      final run = r.run;
      expect(r.warning, startsWith('This is AI. It can be wrong'));
      expect(r.note, contains('some picks will lose'));
      expect(run.ok, isTrue);
      expect(run.ticker, 'OGDC');
      expect(run.asOf, '2026-10-09');
      expect(run.horizonDays, 2);
      expect(run.snapshot, 'mizan:shared');
      expect(run.contextIds, hasLength(8));
      expect(run.bull!.claims.map((c) => c.id), ['B1', 'B2']);
      expect(run.bear!.claims.map((c) => c.id), ['R1', 'R2']);
      expect(run.bull!.claims.first.evidenceIds, ['OGDC-IND-2026-10-09']);
      expect(run.bull!.claims.first.kind, 'quant');
      expect(run.allClaims, hasLength(4));
      expect(run.judge!.direction, 'up');
      expect(run.judge!.claimVerdicts, hasLength(4));
      expect(run.judge!.verdictFor('R2')!.verdict, 'partly');
      expect(run.judge!.verdictFor('nope'), isNull);
      expect(run.plainPrediction!.label, 'Up');
      expect(run.finalPrediction!.label, 'Up');

      final f = run.faithfulness!;
      expect(f.level, 'L0');
      expect(f.checks.keys, unorderedEquals(['grounding', 'alignment', 'decision']));
      expect(f.check('flip'), isNull); // L2 only
      expect(f.check('grounding')!.score, 0.8);
      expect(f.check('grounding')!.definition, isNotEmpty);
      expect(f.check('grounding')!.issues.where((i) => i.isFail), hasLength(1));
      expect(f.composite, 0.8);
      expect(f.weakest, 'grounding');
      expect(f.contested, isFalse);
    });

    test('contested: plain down, re-checked up, final hold, both kept', () {
      final run = recordedDebate('contested').run;
      final f = run.faithfulness!;
      expect(f.contested, isTrue);
      expect(f.contestedPolicy, 'hold');
      expect(f.contestedReason, contains('disagree'));
      expect(f.plainPrediction.label, 'Down');
      expect(f.retriedPrediction!.label, 'Up');
      expect(f.finalPrediction.label, 'Hold');
      expect(f.retryUsed, isTrue);
      expect(f.retryRole, 'judge');
      expect(f.retryOutcome, 'improved');
      expect(f.actions.single, contains('CONTESTED_POLICY=hold'));
      expect(f.changedPrediction, isTrue);
    });

    test('abstain: the judge holds and the final prediction is a hold', () {
      final run = recordedDebate('abstain').run;
      expect(run.judge!.abstain, isTrue);
      expect(run.plainPrediction!.abstained, isTrue);
      expect(run.finalPrediction!.label, 'Hold');
      expect(run.faithfulness!.contested, isFalse);
    });

    test('the stored report parses', () {
      final r = FaithfulnessResult.fromJson(recordedBody('faithfulness_ok'));
      expect(r.runId, recordedDebate('ok').run.runId);
      expect(r.report.composite, 0.8);
      expect(r.warning, startsWith('This is AI.'));
    });

    test('a reply that breaks the contract names the field', () {
      final body = recordedBody('debate_ok')! as Map<String, Object?>;
      final run = Map<String, Object?>.from(body['run']! as Map)..remove('ticker');
      expect(
        () => DebateResult.fromJson({...body, 'run': run}),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('run.ticker'))),
      );
      expect(
        () => DebateResult.fromJson({'run': body['run']}),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('warning'))),
      );
    });
  });

  group('POST /debate', () {
    test('goes to the debate service with the request as JSON', () async {
      late http.Request sent;
      final api = _api((r) async {
        sent = r;
        return _recorded('debate_ok');
      });
      final r = await api.debate(_request);
      expect(sent.method, 'POST');
      expect(sent.url.toString(), 'http://localhost:8001/debate');
      expect(jsonDecode(sent.body), recordedFile('debate_ok')['request']);
      expect(r.run.faithfulness!.composite, 0.8);
      expect(api.debateUrl, _debateBase);
    });

    test('without a debate URL it goes to the main backend', () async {
      late Uri url;
      final api = HttpMizanApi(
        _base,
        client: MockClient((r) async {
          url = r.url;
          return _recorded('debate_ok');
        }),
      );
      await api.debate(_request);
      expect(url.toString(), 'http://localhost:8000/debate');
    });

    final cases = {
      'debate_unknown_ticker': (MizanFailureKind.unknownTicker, 'Unknown ticker', 'not in the configured universe'),
      'debate_bad_horizon': (
        MizanFailureKind.badRequest,
        'Debate not accepted',
        'horizon_days: Input should be 1, 2 or 5',
      ),
      'debate_invalid_output': (
        MizanFailureKind.answerRejected,
        'Debate output rejected',
        'does not match AgentArgument',
      ),
      'debate_no_model': (MizanFailureKind.modelUnavailable, 'Model or data not available', 'LLM_PROVIDER'),
    };
    for (final MapEntry(key: file, value: (kind, title, detail)) in cases.entries) {
      test('recorded $file maps to ${kind.name}', () async {
        final f = await _failureOf(_api((_) async => _recorded(file)).debate(_request));
        expect(f.kind, kind);
        expect(f.title, title);
        expect(f.detail, contains(detail));
        expect(f.statusCode, recordedFile(file)['status']);
      });
    }

    test('a URL with no debate route says to start the debate service', () async {
      final f = await _failureOf(_api((_) async => _json({'detail': 'Not Found'}, 404)).debate(_request));
      expect(f.kind, MizanFailureKind.debateServiceMissing);
      expect(f.explanation, contains('MIZAN_DEBATE_URL'));
      expect(f.explanation, contains('http://localhost:8001'));
    });

    test('service stopped maps to unreachable at the debate URL', () async {
      final f = await _failureOf(
        _api((r) async => throw http.ClientException('Connection refused', r.url)).debate(_request),
      );
      expect(f.kind, MizanFailureKind.unreachable);
      expect(f.explanation, contains('http://localhost:8001'));
    });

    test('a slow service times out', () async {
      final f = await _failureOf(
        _api(
          (_) => Completer<http.Response>().future,
          debateTimeout: const Duration(milliseconds: 20),
        ).debate(_request),
      );
      expect(f.kind, MizanFailureKind.timeout);
    });

    test('cancel stops it', () async {
      final cancel = Completer<void>();
      final pending = _api((_) => Completer<http.Response>().future).debate(_request, cancel: cancel.future);
      cancel.complete();
      expect((await _failureOf(pending)).kind, MizanFailureKind.cancelled);
    });

    test('a 200 that is not a debate is a bad response', () async {
      final f = await _failureOf(_api((_) async => _json({'answer': 'x'}, 200)).debate(_request));
      expect(f.kind, MizanFailureKind.badResponse);
    });
  });

  group('GET /debate/{id}/faithfulness', () {
    test('fetches the stored report from the debate service', () async {
      late Uri url;
      final api = _api((r) async {
        url = r.url;
        return _recorded('faithfulness_ok');
      });
      final r = await api.faithfulness('abc 1');
      expect(url.toString(), 'http://localhost:8001/debate/abc%201/faithfulness');
      expect(r.report.level, 'L0');
    });

    test('an unknown run says there is no report', () async {
      final f = await _failureOf(_api((_) async => _json({'detail': "no debate run 'x'"}, 404)).faithfulness('x'));
      expect(f.kind, MizanFailureKind.reportMissing);
      expect(f.title, 'No faithfulness report');
    });
  });

  group('no backend configured', () {
    test('the demo client sends nothing and says so', () async {
      const api = DemoMizanApi();
      expect(api.debateUrl, isNull);
      expect((await _failureOf(api.debate(_request))).kind, MizanFailureKind.notConfigured);
      expect((await _failureOf(api.faithfulness('x'))).kind, MizanFailureKind.notConfigured);
    });

    test('MIZAN_DEBATE_URL alone does not make the app live', () {
      expect(const AppConfig(mizanDebateUrl: 'http://localhost:8001').debateApiBase, isNull);
      expect(const AppConfig(mizanDebateUrl: 'http://localhost:8001').hasAgentApi, isFalse);
      expect(AppConfig.fromEnvironment.debateApiBase, isNull);
    });

    test('the debate URL falls back to MIZAN_API_URL', () {
      expect(const AppConfig(mizanApiUrl: 'http://localhost:8000/').debateApiBase.toString(), 'http://localhost:8000');
      expect(
        const AppConfig(
          mizanApiUrl: 'http://localhost:8000',
          mizanDebateUrl: ' http://localhost:8001/ ',
        ).debateApiBase.toString(),
        'http://localhost:8001',
      );
      expect(
        const AppConfig(mizanApiUrl: 'http://localhost:8000', mizanDebateUrl: 'not a url').debateApiBase.toString(),
        'http://localhost:8000',
      );
    });
  });
}
