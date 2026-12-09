import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/demo_data.dart';
import '../models/advisor.dart';
import '../models/ask.dart';
import '../models/debate.dart';
import '../models/model_backend.dart';
import '../models/models.dart';
import '../models/search.dart';

export '../models/advisor.dart';
export '../models/ask.dart';
export '../models/debate.dart';
export '../models/model_backend.dart';
export '../models/search.dart';

/// The one place the app talks to the agent backend (CLAUDE.md, D12). The
/// backend owns the contract: `POST /ask`, `GET /tickers`, `GET /health`, and
/// the debate service's `POST /debate` and `GET /debate/{id}/faithfulness`
/// (D14). Pages never use this directly; they go through `AppState`.
abstract class MizanApi {
  /// False for [DemoMizanApi]: the Agents page then keeps its pre-run
  /// sessions and nothing is sent anywhere.
  bool get isLive;

  /// Where requests go, for messages; null when not live.
  Uri? get baseUrl;

  /// Runs one question. Completing [cancel] abandons it with a
  /// [MizanFailureKind.cancelled] failure. Every failure is a
  /// [MizanApiFailure].
  Future<AskResult> ask(AskRequest request, {Future<void>? cancel});

  /// The tickers the backend can answer about.
  Future<List<AgentTicker>> tickers();

  /// Whether the backend answers at all. Throws a [MizanApiFailure] if not.
  Future<BackendHealth> health();

  /// Where debates go (`MIZAN_DEBATE_URL`, else [baseUrl]); null when not live.
  Uri? get debateUrl;

  /// Runs one bull / bear / judge debate with the faithfulness layer on top.
  /// Completing [cancel] abandons it. Every failure is a [MizanApiFailure]
  /// worded for a debate ([MizanApiFailure.fromDebateStatus]).
  Future<DebateResult> debate(DebateRequest request, {Future<void>? cancel});

  /// The stored faithfulness report of debate [runId].
  Future<FaithfulnessResult> faithfulness(String runId);

  /// `GET /model/backends` on the debate service: which of Local, Claude and
  /// Codex are set up there.
  Future<List<BackendStatus>> backends();

  /// `POST /route` on the debate service: whether [text] is a data lookup or
  /// an analysis (rules, no model call; D16).
  Future<RouteResult> route(String text);

  /// `POST /lookup` on the debate service: dated facts from the snapshot and
  /// a short model answer. An analysis question comes back with
  /// [LookupResult.redirectToAnalysis] unless [LookupRequest.force] is set.
  Future<LookupResult> lookup(LookupRequest request, {Future<void>? cancel});

  /// `POST /advise/starter` on the debate service (plan F1, trader D49): the
  /// starter plan from code at once, and the job that debates its picks and
  /// writes the explanation.
  Future<StarterReply> adviseStarter(StarterRequest request);

  /// `GET /advise/jobs/{jobId}`: the code answer while the job runs, the
  /// final answer when it is done or failed.
  Future<StarterReply> adviceJob(String jobId);

  /// `GET /tickers/{ticker}/prices` on the debate service: dated daily
  /// closes from its snapshot, from [start] (inclusive) when given.
  Future<TickerPrices> prices(String ticker, {DateTime? start});

  /// `POST /advise/stock` on the debate service (plan F2 Q2, trader D50): the
  /// options for one stock from code at once, and the job that debates the
  /// stock and its candidates and writes the checked explanation.
  Future<StockAdviceReply> adviseStock(StockAdviceRequest request);

  /// `GET /advise/jobs/{jobId}` for a stock job.
  Future<StockAdviceReply> stockAdviceJob(String jobId);

  /// `POST /advise/portfolio` (plan F2 Q3, trader D52): the questions when an
  /// intake field is missing, else the review from code and its job.
  Future<PortfolioReply> advisePortfolio(PortfolioAdviceRequest request);

  /// `GET /advise/jobs/{jobId}` for a review or a "check these too" job.
  Future<PortfolioReply> portfolioAdviceJob(String jobId);

  /// `POST /advise/portfolio/{jobId}/check`: "Check these too", a new job that
  /// debates the trades the finished review left not yet fully checked.
  Future<PortfolioReply> checkPortfolio(String jobId);
}

