import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:portfolio_app/services/mizan_api.dart';

/// An in-memory agent backend for tests. By default every ask answers with
/// [sampleAskResult]; set [failure] to make asks fail, [onAsk] to answer
/// per request, or [hold] to keep an ask pending until it is completed (or
/// the ask is cancelled).
class FakeMizanApi implements MizanApi {
  FakeMizanApi({
    this.failure,
    this.onAsk,
    List<AgentTicker>? tickerList,
    this.tickersFailure,
    this.healthFailure,
    this.debateFailure,
    this.onDebate,
    this.reportFailure,
  }) : tickerList = tickerList ?? sampleTickers;

  /// Debates fail with this when set.
  MizanApiFailure? debateFailure;

  /// Answers each debate; by default the recorded `debate_ok.json`.
  Future<DebateResult> Function(DebateRequest request)? onDebate;
  MizanApiFailure? reportFailure;

  /// When set, debates wait for it before answering.
  Completer<void>? holdDebate;
  final List<DebateRequest> debates = [];
  final List<String> reportCalls = [];

  MizanApiFailure? failure;
  Future<AskResult> Function(AskRequest request)? onAsk;
  List<AgentTicker> tickerList;
  MizanApiFailure? tickersFailure;
  MizanApiFailure? healthFailure;

  /// When set, asks wait for it before answering.
  Completer<void>? hold;

  final List<AskRequest> asks = [];
  int tickerCalls = 0;
  int healthCalls = 0;

  @override
  bool get isLive => true;

  @override
  Uri get baseUrl => Uri.parse('http://fake-backend.test');

  @override
  Future<AskResult> ask(AskRequest request, {Future<void>? cancel}) async {
    asks.add(request);
    final gate = hold;
    if (gate != null) {
      var cancelled = false;
      await Future.any([
        gate.future,
        if (cancel != null) cancel.then((_) => cancelled = true),
      ]);
      if (cancelled) throw MizanApiFailure.cancelled();
    }
    final f = failure;
    if (f != null) throw f;
    final custom = onAsk;
    return custom != null ? custom(request) : sampleAskResult(ticker: request.ticker);
  }

  @override
  Future<List<AgentTicker>> tickers() async {
    tickerCalls++;
    final f = tickersFailure;
    if (f != null) throw f;
    return tickerList;
  }

  @override
  Future<BackendHealth> health() async {
    healthCalls++;
    final f = healthFailure;
    if (f != null) throw f;
    return const BackendHealth(status: 'ok');
  }

  @override
  Uri get debateUrl => Uri.parse('http://fake-debate.test');

  @override
  Future<DebateResult> debate(DebateRequest request, {Future<void>? cancel}) async {
    debates.add(request);
    final gate = holdDebate;
    if (gate != null) {
      var cancelled = false;
      await Future.any([
        gate.future,
        if (cancel != null) cancel.then((_) => cancelled = true),
      ]);
      if (cancelled) throw MizanApiFailure.cancelled();
    }
    final f = debateFailure;
    if (f != null) throw f;
    final custom = onDebate;
    return custom != null ? custom(request) : recordedDebate('ok');
  }

  @override
  Future<FaithfulnessResult> faithfulness(String runId) async {
    reportCalls.add(runId);
    final f = reportFailure;
    if (f != null) throw f;
    return FaithfulnessResult.fromJson(recordedBody('faithfulness_ok'));
  }

  /// What `GET /model/backends` answers; [backendsFailure] makes it fail.
  List<BackendStatus> backendList = const [
    BackendStatus(backend: ModelBackend.local, provider: 'ollama', model: 'qwen3:8b', configured: true, isDefault: true),
    BackendStatus(backend: ModelBackend.claude, provider: 'claude_cli', model: 'sonnet', configured: true),
    BackendStatus(backend: ModelBackend.codex, provider: 'codex_cli', model: '', configured: false,
        problem: "'codex' is not on PATH."),
  ];
  MizanApiFailure? backendsFailure;
  int backendsCalls = 0;

  @override
  Future<List<BackendStatus>> backends() async {
    backendsCalls++;
    final f = backendsFailure;
    if (f != null) throw f;
    return backendList;
  }
}

/// A recorded reply of the FaithfulTrader API (`test/fixtures/debate/`),
/// made with a scripted fake model on a synthetic Mizan snapshot by
/// `trader/backend/tests/record_flutter_samples.py` in the backend repo.
Map<String, Object?> recordedFile(String name) =>
    jsonDecode(File('test/fixtures/debate/$name.json').readAsStringSync()) as Map<String, Object?>;

/// The recorded HTTP body only.
Object? recordedBody(String name) => recordedFile(name)['body'];

/// `debate_<case>.json` read as the app reads it.
DebateResult recordedDebate(String kase) => DebateResult.fromJson(recordedBody('debate_$kase'));

const sampleTickers = [
  AgentTicker(symbol: 'SYS', name: 'Systems Ltd'),
  AgentTicker(symbol: 'MEBL', name: 'Meezan Bank Ltd'),
];

/// Test data only: a cited answer with two claims over three facts.
AskResult sampleAskResult({String ticker = 'SYS', String asOf = '2026-10-15'}) => AskResult(
      ticker: ticker,
      asOf: asOf,
      answer: 'Test answer: revenue grew and margins held.',
      claims: const [
        Claim(text: 'Test claim one: revenue grew.', evidenceIds: ['E1']),
        Claim(text: 'Test claim two: margins held.', evidenceIds: ['E2', 'E3']),
      ],
      evidence: [
        EvidenceItem(
            id: 'E1', ticker: ticker, source: 'Test filing', type: 'filing', date: '2026-08-20',
            text: 'Test evidence one.'),
        EvidenceItem(
            id: 'E2', ticker: ticker, source: 'Test news', type: 'news', date: '2026-09-02',
            text: 'Test evidence two.'),
        EvidenceItem(
            id: 'E3', ticker: ticker, source: 'Test prices', type: 'price', date: '2026-10-14',
            text: 'Test evidence three.'),
      ],
      citedIds: const ['E1', 'E2', 'E3'],
      insufficientEvidence: false,
      model: 'test-model:8b',
      timings: const AskTimings(retrievalMs: 120, modelMs: 31500),
      tokensPerSecond: 14.2,
      promptTokens: 1800,
      completionTokens: 240,
      context: 8192,
      attempts: 1,
    );

/// Test data only: the backend found too little to answer.
AskResult insufficientAskResult({String ticker = 'SYS', String asOf = '2026-09-01'}) => AskResult(
      ticker: ticker,
      asOf: asOf,
      answer: 'Test: not enough evidence before this date.',
      claims: const [],
      evidence: const [],
      citedIds: const [],
      insufficientEvidence: true,
      model: 'test-model:8b',
      timings: const AskTimings(retrievalMs: 40, modelMs: 0),
    );
