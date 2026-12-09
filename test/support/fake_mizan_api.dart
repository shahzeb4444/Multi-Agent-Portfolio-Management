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

  /// What `POST /route` answers; by default a rule like the backend's:
  /// "should", "buy", "sell", "hold" or "my" make it an analysis.
  Future<RouteResult> Function(String text)? onRoute;
  MizanApiFailure? routeFailure;
  final List<String> routes = [];

  @override
  Future<RouteResult> route(String text) async {
    routes.add(text);
    final f = routeFailure;
    if (f != null) throw f;
    final custom = onRoute;
    return custom != null ? custom(text) : sampleRoute(text);
  }

  /// Answers each lookup; by default [sampleLookup] (or a redirect for an
  /// analysis question without force).
  Future<LookupResult> Function(LookupRequest request)? onLookup;
  MizanApiFailure? lookupFailure;
  Completer<void>? holdLookup;
  final List<LookupRequest> lookups = [];

  @override
  Future<LookupResult> lookup(LookupRequest request, {Future<void>? cancel}) async {
    lookups.add(request);
    final gate = holdLookup;
    if (gate != null) {
      var cancelled = false;
      await Future.any([
        gate.future,
        if (cancel != null) cancel.then((_) => cancelled = true),
      ]);
      if (cancelled) throw MizanApiFailure.cancelled();
    }
    final f = lookupFailure;
    if (f != null) throw f;
    final custom = onLookup;
    if (custom != null) return custom(request);
    final r = sampleRoute(request.text);
    if (r.route == SearchRoute.analysis && !request.force) {
      return LookupResult(route: r, redirectToAnalysis: true, warning: sampleWarning);
    }
    return sampleLookup(ticker: request.ticker ?? (r.tickers.isEmpty ? 'OGDC' : r.tickers.first), route: r);
  }

  /// Answers `POST /advise/starter`; by default the recorded
  /// `starter_started.json` (the code answer and a running job).
  Future<StarterReply> Function(StarterRequest request)? onStarter;
  MizanApiFailure? starterFailure;
  final List<StarterRequest> starters = [];

  /// Replies for `GET /advise/jobs/{id}`, one per check, in order; the last
  /// one repeats. By default the recorded `starter_finished.json`.
  List<Object> jobReplies = [];
  final List<String> jobChecks = [];

  @override
  Future<StarterReply> adviseStarter(StarterRequest request) async {
    starters.add(request);
    final f = starterFailure;
    if (f != null) throw f;
    final custom = onStarter;
    return custom != null ? custom(request) : recordedStarter('starter_started');
  }

  @override
  Future<StarterReply> adviceJob(String jobId) async {
    jobChecks.add(jobId);
    final i = jobChecks.length - 1;
    final next = jobReplies.isEmpty
        ? recordedStarter('starter_finished')
        : jobReplies[i < jobReplies.length ? i : jobReplies.length - 1];
    if (next is MizanApiFailure) throw next;
    return next as StarterReply;
  }

  /// Answers `GET /tickers/{t}/prices`; by default [samplePrices].
  Future<TickerPrices> Function(String ticker, DateTime? start)? onPrices;
  final List<String> priceCalls = [];

  @override
  Future<TickerPrices> prices(String ticker, {DateTime? start}) async {
    priceCalls.add(ticker);
    final custom = onPrices;
    return custom != null ? custom(ticker, start) : samplePrices(ticker);
  }

  /// Answers `POST /advise/stock`; by default the recorded `stock_started`.
  Future<StockAdviceReply> Function(StockAdviceRequest request)? onStock;
  MizanApiFailure? stockFailure;
  final List<StockAdviceRequest> stockRequests = [];

  /// Replies for `GET /advise/jobs/{id}` of a stock job, in order; the last
  /// one repeats. By default the recorded `stock_finished_down`.
  List<Object> stockJobReplies = [];
  final List<String> stockJobChecks = [];

  @override
  Future<StockAdviceReply> adviseStock(StockAdviceRequest request) async {
    stockRequests.add(request);
    final f = stockFailure;
    if (f != null) throw f;
    final custom = onStock;
    return custom != null ? custom(request) : recordedStock('stock_started');
  }

  @override
  Future<StockAdviceReply> stockAdviceJob(String jobId) async {
    stockJobChecks.add(jobId);
    final next = _nth(stockJobReplies, stockJobChecks.length - 1) ?? recordedStock('stock_finished_down');
    if (next is MizanApiFailure) throw next;
    return next as StockAdviceReply;
  }

  /// Answers `POST /advise/portfolio`; by default the recorded
  /// `portfolio_started`.
  Future<PortfolioReply> Function(PortfolioAdviceRequest request)? onPortfolio;
  MizanApiFailure? portfolioFailure;
  final List<PortfolioAdviceRequest> portfolioRequests = [];

  /// Replies for `GET /advise/jobs/{id}` of a review, in order; the last one
  /// repeats. By default the recorded `portfolio_finished`.
  List<Object> portfolioJobReplies = [];
  final List<String> portfolioJobChecks = [];

  /// Answers "check these too"; by default `portfolio_check_started`.
  Object? checkReply;
  final List<String> checkCalls = [];

  @override
  Future<PortfolioReply> advisePortfolio(PortfolioAdviceRequest request) async {
    portfolioRequests.add(request);
    final f = portfolioFailure;
    if (f != null) throw f;
    final custom = onPortfolio;
    return custom != null ? custom(request) : recordedPortfolio('portfolio_started');
  }

  @override
  Future<PortfolioReply> portfolioAdviceJob(String jobId) async {
    portfolioJobChecks.add(jobId);
    final next = _nth(portfolioJobReplies, portfolioJobChecks.length - 1) ?? recordedPortfolio('portfolio_finished');
    if (next is MizanApiFailure) throw next;
    return next as PortfolioReply;
  }

  @override
  Future<PortfolioReply> checkPortfolio(String jobId) async {
    checkCalls.add(jobId);
    final next = checkReply ?? recordedPortfolio('portfolio_check_started');
    if (next is MizanApiFailure) throw next;
    return next as PortfolioReply;
  }

  static Object? _nth(List<Object> replies, int i) =>
      replies.isEmpty ? null : replies[i < replies.length ? i : replies.length - 1];
}