/// Which advisor route a failure came from, so its message names it.
enum AdviceRoute { starter, stock, portfolio, check }

/// What `GET /health` said. Its body is not specified in the contract
/// [to confirm], so only a `status` field is read if there is one.
class BackendHealth {
  const BackendHealth({this.status});

  final String? status;
}

enum MizanFailureKind {
  /// No `MIZAN_API_URL`, so there is no backend to ask.
  notConfigured,

  /// No connection: backend stopped, wrong URL, no network, or (on the web)
  /// a CORS refusal, which the browser reports the same way.
  unreachable,
  timeout,
  cancelled,

  /// 404.
  unknownTicker,

  /// 422.
  badRequest,

  /// 502: the model answered but its output did not pass the backend's
  /// checks (for example a citation to evidence it was not given).
  answerRejected,

  /// 503.
  modelUnavailable,

  /// Any other error status.
  server,

  /// 404 "Not Found" from a debate call: the URL answers but has no
  /// `/debate` route (for example the retrieval API instead of the debate
  /// service).
  debateServiceMissing,

  /// 404 from `GET /debate/{id}/faithfulness`: no such run, or a run with no
  /// report.
  reportMissing,

  /// A 200 whose body does not match the contract.
  badResponse,

  /// 404 from `GET /advise/jobs/{id}`: the debate service no longer has the
  /// job (jobs live in memory until it restarts).
  adviceJobMissing,
}

/// A failed backend call, with a message a user can act on. [detail] is the
/// backend's own `detail` text, shown as it was sent.
class MizanApiFailure implements Exception {
  const MizanApiFailure(this.kind, this.title, this.explanation, {this.detail, this.statusCode});

  factory MizanApiFailure.notConfigured() => const MizanApiFailure(
        MizanFailureKind.notConfigured,
        'No agent backend configured',
        'Live questions need the app to be started with --dart-define=MIZAN_API_URL=... . '
            'The pre-run examples below still work offline.',
      );

  factory MizanApiFailure.unreachable(Uri? base, [Object? cause]) => MizanApiFailure(
        MizanFailureKind.unreachable,
        'Backend not reachable',
        'Could not connect to the agent backend${base == null ? '' : ' at $base'}. Check that it '
            'is running and that this page is allowed to call it (CORS).',
        detail: cause is http.ClientException ? cause.message : cause?.toString(),
      );

  factory MizanApiFailure.timeout(Duration limit) => MizanApiFailure(
        MizanFailureKind.timeout,
        'No answer within ${limit.inSeconds} seconds',
        'The backend did not reply in time, so the question was stopped. A local model '
            'usually takes 25 to 45 seconds; it may be overloaded. Try again.',
      );

  factory MizanApiFailure.cancelled() => const MizanApiFailure(
        MizanFailureKind.cancelled,
        'Cancelled',
        'You stopped this question before an answer came back.',
      );

  factory MizanApiFailure.badResponse(String why) => MizanApiFailure(
        MizanFailureKind.badResponse,
        'Unexpected reply from the backend',
        'The backend answered, but not in the agreed format, so nothing is shown.',
        detail: why,
      );

  /// Maps an error status and the backend's `detail` text.
  factory MizanApiFailure.fromStatus(int status, String? detail) => switch (status) {
        404 => MizanApiFailure(
            MizanFailureKind.unknownTicker,
            'Unknown ticker',
            'The backend has no data for this ticker. Pick one from the list.',
            detail: detail,
            statusCode: status,
          ),
        422 => MizanApiFailure(
            MizanFailureKind.badRequest,
            'Question not accepted',
            'The backend refused the request as sent. Check the ticker, date and question.',
            detail: detail,
            statusCode: status,
          ),
        502 => MizanApiFailure(
            MizanFailureKind.answerRejected,
            'Answer rejected',
            'The model replied, but its output did not pass the backend\'s checks (for example '
                'a citation to evidence it was not given), so it is not shown. Try again.',
            detail: detail,
            statusCode: status,
          ),
        503 => MizanApiFailure(
            MizanFailureKind.modelUnavailable,
            'Model not running',
            'The backend is up but cannot reach the model. Start the model, then try again.',
            detail: detail,
            statusCode: status,
          ),
        _ => MizanApiFailure(
            MizanFailureKind.server,
            'Backend error (HTTP $status)',
            'The backend could not handle this question.',
            detail: detail,
            statusCode: status,
          ),
      };

