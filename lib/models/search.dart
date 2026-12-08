/// The two search bars (D16): a market-data lookup answered from the dated
/// data (`POST /lookup`), and an analysis that goes through the debate and
/// the faithfulness layer. `POST /route` says which one a question needs,
/// with rules on the debate service (no model call). The backend owns the
/// contract (trader D42); these classes only read it.
library;

import 'ask.dart' show isoDate;

/// Where a question goes.
enum SearchRoute { lookup, analysis }

/// A `POST /route` reply (also inside every `/lookup` reply).
class RouteResult {
  const RouteResult({required this.route, required this.reason, this.tickers = const [], this.windowDays});

  final SearchRoute route;

  /// Why, in words, for the redirect notice.
  final String reason;

  /// Stocks named in the question, in order.
  final List<String> tickers;
  final int? windowDays;

  factory RouteResult.fromJson(Object? json) {
    final m = _map(json, 'route');
    final r = m['route'];
    if (r != 'lookup' && r != 'analysis') throw FormatException('route is "$r", not lookup or analysis');
    return RouteResult(
      route: r == 'lookup' ? SearchRoute.lookup : SearchRoute.analysis,
      reason: '${m['reason'] ?? ''}',
      tickers: [for (final t in (m['tickers'] as List? ?? const [])) '$t'],
      windowDays: (m['window_days'] as num?)?.toInt(),
    );
  }
}

class LookupRequest {
  LookupRequest({required String text, this.ticker, DateTime? asOf, this.backend, this.effort, this.force = false})
      : text = text.trim(),
        asOf = asOf == null ? null : DateTime(asOf.year, asOf.month, asOf.day);

  final String text;
  final String? ticker;
  final DateTime? asOf;

  /// `local`, `claude` or `codex` (the AI-models switch).
  final String? backend;

  /// Codex's reasoning effort (`low`, `medium`, `high`); null = its own setting.
  final String? effort;

  /// Answer from the data even when the question reads as an analysis.
  final bool force;

  Map<String, Object?> toJson() => {
        'text': text,
        if (ticker != null && ticker!.trim().isNotEmpty) 'ticker': ticker!.trim().toUpperCase(),
        if (asOf != null) 'as_of': isoDate(asOf!),
        if (backend != null) 'backend': backend,
        if (effort != null) 'effort': effort,
        if (force) 'force': true,
      };

  String? get problem {
    if (text.isEmpty) return 'Type a question, for example "OGDC closing price last 5 days".';
    if (text.length > 500) return 'Keep the question under 500 characters.';
    return null;
  }
}

/// One day of prices, built by the backend's code from the snapshot.
class PriceRow {
  const PriceRow({required this.id, required this.date, this.open, this.high, this.low, this.close, this.volume, required this.source});

  final String id;
  final String date;
  final double? open, high, low, close, volume;
  final String source;
}

/// An announcement, result, news item or market series the answer could use.
class LookupItem {
  const LookupItem({required this.id, required this.date, required this.kind, required this.source, this.sourceUrl, required this.text});

  final String id, date, kind, source, text;
  final String? sourceUrl;
}

class LookupClaim {
  const LookupClaim({required this.text, this.evidenceIds = const [], this.unverifiedIds = const []});

  final String text;
  final List<String> evidenceIds;

  /// Ids the model cited that were not in its data: not backed.
  final List<String> unverifiedIds;

  bool get backed => evidenceIds.isNotEmpty && unverifiedIds.isEmpty;
}

/// A `POST /lookup` reply.
class LookupResult {
  const LookupResult({
    required this.route,
    this.redirectToAnalysis = false,
    this.ticker = '',
    this.company = '',
    this.asOf = '',
    this.windowDays = 0,
    this.prices = const [],
    this.items = const [],
    this.summary = '',
    this.answer,
    this.claims = const [],
    this.generalKnowledge = const [],
    this.insufficientData = false,
    this.provider = '',
    this.model = '',
    this.modelNote = '',
    required this.warning,
    this.note = '',
  });

  final RouteResult route;

  /// The question reads as an analysis: nothing was looked up, the app
  /// offers the debate instead.
  final bool redirectToAnalysis;
  final String ticker, company, asOf;
  final int windowDays;
  final List<PriceRow> prices;
  final List<LookupItem> items;

  /// Written by code from the prices, with evidence ids: always there.
  final String summary;

  /// The model's answer; null when no model was used.
  final String? answer;
  final List<LookupClaim> claims;

  /// The model's own background knowledge: not from our dated data.
  final List<String> generalKnowledge;
  final bool insufficientData;
  final String provider, model;

  /// Why there is no model answer, when there is none.
  final String modelNote;
  final String warning, note;

  factory LookupResult.fromJson(Object? json) {
    final m = _map(json, 'reply');
    final route = RouteResult.fromJson(m['route']);
    final warning = '${m['warning'] ?? ''}';
    if (warning.isEmpty) throw const FormatException('warning is missing');
    if (m['redirect'] == 'analysis') {
      return LookupResult(route: route, redirectToAnalysis: true, warning: warning, note: '${m['note'] ?? ''}');
    }
    final r = _map(m['result'], 'result');
    double? n(Object? v) => (v as num?)?.toDouble();
    return LookupResult(
      route: route,
      ticker: '${r['ticker']}',
      company: '${r['company'] ?? ''}',
      asOf: '${r['as_of']}',
      windowDays: (r['window_days'] as num?)?.toInt() ?? 0,
      prices: [
        for (final p in (r['prices'] as List? ?? const []))
          if (p is Map)
            PriceRow(
              id: '${p['id']}',
              date: '${p['date']}',
              open: n(p['open']),
              high: n(p['high']),
              low: n(p['low']),
              close: n(p['close']),
              volume: n(p['volume']),
              source: '${p['source'] ?? ''}',
            ),
      ],
      items: [
        for (final i in (r['items'] as List? ?? const []))
          if (i is Map)
            LookupItem(
              id: '${i['id']}',
              date: '${i['date']}',
              kind: '${i['kind'] ?? ''}',
              source: '${i['source'] ?? ''}',
              sourceUrl: i['source_url'] as String?,
              text: '${i['text'] ?? ''}',
            ),
      ],
      summary: '${r['summary'] ?? ''}',
      answer: r['answer'] as String?,
      claims: [
        for (final c in (r['claims'] as List? ?? const []))
          if (c is Map)
            LookupClaim(
              text: '${c['text']}',
              evidenceIds: [for (final x in (c['evidence_ids'] as List? ?? const [])) '$x'],
              unverifiedIds: [for (final x in (c['unverified_ids'] as List? ?? const [])) '$x'],
            ),
      ],
      generalKnowledge: [for (final g in (r['general_knowledge'] as List? ?? const [])) '$g'],
      insufficientData: r['insufficient_data'] == true,
      provider: '${r['provider'] ?? ''}',
      model: '${r['model'] ?? ''}',
      modelNote: '${m['model_note'] ?? ''}',
      warning: warning,
      note: '${m['note'] ?? ''}',
    );
  }
}

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw FormatException('$where is missing or not an object');
}