/// A recorded reply of `POST /advise/stock` or its job (trader D50).
StockAdviceReply recordedStock(String name) => StockAdviceReply.fromJson(recordedAdvisorFile(name)['body']);

/// A recorded reply of `POST /advise/portfolio`, its check or its job (D52).
PortfolioReply recordedPortfolio(String name) => PortfolioReply.fromJson(recordedAdvisorFile(name)['body']);

/// A recorded reply of the starter route (`test/fixtures/advisor/`), made by
/// `record_flutter_samples.py --advisor` in the backend repo on a synthetic
/// Mizan snapshot with a scripted fake model (trader D49).
Map<String, Object?> recordedAdvisorFile(String name) =>
    jsonDecode(File('test/fixtures/advisor/$name.json').readAsStringSync()) as Map<String, Object?>;

StarterReply recordedStarter(String name) => StarterReply.fromJson(recordedAdvisorFile(name)['body']);

/// Test data only (not recorded): two closes in the shape of the debate
/// service's `PricesOut` (trader/backend/app/api/quant.py).
TickerPrices samplePrices(String ticker) => TickerPrices(
      ticker: ticker,
      source: 'test-feed',
      snapshot: 'test-snapshot',
      rows: const [
        PriceClose(date: '2026-12-05', close: 100),
        PriceClose(date: '2026-12-08', close: 120.5),
      ],
    );

const sampleWarning = 'Test warning: this is AI and can be wrong.';

/// Test data only: the fake's routing rule.
RouteResult sampleRoute(String text) {
  final analysis = RegExp(r'\b(should|buy|sell|hold|my)\b', caseSensitive: false).hasMatch(text);
  final tickers = [
    for (final m in RegExp(r'\b(OGDC|HBL|SYS|MEBL)\b').allMatches(text)) m.group(0)!,
  ];
  return RouteResult(
    route: analysis ? SearchRoute.analysis : SearchRoute.lookup,
    reason: analysis ? 'Test reason: it asks what to do.' : 'Test reason: it asks for data.',
    tickers: tickers,
  );
}

/// Test data only: two days of prices, one item, one backed and one
/// unbacked claim, and one line of model knowledge.
LookupResult sampleLookup({String ticker = 'OGDC', RouteResult? route}) => LookupResult(
      route: route ?? const RouteResult(route: SearchRoute.lookup, reason: 'Test reason: it asks for data.'),
      ticker: ticker,
      company: 'Test Company Ltd',
      asOf: '2026-10-20',
      windowDays: 2,
      prices: const [
        PriceRow(id: 'P1', date: '2026-10-17', open: 100, high: 102, low: 99, close: 101, volume: 1000, source: 'Test prices'),
        PriceRow(id: 'P2', date: '2026-10-20', open: 101, high: 104, low: 100, close: 103.5, volume: 1500, source: 'Test prices'),
      ],
      items: const [
        LookupItem(id: 'N1', date: '2026-10-18', kind: 'announcement', source: 'Test exchange', text: 'Test notice.'),
      ],
      summary: 'Test summary: close 103.50 on 2026-10-20 [P2].',
      answer: 'Test answer: it closed at 103.50.',
      claims: const [
        LookupClaim(text: 'Test claim: close 103.50.', evidenceIds: ['P2']),
        LookupClaim(text: 'Test claim: made-up id.', evidenceIds: ['P2'], unverifiedIds: ['Z9']),
      ],
      generalKnowledge: const ['Test background: a large company.'],
      provider: 'codex_cli',
      model: 'test-model',
      warning: sampleWarning,
      note: 'Test note: general knowledge is not from our data.',
    );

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