  /// Maps an error status of `POST /debate` or `GET /debate/...` and the
  /// backend's `detail` text. [base] is the debate service's URL, for the
  /// message.
  factory MizanApiFailure.fromDebateStatus(int status, String? detail, {Uri? base, bool report = false}) {
    final at = base == null ? '' : ' at $base';
    return switch (status) {
      404 when detail == null || detail == 'Not Found' => MizanApiFailure(
          MizanFailureKind.debateServiceMissing,
          'Debate service not found',
          'The backend$at answered but has no debate route. Debates run on the FaithfulTrader '
              'API (port 8001 in the backend\'s run guide): start it and set '
              '--dart-define=MIZAN_DEBATE_URL=... to its address.',
          detail: detail,
          statusCode: status,
        ),
      404 when report => MizanApiFailure(
          MizanFailureKind.reportMissing,
          'No faithfulness report',
          'The backend has no faithfulness report for this run (an unknown run, or one run '
              'without the layer).',
          detail: detail,
          statusCode: status,
        ),
      404 => MizanApiFailure(
          MizanFailureKind.unknownTicker,
          'Unknown ticker',
          'The debate service does not know this ticker. Pick one from the list.',
          detail: detail,
          statusCode: status,
        ),
      422 => MizanApiFailure(
          MizanFailureKind.badRequest,
          'Debate not accepted',
          'The debate service refused the request as sent. Check the ticker, the date (not '
              'after its newest data) and the horizon (1, 2 or 5 days).',
          detail: detail,
          statusCode: status,
        ),
      502 => MizanApiFailure(
          MizanFailureKind.answerRejected,
          'Debate output rejected',
          'The model replied, but an agent\'s answer still did not match the required shape '
              'after one corrective retry, so no debate is shown. The run is stored on the '
              'backend. Try again.',
          detail: detail,
          statusCode: status,
        ),
      503 => MizanApiFailure(
          MizanFailureKind.modelUnavailable,
          'Model or data not available',
          'The debate service is up but could not run: the model is not configured or not '
              'reachable, or its evidence snapshot is not usable. The backend\'s message says which.',
          detail: detail,
          statusCode: status,
        ),
      _ => MizanApiFailure(
          MizanFailureKind.server,
          'Debate service error (HTTP $status)',
          'The debate service could not run this debate.',
          detail: detail,
          statusCode: status,
        ),
    };
  }

  /// Maps an error status of `POST /route` or `POST /lookup` (D16).
  factory MizanApiFailure.fromSearchStatus(int status, String? detail, {Uri? base}) => switch (status) {
        404 when detail == null || detail == 'Not Found' => MizanApiFailure(
            MizanFailureKind.debateServiceMissing,
            'Search not available',
            'The debate service${base == null ? '' : ' at $base'} answered but has no search route. '
                'Update the backend to a version with POST /lookup (trader D42).',
            detail: detail,
            statusCode: status,
          ),
        404 => MizanApiFailure(
            MizanFailureKind.unknownTicker,
            'Unknown stock',
            'The data has no stock by that name. Use a PSX ticker such as OGDC, or pick one.',
            detail: detail,
            statusCode: status,
          ),
        422 => MizanApiFailure(
            MizanFailureKind.badRequest,
            'Search not accepted',
            'Name one stock in the question (ticker or company name), and a date no later than '
                'the newest data.',
            detail: detail,
            statusCode: status,
          ),
        503 => MizanApiFailure(
            MizanFailureKind.modelUnavailable,
            'Data not available',
            'The debate service is up but this stock is not in its data snapshot.',
            detail: detail,
            statusCode: status,
          ),
        _ => MizanApiFailure.fromDebateStatus(status, detail, base: base),
      };

