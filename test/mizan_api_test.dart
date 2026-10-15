import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/services/mizan_api.dart';

/// The real HTTP client against a mocked server: request shape, reply
/// parsing, and every error path mapped to a readable failure.

final _base = Uri.parse('http://localhost:8000');

Map<String, Object?> _okBody({bool insufficient = false}) => {
      'ticker': 'SYS',
      'as_of': '2026-10-15',
      'answer': insufficient ? 'Not enough evidence.' : 'Test answer.',
      'claims': insufficient
          ? []
          : [
              {'text': 'Claim one.', 'evidence_ids': ['E1']},
              {'text': 'Claim two.', 'evidence_ids': ['E1', 'E2']},
            ],
      'evidence': insufficient
          ? []
          : [
              {'id': 'E1', 'ticker': 'SYS', 'source': 'Filing', 'type': 'filing', 'date': '2026-08-20', 'text': 'One.'},
              {'id': 'E2', 'ticker': 'SYS', 'source': 'News', 'type': 'news', 'date': '2026-09-02', 'text': 'Two.'},
            ],
      'cited_ids': insufficient ? [] : ['E1', 'E2'],
      'insufficient_evidence': insufficient,
      'model': 'qwen3:8b',
      'timings_ms': {'retrieval': 85, 'model': 31234.5},
      'tokens_per_second': 12.5,
      'prompt_tokens': 1500,
      'completion_tokens': 220,
      'context': 8192,
      'attempts': 2,
    };

HttpMizanApi _api(MockClientHandler handler, {Duration? askTimeout, Uri? base}) => HttpMizanApi(
      base ?? _base,
      client: MockClient(handler),
      askTimeout: askTimeout ?? const Duration(seconds: 120),
    );

http.Response _json(Object body, int status) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

final _request = AskRequest(ticker: ' sys ', asOf: DateTime(2026, 10, 15, 13, 5), question: ' Why? ');

Future<MizanApiFailure> _failureOf(Future<Object?> f) async {
  try {
    await f;
  } on MizanApiFailure catch (e) {
    return e;
  }
  fail('expected a MizanApiFailure');
}

