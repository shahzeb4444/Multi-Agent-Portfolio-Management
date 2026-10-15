import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/demo_data.dart';
import '../models/ask.dart';
import '../models/models.dart';

export '../models/ask.dart';

/// The one place the app talks to the agent backend (CLAUDE.md, D12). The
/// backend owns the contract: `POST /ask`, `GET /tickers`, `GET /health`.
/// Pages never use this directly; they go through `AppState`.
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
}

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

  /// A 200 whose body does not match the contract.
  badResponse,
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
    http.Client? client,
    this.askTimeout = const Duration(seconds: 120),
    this.lookupTimeout = const Duration(seconds: 15),
  })  : _base = baseUrl,
        _client = client ?? http.Client();

  final Uri _base;
  final http.Client _client;

  /// A real ask takes about 25 to 45 seconds on the local model.
  final Duration askTimeout;

  /// For `/tickers` and `/health`, which do not run the model.
  final Duration lookupTimeout;

  @override
  bool get isLive => true;

  @override
  Uri get baseUrl => _base;

  Uri _endpoint(String path) =>
      _base.replace(path: '${_base.path.endsWith('/') ? _base.path : '${_base.path}/'}$path');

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

  /// Sends one request and returns its decoded JSON body, or throws a
  /// [MizanApiFailure]. A timeout or [cancel] also aborts the request, so the
  /// browser does not keep waiting for it.
  Future<Object?> _call(
    String method,
    String path, {
    Object? body,
    required Duration timeout,
    Future<void>? cancel,
  }) async {
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    final request = http.AbortableRequest(method, _endpoint(path), abortTrigger: abort.future)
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
      throw MizanApiFailure.unreachable(_base, e);
    }
    if (cancelled) throw MizanApiFailure.cancelled();

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode != 200) {
      throw MizanApiFailure.fromStatus(response.statusCode, errorDetail(text));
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
}

/// The equities in the demo portfolio, as tickers.
List<AgentTicker> get demoAgentTickers => [
      for (final h in demoHoldings)
        if (h.assetClass == AssetClass.equity) AgentTicker(symbol: h.name, name: h.subtitle),
    ];