  /// Maps an error status of `POST /advise/starter` or `GET /advise/jobs/...`
  /// (trader D49). [job] marks the follow-up call.
  factory MizanApiFailure.fromAdviceStatus(
    int status,
    String? detail, {
    Uri? base,
    bool job = false,
    AdviceRoute route = AdviceRoute.starter,
  }) {
    final at = base == null ? '' : ' at $base';
    if (route != AdviceRoute.starter) return MizanApiFailure._fromAdvisorStatus(status, detail, at, base, job, route);
    return switch (status) {
      404 when detail == null || detail == 'Not Found' => MizanApiFailure(
          MizanFailureKind.debateServiceMissing,
          'Starter advice not available',
          'The debate service$at answered but has no advice route. Update the backend to a version with '
              'POST /advise/starter (trader D49).',
          detail: detail,
          statusCode: status,
        ),
      404 when job => MizanApiFailure(
          MizanFailureKind.adviceJobMissing,
          'The advice job is gone',
          'The debate service no longer has this job, usually because it restarted (it keeps jobs in memory '
              'only). Ask for the starter portfolio again.',
          detail: detail,
          statusCode: status,
        ),
      422 => MizanApiFailure(
          MizanFailureKind.badRequest,
          'Request not accepted',
          'The debate service refused the amount, risk level, goal, horizon or experience as sent. Its '
              'message says which.',
          detail: detail,
          statusCode: status,
        ),
      503 => MizanApiFailure(
          MizanFailureKind.modelUnavailable,
          'Prices or evidence not available',
          'The debate service is up but its prices or evidence cannot be used right now, so no plan was '
              'built. Its message says why.',
          detail: detail,
          statusCode: status,
        ),
      _ => MizanApiFailure.fromDebateStatus(status, detail, base: base),
    };
  }

  /// The stock advice (Q2) and portfolio review (Q3) routes (trader D50, D52).
  factory MizanApiFailure._fromAdvisorStatus(
    int status,
    String? detail,
    String at,
    Uri? base,
    bool job,
    AdviceRoute route,
  ) {
    final (what, path, decision) = switch (route) {
      AdviceRoute.stock => ('Stock advice', 'POST /advise/stock', 'trader D50'),
      AdviceRoute.check => ('"Check these too"', 'POST /advise/portfolio/{id}/check', 'trader D52'),
      _ => ('Portfolio review', 'POST /advise/portfolio', 'trader D52'),
    };
    final again = route == AdviceRoute.stock ? 'Ask about the stock again.' : 'Run the review again.';
    return switch (status) {
      404 when detail == null || detail == 'Not Found' => MizanApiFailure(
          MizanFailureKind.debateServiceMissing,
          '$what not available',
          'The debate service$at answered but has no such route. Update the backend to a version with $path '
              '($decision).',
          detail: detail,
          statusCode: status,
        ),
      404 when job || route == AdviceRoute.check => MizanApiFailure(
          MizanFailureKind.adviceJobMissing,
          'The advice job is gone',
          'The debate service no longer has this job, usually because it restarted (it keeps jobs in memory '
              'only). $again',
          detail: detail,
          statusCode: status,
        ),
      409 => MizanApiFailure(
          MizanFailureKind.badRequest,
          'Nothing to check now',
          'The debate service did not start the extra checks: the review is still running, or nothing is left '
              'to check. Its message says which.',
          detail: detail,
          statusCode: status,
        ),
      422 => MizanApiFailure(
          MizanFailureKind.badRequest,
          'Request not accepted',
          route == AdviceRoute.stock
              ? 'The debate service refused the ticker, holdings, cash, risk level, goal or horizon as sent. Its '
                  'message says which.'
              : 'The debate service refused the holdings, cash, risk level, goal or horizon as sent. Its message '
                  'says which.',
          detail: detail,
          statusCode: status,
        ),
      503 => MizanApiFailure(
          MizanFailureKind.modelUnavailable,
          'Prices or evidence not available',
          'The debate service is up but its prices or evidence cannot be used right now, so no advice was '
              'built. Its message says why.',
          detail: detail,
          statusCode: status,
        ),
      _ => MizanApiFailure.fromDebateStatus(status, detail, base: base),
    };
  }

  final MizanFailureKind kind;

  /// A few words, for a heading.
  final String title;

  /// What happened and what to do.
  final String explanation;

