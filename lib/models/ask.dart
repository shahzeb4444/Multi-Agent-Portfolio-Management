/// The live agent session's request and reply, mirroring the backend's
/// `POST /ask` contract (D12). The backend owns the contract; these classes
/// only read it. Field names in comments are the JSON keys.
library;

/// `YYYY-MM-DD`, the form `as_of` travels in.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// What the user asked: a ticker, the date the evidence must be as of, and
/// the question.
class AskRequest {
  AskRequest({required String ticker, required DateTime asOf, required String question})
      : ticker = ticker.trim().toUpperCase(),
        asOf = DateTime(asOf.year, asOf.month, asOf.day),
        question = question.trim();

  final String ticker;

  /// Date only; the time of day is dropped.
  final DateTime asOf;
  final String question;

  Map<String, Object?> toJson() => {
        'ticker': ticker,
        'as_of': isoDate(asOf),
        'question': question,
      };

  /// Why this request cannot be sent, or null.
  String? get problem {
    if (ticker.isEmpty) return 'Pick or type a ticker.';
    if (question.isEmpty) return 'Type a question.';
    return null;
  }
}

/// One statement in the answer and the evidence it cites (`claims[]`).
class Claim {
  const Claim({required this.text, required this.evidenceIds});

  final String text;

  /// `evidence_ids`: ids from [AskResult.evidence].
  final List<String> evidenceIds;
}

/// One retrieved fact the model was given (`evidence[]`).
class EvidenceItem {
  const EvidenceItem({
    required this.id,
    required this.ticker,
    required this.source,
    required this.type,
    required this.date,
    required this.text,
  });

  final String id;
  final String ticker;
  final String source;
  final String type;

  /// As sent by the backend (normally `YYYY-MM-DD`); see [dateValue].
  final String date;
  final String text;

  DateTime? get dateValue => DateTime.tryParse(date);
}

/// `timings_ms`: where the time went, in milliseconds.
class AskTimings {
  const AskTimings({this.retrievalMs, this.modelMs});

  final double? retrievalMs;
  final double? modelMs;
}

/// A `200` reply from `POST /ask`.
class AskResult {
  const AskResult({
    required this.ticker,
    required this.asOf,
    required this.answer,
    required this.claims,
    required this.evidence,
    required this.citedIds,
    required this.insufficientEvidence,
    required this.model,
    this.timings = const AskTimings(),
    this.tokensPerSecond,
    this.promptTokens,
    this.completionTokens,
    this.context,
    this.attempts,
  });

  final String ticker;

  /// `as_of` as sent back (normally `YYYY-MM-DD`).
  final String asOf;
  final String answer;
  final List<Claim> claims;
  final List<EvidenceItem> evidence;

  /// `cited_ids`: the evidence the answer as a whole cites.
  final List<String> citedIds;

  /// `insufficient_evidence`: the backend found too little to answer.
  final bool insufficientEvidence;
  final String model;
  final AskTimings timings;
  final double? tokensPerSecond;
  final int? promptTokens;
  final int? completionTokens;

  /// `context`: its shape is not given in the contract [to confirm], so it is
  /// kept as decoded and only summarised ([contextSummary]).
  final Object? context;

  /// `attempts`: how many model runs it took to get an accepted answer.
  final int? attempts;

