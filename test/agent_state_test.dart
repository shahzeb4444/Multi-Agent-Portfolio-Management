import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';

import 'support/fake_mizan_api.dart';

/// AppState's live agent session (plan step 9) on the fake backend.

final _q = AskRequest(ticker: 'SYS', asOf: DateTime(2026, 10, 15), question: 'Is revenue growing?');

void main() {
  var now = DateTime(2026, 10, 16, 9, 30);
  DateTime clock() => now;

  setUp(() => now = DateTime(2026, 10, 16, 9, 30));

  group('without MIZAN_API_URL (default)', () {
    test('no live agents; an ask fails visibly without touching the network', () async {
      final s = AppState();
      expect(s.hasLiveAgents, isFalse);
      expect(s.agentApiUrl, isNull);
      expect(s.askStatus, AskStatus.idle);
      await s.ask(_q);
      expect(s.askStatus, AskStatus.failed);
      expect(s.askFailure!.kind, MizanFailureKind.notConfigured);
    });

    test('the ticker list is the demo list', () async {
      final s = AppState();
      await s.loadAgentTickers();
      expect(s.agentTickersState, LookupState.ready);
      expect(s.agentTickers.map((t) => t.symbol), contains('SYS'));
    });

    test('the portfolio is still the demo one', () {
      final s = AppState(agentApi: FakeMizanApi());
      expect(s.isDemoMode, isTrue);
      expect(s.holdings, isNotEmpty);
    });
  });

  group('ask', () {
    test('success: running, then answered, dated by the real clock', () async {
      final api = FakeMizanApi()..hold = Completer<void>();
      final s = AppState(agentApi: api, clock: clock);
      expect(s.hasLiveAgents, isTrue);
      expect(s.agentToday, DateTime(2026, 10, 16));

      final pending = s.ask(_q);
      expect(s.askStatus, AskStatus.running);
      expect(s.isAsking, isTrue);
      expect(s.askRequest, same(_q));
      expect(s.askStartedAt, DateTime(2026, 10, 16, 9, 30));
      expect(s.askResult, isNull);

      now = DateTime(2026, 10, 16, 9, 30, 38);
      api.hold!.complete();
      await pending;

      expect(api.asks.single.toJson(), _q.toJson());
      expect(s.askStatus, AskStatus.answered);
      expect(s.askResult!.claims, hasLength(2));
      expect(s.askFailure, isNull);
      expect(s.askFinishedAt, DateTime(2026, 10, 16, 9, 30, 38));
    });

    test('insufficient evidence is an answer, not a failure', () async {
      final api = FakeMizanApi(onAsk: (r) async => insufficientAskResult(asOf: '2026-09-01'));
      final s = AppState(agentApi: api, clock: clock);
      await s.ask(AskRequest(ticker: 'SYS', asOf: DateTime(2026, 9, 1), question: 'q'));
      expect(s.askStatus, AskStatus.answered);
      expect(s.askResult!.insufficientEvidence, isTrue);
    });

    final failures = <String, MizanApiFailure>{
      '404 unknown ticker': MizanApiFailure.fromStatus(404, 'Unknown ticker: ZZZZ'),
      '502 answer rejected': MizanApiFailure.fromStatus(502, 'citation E9 not in evidence'),
      '503 model not running': MizanApiFailure.fromStatus(503, 'Ollama not reachable'),
      'timeout': MizanApiFailure.timeout(const Duration(seconds: 120)),
      'no network': MizanApiFailure.unreachable(Uri.parse('http://localhost:8000'), 'Connection refused'),
    };
    for (final MapEntry(key: name, value: failure) in failures.entries) {
      test('$name: failed, with the failure kept for the page', () async {
        final s = AppState(agentApi: FakeMizanApi(failure: failure), clock: clock);
        await s.ask(_q);
        expect(s.askStatus, AskStatus.failed);
        expect(s.askFailure, same(failure));
        expect(s.askResult, isNull);
        expect(s.askFinishedAt, isNotNull);
      });
    }

    test('an unexpected exception is still shown, not thrown', () async {
      final api = FakeMizanApi(onAsk: (_) async => throw StateError('bug'));
      final s = AppState(agentApi: api);
      await s.ask(_q);
      expect(s.askStatus, AskStatus.failed);
      expect(s.askFailure!.detail, contains('bug'));
    });

    test('a request with a problem is not sent', () async {
      final api = FakeMizanApi();
      final s = AppState(agentApi: api);
      await s.ask(AskRequest(ticker: 'SYS', asOf: DateTime(2026), question: ' '));
      expect(api.asks, isEmpty);
      expect(s.askStatus, AskStatus.failed);
      expect(s.askFailure!.explanation, contains('question'));
    });

    test('a second ask while one runs is ignored', () async {
      final api = FakeMizanApi()..hold = Completer<void>();
      final s = AppState(agentApi: api);
      final first = s.ask(_q);
      await s.ask(AskRequest(ticker: 'MEBL', asOf: DateTime(2026), question: 'other'));
      expect(api.asks, hasLength(1));
      api.hold!.complete();
      await first;
      expect(s.askResult!.ticker, 'SYS');
    });

    test('cancel stops at once and a late reply is dropped', () async {
      final api = FakeMizanApi(onAsk: (r) async => sampleAskResult())..hold = Completer<void>();
      final s = AppState(agentApi: api, clock: clock);
      final pending = s.ask(_q);
      s.cancelAsk();
      expect(s.askStatus, AskStatus.failed);
      expect(s.askFailure!.kind, MizanFailureKind.cancelled);
      await pending;
      expect(s.askStatus, AskStatus.failed);
      expect(s.askResult, isNull);

      // The next ask runs normally.
      api.hold = null;
      await s.ask(_q);
      expect(s.askStatus, AskStatus.answered);
    });

    test('a reply after cancel from a client that ignores cancel is dropped', () async {
      final gate = Completer<void>();
      final api = FakeMizanApi(onAsk: (r) async {
        await gate.future;
        return sampleAskResult();
      });
      final s = AppState(agentApi: api);
      final pending = s.ask(_q);
      s.cancelAsk();
      gate.complete();
      await pending;
      expect(s.askFailure!.kind, MizanFailureKind.cancelled);
      expect(s.askResult, isNull);
    });

    test('clearAsk goes back to the empty state', () async {
      final s = AppState(agentApi: FakeMizanApi());
      await s.ask(_q);
      s.clearAsk();
      expect(s.askStatus, AskStatus.idle);
      expect(s.askRequest, isNull);
      expect(s.askResult, isNull);
    });

    test('disposing while an ask runs does not throw', () async {
      final api = FakeMizanApi()..hold = Completer<void>();
      final s = AppState(agentApi: api);
      final pending = s.ask(_q);
      s.dispose();
      await pending;
    });

    test('listeners hear the start and the end', () async {
      final api = FakeMizanApi()..hold = Completer<void>();
      final s = AppState(agentApi: api);
      var calls = 0;
      s.addListener(() => calls++);
      final pending = s.ask(_q);
      expect(calls, 1);
      api.hold!.complete();
      await pending;
      expect(calls, 2);
    });
  });

  group('tickers and health', () {
    test('tickers from the backend', () async {
      final s = AppState(agentApi: FakeMizanApi());
      final pending = s.loadAgentTickers();
      expect(s.agentTickersState, LookupState.loading);
      await pending;
      expect(s.agentTickers.map((t) => t.symbol), ['SYS', 'MEBL']);
    });

    test('a failed ticker load keeps the last list and says why', () async {
      final api = FakeMizanApi();
      final s = AppState(agentApi: api);
      await s.loadAgentTickers();
      api.tickersFailure = MizanApiFailure.unreachable(api.baseUrl);
      await s.loadAgentTickers();
      expect(s.agentTickersState, LookupState.error);
      expect(s.agentTickersError!.kind, MizanFailureKind.unreachable);
      expect(s.agentTickers, hasLength(2));
    });

    test('health: reachable, then not', () async {
      final api = FakeMizanApi();
      final s = AppState(agentApi: api, clock: clock);
      await s.checkAgentBackend();
      expect(s.agentHealthState, LookupState.ready);
      expect(s.agentHealth!.status, 'ok');
      expect(s.agentHealthCheckedAt, DateTime(2026, 10, 16, 9, 30));

      api.healthFailure = MizanApiFailure.unreachable(api.baseUrl);
      await s.checkAgentBackend();
      expect(s.agentHealthState, LookupState.error);
      expect(s.agentHealth, isNull);
      expect(s.agentHealthError!.title, 'Backend not reachable');
    });
  });
}