  /// The backend's own `detail` text, or the underlying error.
  final String? detail;
  final int? statusCode;

  String get message =>
      '$title. $explanation${detail == null || detail!.isEmpty ? '' : ' Backend said: $detail'}';

  @override
  String toString() => message;
}

/// Reads `{"detail": ...}` from an error body. FastAPI's 422 sends a list
/// of `{loc, msg}`; those are joined into one line.
String? errorDetail(String body) {
  final text = body.trim();
  if (text.isEmpty) return null;
  Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    return text.length > 300 ? '${text.substring(0, 300)}…' : text;
  }
  final d = json is Map ? json['detail'] : json;
  if (d == null) return null;
  if (d is String) return d;
  if (d is List) {
    return d.map((e) {
      if (e is Map && e['msg'] != null) {
        final loc = e['loc'];
        final field = loc is List && loc.isNotEmpty ? '${loc.last}: ' : '';
        return '$field${e['msg']}';
      }
      return '$e';
    }).join('; ');
  }
  return jsonEncode(d);
}

/// The real client, over HTTP.
class HttpMizanApi implements MizanApi {
  HttpMizanApi(
    Uri baseUrl, {
    Uri? debateUrl,
    http.Client? client,
    this.askTimeout = const Duration(seconds: 120),
    this.lookupTimeout = const Duration(seconds: 15),
    this.debateTimeout = const Duration(minutes: 10),
    this.searchTimeout = const Duration(minutes: 3),
    this.adviceTimeout = const Duration(minutes: 3),
  })  : _base = baseUrl,
        _debateBase = debateUrl ?? baseUrl,
        _client = client ?? http.Client();

  final Uri _base;
  final Uri _debateBase;
  final http.Client _client;

  /// A debate is three model calls at least (bull, bear, judge), plus one at
  /// L1 and several reruns at L2, each up to a few minutes on the local
  /// model. Not measured on the real model yet [to confirm].
  final Duration debateTimeout;

  /// A real ask takes about 25 to 45 seconds on the local model.
  final Duration askTimeout;

  /// For `/tickers` and `/health`, which do not run the model.
  final Duration lookupTimeout;

  /// For `POST /lookup`: one short model call (a CLI model can take a
  /// minute). Not measured on a real model yet [to confirm].
  final Duration searchTimeout;

  /// For `POST /advise/starter`: the plan from code takes seconds, but a
  /// request waits up to 120 s for the service's warm-up (trader D49).
  final Duration adviceTimeout;

  @override
  bool get isLive => true;

  @override
  Uri get baseUrl => _base;

  @override
  Uri get debateUrl => _debateBase;

  Uri _endpoint(String path, [Uri? base]) {
    final b = base ?? _base;
    return b.replace(path: '${b.path.endsWith('/') ? b.path : '${b.path}/'}$path');
  }