  EvidenceItem? evidenceById(String id) {
    for (final e in evidence) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// A short, honest description of [context] whatever its shape, or null.
  String? get contextSummary => switch (context) {
        null => null,
        final num n => n.toString(),
        final String s when s.length <= 40 => s,
        final String s => '${s.length} characters',
        final List<Object?> l => '${l.length} items',
        final Map<Object?, Object?> m => '${m.length} entries',
        final Object o => o.toString(),
      };

  /// Reads a decoded `200` body. Throws [FormatException] naming the first
  /// field that is missing or of the wrong type.
  factory AskResult.fromJson(Object? json) {
    final m = _map(json, 'reply');
    final timings = m['timings_ms'];
    final t = timings is Map ? timings : const {};
    return AskResult(
      ticker: _string(m, 'ticker'),
      asOf: _string(m, 'as_of'),
      answer: m['answer'] == null ? '' : _string(m, 'answer'),
      claims: [
        for (final (i, c) in _list(m, 'claims').indexed)
          () {
            final cm = _map(c, 'claims[$i]');
            return Claim(
              text: _string(cm, 'text', where: 'claims[$i]'),
              evidenceIds: _ids(cm, 'evidence_ids', where: 'claims[$i]'),
            );
          }(),
      ],
      evidence: [
        for (final (i, e) in _list(m, 'evidence').indexed)
          () {
            final em = _map(e, 'evidence[$i]');
            final w = 'evidence[$i]';
            return EvidenceItem(
              id: _id(em['id'], '$w.id'),
              ticker: _string(em, 'ticker', where: w, orEmpty: true),
              source: _string(em, 'source', where: w, orEmpty: true),
              type: _string(em, 'type', where: w, orEmpty: true),
              date: _string(em, 'date', where: w, orEmpty: true),
              text: _string(em, 'text', where: w),
            );
          }(),
      ],
      citedIds: _ids(m, 'cited_ids'),
      insufficientEvidence: _bool(m, 'insufficient_evidence'),
      model: _string(m, 'model', orEmpty: true),
      timings: AskTimings(retrievalMs: _num(t['retrieval']), modelMs: _num(t['model'])),
      tokensPerSecond: _num(m['tokens_per_second']),
      promptTokens: _num(m['prompt_tokens'])?.round(),
      completionTokens: _num(m['completion_tokens'])?.round(),
      context: m['context'],
      attempts: _num(m['attempts'])?.round(),
    );
  }
}

/// A ticker the backend is configured for (`GET /tickers`), or one from the
/// demo list.
class AgentTicker {
  const AgentTicker({required this.symbol, this.name});

  final String symbol;

  /// Company name, when known.
  final String? name;

  /// Reads `GET /tickers`. The contract says it returns the configured
  /// tickers with company names but not the exact shape [to confirm], so
  /// these are accepted: a list of objects (`ticker`/`symbol` and
  /// `name`/`company`/`company_name`), a list of strings, a map of ticker to
  /// name, or any of those under a `tickers` key.
  static List<AgentTicker> listFromJson(Object? json) {
    var body = json;
    if (body is Map && body.containsKey('tickers')) body = body['tickers'];
    final out = <AgentTicker>[];
    if (body is List) {
      for (final (i, item) in body.indexed) {
        if (item is String) {
          out.add(AgentTicker(symbol: item));
        } else if (item is Map) {
          final symbol = item['ticker'] ?? item['symbol'];
          if (symbol is! String || symbol.trim().isEmpty) {
            throw FormatException('tickers[$i] has no "ticker"');
          }
          final name = item['name'] ?? item['company'] ?? item['company_name'];
          out.add(AgentTicker(symbol: symbol, name: name is String ? name : null));
        } else {
          throw FormatException('tickers[$i] is neither a string nor an object');
        }
      }
    } else if (body is Map) {
      body.forEach((k, v) => out.add(AgentTicker(symbol: '$k', name: v is String ? v : null)));
    } else {
      throw const FormatException('the ticker list is neither a list nor an object');
    }
    return [
      for (final t in out)
        if (t.symbol.trim().isNotEmpty)
          AgentTicker(symbol: t.symbol.trim().toUpperCase(), name: t.name?.trim()),
    ];
  }
}

// --- strict readers: a wrong reply is a visible error, not a blank screen ---

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw FormatException('$where is not an object');
}

List<Object?> _list(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v is List) return v;
  throw FormatException('"$key" is missing or not a list');
}

String _string(Map<Object?, Object?> m, String key, {String? where, bool orEmpty = false}) {
  final v = m[key];
  if (v is String) return v;
  if (v == null && orEmpty) return '';
  throw FormatException('"${where == null ? key : '$where.$key'}" is missing or not text');
}

bool _bool(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v is bool) return v;
  throw FormatException('"$key" is missing or not true/false');
}

String _id(Object? v, String where) {
  if (v is String && v.isNotEmpty) return v;
  if (v is int) return '$v';
  throw FormatException('"$where" is missing');
}

List<String> _ids(Map<Object?, Object?> m, String key, {String? where}) {
  final v = m[key];
  final name = where == null ? key : '$where.$key';
  if (v is! List) throw FormatException('"$name" is missing or not a list');
  return [for (final (i, x) in v.indexed) _id(x, '$name[$i]')];
}

double? _num(Object? v) => v is num ? v.toDouble() : null;