void main() {
  group('AskRequest', () {
    test('trims, upper-cases the ticker and sends the date only', () {
      expect(_request.toJson(), {'ticker': 'SYS', 'as_of': '2026-10-15', 'question': 'Why?'});
      expect(_request.problem, isNull);
    });

    test('says what is missing', () {
      expect(AskRequest(ticker: ' ', asOf: DateTime(2026), question: 'q').problem, contains('ticker'));
      expect(AskRequest(ticker: 'SYS', asOf: DateTime(2026), question: '  ').problem, contains('question'));
    });

    test('isoDate pads', () => expect(isoDate(DateTime(2026, 9, 1)), '2026-09-01'));
  });

  group('POST /ask', () {
    test('success: sends JSON and parses every field', () async {
      late http.Request sent;
      final api = _api((r) async {
        sent = r;
        return _json(_okBody(), 200);
      });
      final r = await api.ask(_request);

      expect(sent.method, 'POST');
      expect(sent.url.toString(), 'http://localhost:8000/ask');
      expect(sent.headers['content-type'], startsWith('application/json'));
      expect(jsonDecode(sent.body), {'ticker': 'SYS', 'as_of': '2026-10-15', 'question': 'Why?'});

      expect(r.ticker, 'SYS');
      expect(r.asOf, '2026-10-15');
      expect(r.answer, 'Test answer.');
      expect(r.claims, hasLength(2));
      expect(r.claims[1].evidenceIds, ['E1', 'E2']);
      expect(r.evidence.map((e) => e.id), ['E1', 'E2']);
      expect(r.evidenceById('E2')!.source, 'News');
      expect(r.evidenceById('E2')!.dateValue, DateTime(2026, 9, 2));
      expect(r.evidenceById('nope'), isNull);
      expect(r.citedIds, ['E1', 'E2']);
      expect(r.insufficientEvidence, isFalse);
      expect(r.model, 'qwen3:8b');
      expect(r.timings.retrievalMs, 85);
      expect(r.timings.modelMs, 31234.5);
      expect(r.tokensPerSecond, 12.5);
      expect(r.promptTokens, 1500);
      expect(r.completionTokens, 220);
      expect(r.contextSummary, '8192');
      expect(r.attempts, 2);
    });

    test('insufficient evidence parses with no claims', () async {
      final r = await _api((_) async => _json(_okBody(insufficient: true), 200)).ask(_request);
      expect(r.insufficientEvidence, isTrue);
      expect(r.claims, isEmpty);
      expect(r.evidence, isEmpty);
    });

    test('optional fields may be missing', () async {
      final body = _okBody()
        ..remove('timings_ms')
        ..remove('tokens_per_second')
        ..remove('context')
        ..remove('attempts');
      final r = await _api((_) async => _json(body, 200)).ask(_request);
      expect(r.timings.modelMs, isNull);
      expect(r.tokensPerSecond, isNull);
      expect(r.contextSummary, isNull);
      expect(r.attempts, isNull);
    });

    test('a base URL with a path keeps it', () async {
      late Uri url;
      final api = _api((r) async {
        url = r.url;
        return _json(_okBody(), 200);
      }, base: Uri.parse('https://example.test/mizan'));
      await api.ask(_request);
      expect(url.toString(), 'https://example.test/mizan/ask');
    });

    final statuses = {
      404: (MizanFailureKind.unknownTicker, 'Unknown ticker', 'Unknown ticker: ZZZZ'),
      502: (MizanFailureKind.answerRejected, 'Answer rejected', 'Model output cited E9, not in evidence'),
      503: (MizanFailureKind.modelUnavailable, 'Model not running', 'Ollama is not reachable'),
      500: (MizanFailureKind.server, 'Backend error (HTTP 500)', 'boom'),
    };
    for (final MapEntry(key: status, value: (kind, title, detail)) in statuses.entries) {
      test('$status maps to ${kind.name} and keeps the detail text', () async {
        final f = await _failureOf(_api((_) async => _json({'detail': detail}, status)).ask(_request));
        expect(f.kind, kind);
        expect(f.statusCode, status);
        expect(f.title, title);
        expect(f.detail, detail);
        expect(f.message, contains(detail));
      });
    }

    test('422 with a FastAPI validation list is one readable line', () async {
      final f = await _failureOf(_api((_) async => _json({
            'detail': [
              {'loc': ['body', 'as_of'], 'msg': 'Input should be a valid date', 'type': 'date_parsing'},
              {'loc': ['body', 'question'], 'msg': 'Field required', 'type': 'missing'},
            ]
          }, 422)).ask(_request));
      expect(f.kind, MizanFailureKind.badRequest);
      expect(f.detail, 'as_of: Input should be a valid date; question: Field required');
    });

    test('an error with a non-JSON body still shows the text', () async {
      final f = await _failureOf(_api((_) async => http.Response('Bad Gateway', 502)).ask(_request));
      expect(f.kind, MizanFailureKind.answerRejected);
      expect(f.detail, 'Bad Gateway');
    });

    test('no network / backend stopped maps to unreachable', () async {
      final f = await _failureOf(_api((r) async => throw http.ClientException('Connection refused', r.url))
          .ask(_request));
      expect(f.kind, MizanFailureKind.unreachable);
      expect(f.title, 'Backend not reachable');
      expect(f.message, contains('http://localhost:8000'));
      expect(f.detail, 'Connection refused');
    });

    test('no reply within the timeout maps to timeout', () async {
      final never = Completer<http.Response>();
      final f = await _failureOf(
          _api((_) => never.future, askTimeout: const Duration(milliseconds: 30)).ask(_request));
      expect(f.kind, MizanFailureKind.timeout);
      expect(f.title, contains('seconds'));
    });

    test('the default ask timeout is 120 seconds', () {
      expect(HttpMizanApi(_base).askTimeout, const Duration(seconds: 120));
    });

    test('cancel stops a pending ask', () async {
      final never = Completer<http.Response>();
      final cancel = Completer<void>();
      final pending = _failureOf(_api((_) => never.future).ask(_request, cancel: cancel.future));
      cancel.complete();
      expect((await pending).kind, MizanFailureKind.cancelled);
    });

    test('a 200 missing a required field is a bad response naming it', () async {
      final f = await _failureOf(_api((_) async => _json(_okBody()..remove('cited_ids'), 200)).ask(_request));
      expect(f.kind, MizanFailureKind.badResponse);
      expect(f.detail, contains('cited_ids'));

      final noIds = _okBody();
      (noIds['claims'] as List).add({'text': 'No ids.'});
      final g = await _failureOf(_api((_) async => _json(noIds, 200)).ask(_request));
      expect(g.detail, contains('claims[2].evidence_ids'));
    });

    test('a 200 that is not JSON is a bad response', () async {
      final f = await _failureOf(_api((_) async => http.Response('<html>', 200)).ask(_request));
      expect(f.kind, MizanFailureKind.badResponse);
    });
  });

  group('GET /tickers', () {
    Future<List<AgentTicker>> read(Object body) =>
        _api((r) async => r.url.path == '/tickers' ? _json(body, 200) : _json({}, 404)).tickers();

    test('a list of objects with names', () async {
      final t = await read([
        {'ticker': 'sys', 'name': 'Systems Ltd'},
        {'symbol': 'MEBL', 'company': 'Meezan Bank'},
      ]);
      expect(t.map((x) => x.symbol), ['SYS', 'MEBL']);
      expect(t.map((x) => x.name), ['Systems Ltd', 'Meezan Bank']);
    });

    test('wrapped in "tickers", a map, or plain strings', () async {
      expect((await read({'tickers': ['SYS']})).single.symbol, 'SYS');
      expect((await read({'SYS': 'Systems Ltd'})).single.name, 'Systems Ltd');
      expect((await read(['SYS', 'LUCK'])).length, 2);
    });

    test('an unreadable shape is a bad response', () async {
      final f = await _failureOf(read(42));
      expect(f.kind, MizanFailureKind.badResponse);
    });

    test('backend down is unreachable', () async {
      final f = await _failureOf(_api((r) async => throw http.ClientException('XMLHttpRequest error', r.url))
          .tickers());
      expect(f.kind, MizanFailureKind.unreachable);
    });
  });

  group('GET /health', () {
    test('reads a status field when there is one', () async {
      final h = await _api((_) async => _json({'status': 'ok'}, 200)).health();
      expect(h.status, 'ok');
    });

    test('503 is model not running', () async {
      final f = await _failureOf(_api((_) async => _json({'detail': 'model down'}, 503)).health());
      expect(f.kind, MizanFailureKind.modelUnavailable);
    });
  });

  group('DemoMizanApi', () {
    test('is offline: not live, asks refuse, tickers are the demo equities', () async {
      const api = DemoMizanApi();
      expect(api.isLive, isFalse);
      expect(api.baseUrl, isNull);
      final f = await _failureOf(api.ask(_request));
      expect(f.kind, MizanFailureKind.notConfigured);
      final t = await api.tickers();
      expect(t.map((x) => x.symbol), containsAll(['MEBL', 'LUCK', 'SYS']));
      expect(t.firstWhere((x) => x.symbol == 'SYS').name, 'Systems Ltd');
    });
  });
}