  @override
  Future<AskResult> ask(AskRequest request, {Future<void>? cancel}) async {
    final body = await _call('POST', 'ask', body: request.toJson(), timeout: askTimeout, cancel: cancel);
    try {
      return AskResult.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<List<AgentTicker>> tickers() async {
    final body = await _call('GET', 'tickers', timeout: lookupTimeout);
    try {
      return AgentTicker.listFromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<BackendHealth> health() async {
    final body = await _call('GET', 'health', timeout: lookupTimeout);
    final status = body is Map ? body['status'] : null;
    return BackendHealth(status: status?.toString());
  }

  @override
  Future<DebateResult> debate(DebateRequest request, {Future<void>? cancel}) async {
    final body = await _call('POST', 'debate',
        body: request.toJson(), timeout: debateTimeout, cancel: cancel, debate: true);
    try {
      return DebateResult.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<FaithfulnessResult> faithfulness(String runId) async {
    final body = await _call('GET', 'debate/${Uri.encodeComponent(runId)}/faithfulness',
        timeout: lookupTimeout, debate: true, report: true);
    try {
      return FaithfulnessResult.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<List<BackendStatus>> backends() async {
    final body = await _call('GET', 'model/backends', timeout: lookupTimeout, debate: true);
    try {
      return BackendStatus.listFromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<RouteResult> route(String text) async {
    final body = await _call('POST', 'route',
        body: {'text': text.trim()}, timeout: lookupTimeout, debate: true, search: true);
    try {
      return RouteResult.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<LookupResult> lookup(LookupRequest request, {Future<void>? cancel}) async {
    final body = await _call('POST', 'lookup',
        body: request.toJson(), timeout: searchTimeout, cancel: cancel, debate: true, search: true);
    try {
      return LookupResult.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<StarterReply> adviseStarter(StarterRequest request) async {
    final body = await _call('POST', 'advise/starter',
        body: request.toJson(), timeout: adviceTimeout, debate: true, advice: true);
    try {
      return StarterReply.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<StarterReply> adviceJob(String jobId) async {
    final body = await _call('GET', 'advise/jobs/${Uri.encodeComponent(jobId)}',
        timeout: lookupTimeout, debate: true, advice: true, job: true);
    try {
      return StarterReply.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<TickerPrices> prices(String ticker, {DateTime? start}) async {
    final body = await _call('GET', 'tickers/${Uri.encodeComponent(ticker.trim().toUpperCase())}/prices',
        query: start == null ? null : {'start': isoDate(start)}, timeout: lookupTimeout, debate: true);
    try {
      return TickerPrices.fromJson(body);
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  @override
  Future<StockAdviceReply> adviseStock(StockAdviceRequest request) async {
    final body = await _call('POST', 'advise/stock',
        body: request.toJson(), timeout: adviceTimeout, debate: true, advice: true, adviceRoute: AdviceRoute.stock);
    return _parse(() => StockAdviceReply.fromJson(body));
  }

  @override
  Future<StockAdviceReply> stockAdviceJob(String jobId) async {
    final body = await _call('GET', 'advise/jobs/${Uri.encodeComponent(jobId)}',
        timeout: lookupTimeout, debate: true, advice: true, job: true, adviceRoute: AdviceRoute.stock);
    return _parse(() => StockAdviceReply.fromJson(body));
  }

  @override
  Future<PortfolioReply> advisePortfolio(PortfolioAdviceRequest request) async {
    final body = await _call('POST', 'advise/portfolio',
        body: request.toJson(), timeout: adviceTimeout, debate: true, advice: true, adviceRoute: AdviceRoute.portfolio);
    return _parse(() => PortfolioReply.fromJson(body));
  }

  @override
  Future<PortfolioReply> portfolioAdviceJob(String jobId) async {
    final body = await _call('GET', 'advise/jobs/${Uri.encodeComponent(jobId)}',
        timeout: lookupTimeout, debate: true, advice: true, job: true, adviceRoute: AdviceRoute.portfolio);
    return _parse(() => PortfolioReply.fromJson(body));
  }

  @override
  Future<PortfolioReply> checkPortfolio(String jobId) async {
    final body = await _call('POST', 'advise/portfolio/${Uri.encodeComponent(jobId)}/check',
        body: const <String, Object?>{}, timeout: adviceTimeout, debate: true, advice: true, adviceRoute: AdviceRoute.check);
    return _parse(() => PortfolioReply.fromJson(body));
  }

  T _parse<T>(T Function() read) {
    try {
      return read();
    } on FormatException catch (e) {
      throw MizanApiFailure.badResponse(e.message);
    }
  }

  /// Sends one request and returns its decoded JSON body, or throws a
  /// [MizanApiFailure]. A timeout or [cancel] also aborts the request, so the
  /// browser does not keep waiting for it. [debate] sends it to the debate
  /// service and words its errors for a debate.
  Future<Object?> _call(
    String method,
    String path, {
    Object? body,
    required Duration timeout,
    Future<void>? cancel,
    bool debate = false,
    bool report = false,
    bool search = false,
    bool advice = false,
    bool job = false,
    AdviceRoute adviceRoute = AdviceRoute.starter,
    Map<String, String>? query,
  }) async {
    final base = debate ? _debateBase : _base;
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    var url = _endpoint(path, base);
    if (query != null) url = url.replace(queryParameters: {...url.queryParameters, ...query});
    final request = http.AbortableRequest(method, url, abortTrigger: abort.future)
      ..headers['accept'] = 'application/json';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    var cancelled = false;
    final cancelledSignal = Completer<http.Response>();
    cancel?.then((_) {
      cancelled = true;
      stop();
      if (!cancelledSignal.isCompleted) cancelledSignal.completeError(MizanApiFailure.cancelled());
    });

    final http.Response response;
    try {
      final work = _client.send(request).then(http.Response.fromStream);
      // Racing the cancel signal as well as aborting covers a client that
      // ignores the abort trigger.
      response = await Future.any([work, cancelledSignal.future]).timeout(timeout);
    } on MizanApiFailure {
      rethrow;
    } on TimeoutException {
      stop();
      throw MizanApiFailure.timeout(timeout);
    } on http.ClientException catch (e) {
      if (cancelled) throw MizanApiFailure.cancelled();
      throw MizanApiFailure.unreachable(base, e);
    }
    if (cancelled) throw MizanApiFailure.cancelled();

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode != 200) {
      final detail = errorDetail(text);
      throw advice
          ? MizanApiFailure.fromAdviceStatus(response.statusCode, detail, base: base, job: job, route: adviceRoute)
          : search
          ? MizanApiFailure.fromSearchStatus(response.statusCode, detail, base: base)
          : debate
          ? MizanApiFailure.fromDebateStatus(response.statusCode, detail, base: base, report: report)
          : MizanApiFailure.fromStatus(response.statusCode, detail);
    }
    try {
      return jsonDecode(text);
    } on FormatException {
      throw MizanApiFailure.badResponse('the body is not JSON');
    }
  }
}

/// The default when there is no `MIZAN_API_URL` (D13): nothing is sent
/// anywhere, so demo mode stays offline. [tickers] is the demo list (the
/// equities in the demo portfolio).
class DemoMizanApi implements MizanApi {
  const DemoMizanApi();

  @override
  bool get isLive => false;

  @override
  Uri? get baseUrl => null;

  @override
  Future<AskResult> ask(AskRequest request, {Future<void>? cancel}) async =>
      throw MizanApiFailure.notConfigured();

  @override
  Future<List<AgentTicker>> tickers() async => demoAgentTickers;

  @override
  Future<BackendHealth> health() async => throw MizanApiFailure.notConfigured();

  @override
  Uri? get debateUrl => null;

  @override
  Future<DebateResult> debate(DebateRequest request, {Future<void>? cancel}) async =>
      throw MizanApiFailure.notConfigured();

  @override
  Future<FaithfulnessResult> faithfulness(String runId) async => throw MizanApiFailure.notConfigured();

  @override
  Future<List<BackendStatus>> backends() async => throw MizanApiFailure.notConfigured();

  @override
  Future<RouteResult> route(String text) async => throw MizanApiFailure.notConfigured();

  @override
  Future<LookupResult> lookup(LookupRequest request, {Future<void>? cancel}) async =>
      throw MizanApiFailure.notConfigured();

  @override
  Future<StarterReply> adviseStarter(StarterRequest request) async => throw MizanApiFailure.notConfigured();

  @override
  Future<StarterReply> adviceJob(String jobId) async => throw MizanApiFailure.notConfigured();

  @override
  Future<TickerPrices> prices(String ticker, {DateTime? start}) async => throw MizanApiFailure.notConfigured();

  @override
  Future<StockAdviceReply> adviseStock(StockAdviceRequest request) async => throw MizanApiFailure.notConfigured();

  @override
  Future<StockAdviceReply> stockAdviceJob(String jobId) async => throw MizanApiFailure.notConfigured();

  @override
  Future<PortfolioReply> advisePortfolio(PortfolioAdviceRequest request) async =>
      throw MizanApiFailure.notConfigured();

  @override
  Future<PortfolioReply> portfolioAdviceJob(String jobId) async => throw MizanApiFailure.notConfigured();

  @override
  Future<PortfolioReply> checkPortfolio(String jobId) async => throw MizanApiFailure.notConfigured();
}

/// The equities in the demo portfolio, as tickers.
List<AgentTicker> get demoAgentTickers => [
      for (final h in demoHoldings)
        if (h.assetClass == AssetClass.equity) AgentTicker(symbol: h.name, name: h.subtitle),
    ];
