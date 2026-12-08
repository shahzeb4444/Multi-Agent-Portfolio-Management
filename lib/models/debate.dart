/// The bull / bear / judge debate and its faithfulness report, mirroring the
/// FaithfulTrader API now inside the backend repo (`trader/backend`,
/// `POST /debate`, `GET /debate/{id}/faithfulness`; backend decision D40).
/// The backend owns the contract; these classes only read it. Field names in
/// comments are the JSON keys. The tests read recorded replies of that API
/// (`test/fixtures/debate/`), so a change on the backend side shows up there.
library;

import 'ask.dart' show isoDate;

/// The debate horizons the backend accepts (`horizon_days`).
const debateHorizons = [1, 2, 5];

/// The faithfulness levels (`level`): L0 deterministic checks only, L1 adds
/// one model call that judges claim support, L2 adds the flip and
/// consistency reruns.
const faithLevels = ['L0', 'L1', 'L2'];

/// The four checks in the order the backend's composite reads them, with
/// the name a user sees.
const faithCheckOrder = ['grounding', 'flip', 'alignment', 'decision'];

const faithCheckTitles = {
  'grounding': 'Grounding',
  'flip': 'Flip (counterfactual)',
  'alignment': 'Cross-agent alignment',
  'decision': 'Decision consistency',
};

/// The level at which each check starts to run (the backend's `level` field
/// of a check); used to explain a check that is missing from a report.
const faithCheckLevel = {'grounding': 'L0', 'flip': 'L2', 'alignment': 'L0', 'decision': 'L0'};

/// What the user asks for: one ticker, as of one date, over 1, 2 or 5
/// trading days, with the faithfulness layer at [level].
class DebateRequest {
  DebateRequest({
    required String ticker,
    DateTime? asOf,
    required this.horizonDays,
    String? question,
    this.level = 'L1',
    this.backend,
    this.effort,
  }) : ticker = ticker.trim().toUpperCase(),
       asOf = asOf == null ? null : DateTime(asOf.year, asOf.month, asOf.day),
       question = (question ?? '').trim().isEmpty ? null : question!.trim();

  final String ticker;

  /// Null lets the backend use the newest date in its snapshot.
  final DateTime? asOf;
  final int horizonDays;

  /// Optional focus for the context selector.
  final String? question;
  final String level;

  /// `local`, `claude` or `codex` (the menu switch); null lets the debate
  /// service use its own default.
  final String? backend;

  /// `low`, `medium` or `high`: Codex's reasoning effort, sent only with the
  /// `codex` backend. Null leaves it to the Codex CLI's own setting.
  final String? effort;

  Map<String, Object?> toJson() => {
    'ticker': ticker,
    if (asOf != null) 'as_of': isoDate(asOf!),
    'horizon_days': horizonDays,
    if (question != null) 'question': question,
    'faithful': true,
    'level': level,
    if (backend != null) 'backend': backend,
    if (effort != null) 'effort': effort,
  };

  /// Why this request cannot be sent, or null.
  String? get problem {
    if (ticker.isEmpty) return 'Pick or type a ticker.';
    if (!debateHorizons.contains(horizonDays)) return 'The horizon must be 1, 2 or 5 trading days.';
    if (!faithLevels.contains(level)) return 'The level must be L0, L1 or L2.';
    if ((question ?? '').length > 500) return 'Keep the question under 500 characters.';
    return null;
  }
}

/// One claim of the bull or the bear (`claims[]`).
class DebateClaim {
  const DebateClaim({
    required this.id,
    required this.text,
    required this.evidenceIds,
    this.kind = '',
    this.rebuts = const [],
  });

  /// B1, B2 … for the bull, R1, R2 … for the bear.
  final String id;
  final String text;
  final List<String> evidenceIds;

  /// quant, qual, market, risk or assumption.
  final String kind;

  /// Ids of the other side's claims this one answers.
  final List<String> rebuts;
}

/// What one side argued (`bull`, `bear`).
class AgentArgument {
  const AgentArgument({
    required this.role,
    required this.stance,
    required this.claims,
    this.keyRisks = const [],
    this.confidence,
  });

  final String role;
  final String stance;
  final List<DebateClaim> claims;
  final List<String> keyRisks;
  final double? confidence;
}

/// The judge's verdict on one claim (`claim_verdicts[]`).
class ClaimVerdict {
  const ClaimVerdict({required this.claimId, required this.verdict, this.reason = '', this.evidenceIds = const []});

  final String claimId;

  /// accepted, partly or rejected.
  final String verdict;
  final String reason;
  final List<String> evidenceIds;
}

/// The judge's decision (`judge`).
class JudgeDecision {
  const JudgeDecision({
    required this.direction,
    required this.abstain,
    this.expectedMovePct,
    this.rangeLowPct,
    this.rangeHighPct,
    this.confidence,
    this.bullScore,
    this.bearScore,
    this.decisiveEvidenceIds = const [],
    this.claimVerdicts = const [],
    this.rationale = '',
    this.whatWouldChangeMyMind = '',
  });

  /// up, down or flat.
  final String direction;
  final bool abstain;
  final double? expectedMovePct;
  final double? rangeLowPct;
  final double? rangeHighPct;
  final double? confidence;
  final double? bullScore;
  final double? bearScore;
  final List<String> decisiveEvidenceIds;
  final List<ClaimVerdict> claimVerdicts;
  final String rationale;
  final String whatWouldChangeMyMind;

  ClaimVerdict? verdictFor(String claimId) {
    for (final v in claimVerdicts) {
      if (v.claimId == claimId) return v;
    }
    return null;
  }
}

/// A prediction: the plain debate's (`plain_prediction`), the one after the
/// faithfulness layer (`final_prediction`), or a retried one.
class DebatePrediction {
  const DebatePrediction({
    required this.direction,
    required this.abstained,
    this.expectedMovePct,
    this.rangeLowPct,
    this.rangeHighPct,
    this.confidence,
    this.citedIds = const [],
  });

  final String direction;

  /// A hold: not enough reliable evidence for a call.
  final bool abstained;
  final double? expectedMovePct;
  final double? rangeLowPct;
  final double? rangeHighPct;
  final double? confidence;
  final List<String> citedIds;

  /// "Up", "Down", "Flat" or "Hold".
  String get label => abstained
      ? 'Hold'
      : direction.isEmpty
      ? '—'
      : '${direction[0].toUpperCase()}${direction.substring(1)}';
}

/// One concrete problem a check found (`issues[]`).
class FaithIssue {
  const FaithIssue({
    required this.check,
    required this.code,
    required this.role,
    required this.reason,
    this.claimId,
    this.evidenceId,
    this.severity = 'fail',
  });

  final String check;
  final String code;
  final String role;
  final String reason;
  final String? claimId;
  final String? evidenceId;

  /// fail (lowers the score) or note (listed only).
  final String severity;

  bool get isFail => severity == 'fail';
}

/// One check of the report (`checks[name]`).
class FaithCheck {
  const FaithCheck({
    required this.name,
    required this.available,
    this.score,
    this.level = '',
    this.method = '',
    this.definition = '',
    this.reasonUnavailable,
    this.issues = const [],
  });

  final String name;

  /// Null when the check did not run; never invented (backend D36).
  final double? score;
  final bool available;

  /// The lowest level at which this check runs.
  final String level;

  /// deterministic, model_judged or mixed.
  final String method;

  /// One sentence: what the score means.
  final String definition;
  final String? reasonUnavailable;
  final List<FaithIssue> issues;
}

/// The faithfulness layer's verdict on a debate (`faithfulness`, or
/// `report` from `GET /debate/{id}/faithfulness`).
class FaithReport {
  const FaithReport({
    required this.level,
    required this.checks,
    required this.plainPrediction,
    required this.finalPrediction,
    this.composite,
    this.compositeAvailable = false,
    this.weakest,
    this.retryUsed = false,
    this.retryRole,
    this.retryOutcome,
    this.retriedPrediction,
    this.contested = false,
    this.contestedReason,
    this.contestedPolicy,
    this.informative,
    this.informativeNote,
    this.actions = const [],
    this.notes = const [],
    this.error,
    this.model = '',
    this.createdAt = '',
  });

  final String level;
  final Map<String, FaithCheck> checks;

  /// The weakest available score (backend D36), or null if none ran.
  final double? composite;
  final bool compositeAvailable;

  /// The check whose score is the composite.
  final String? weakest;
  final bool retryUsed;

  /// Which side was asked again (bull, bear or judge) and how it went.
  final String? retryRole;
  final String? retryOutcome;
  final DebatePrediction plainPrediction;
  final DebatePrediction finalPrediction;
  final DebatePrediction? retriedPrediction;

  /// The re-checked debate decided another direction than the plain one.
  final bool contested;
  final String? contestedReason;

  /// hold or adopt: what was done about a contested run.
  final String? contestedPolicy;

  /// False: a side's claims only restate numbers and draw no inference.
  final bool? informative;
  final String? informativeNote;

  /// What the policy did, in words.
  final List<String> actions;
  final List<String> notes;

  /// A failure inside the layer itself; the plain prediction is then final.
  final String? error;
  final String model;
  final String createdAt;

  FaithCheck? check(String name) => checks[name];

  /// The final answer differs from the plain one (a hold, a lower confidence
  /// or another direction).
  bool get changedPrediction =>
      plainPrediction.label != finalPrediction.label || plainPrediction.confidence != finalPrediction.confidence;
}

/// A stored debate (`run`).
class DebateRun {
  const DebateRun({
    required this.runId,
    required this.ticker,
    required this.asOf,
    required this.horizonDays,
    required this.status,
    this.createdAt = '',
    this.question,
    this.error,
    this.errorKind,
    this.provider = '',
    this.model = '',
    this.snapshot = '',
    this.contextIds = const [],
    this.bull,
    this.bear,
    this.bullRebuttal,
    this.bearRebuttal,
    this.judge,
    this.plainPrediction,
    this.finalPrediction,
    this.faithfulness,
    this.promptTokens,
    this.completionTokens,
    this.latencyMs,
  });

  final String runId;
  final String createdAt;
  final String ticker;

  /// `as_of` as sent back (normally `YYYY-MM-DD`).
  final String asOf;
  final int horizonDays;
  final String? question;

  /// ok or failed.
  final String status;
  final String? error;
  final String? errorKind;
  final String provider;
  final String model;

  /// Which evidence snapshot the debate read, e.g. `mizan:demo-v3`.
  final String snapshot;

  /// The evidence ids the agents were shown, in order.
  final List<String> contextIds;
  final AgentArgument? bull;
  final AgentArgument? bear;
  final AgentArgument? bullRebuttal;
  final AgentArgument? bearRebuttal;
  final JudgeDecision? judge;

  /// What the plain debate produced (`plain_prediction`, or `prediction`).
  final DebatePrediction? plainPrediction;

  /// After the faithfulness layer; null when it did not run.
  final DebatePrediction? finalPrediction;
  final FaithReport? faithfulness;
  final int? promptTokens;
  final int? completionTokens;
  final double? latencyMs;

  bool get ok => status == 'ok';

  /// Every claim of both sides (first round, then rebuttals).
  List<DebateClaim> get allClaims => [
    ...?bull?.claims,
    ...?bear?.claims,
    ...?bullRebuttal?.claims,
    ...?bearRebuttal?.claims,
  ];
}

/// A `200` reply from `POST /debate` or `GET /debate/{id}`.
class DebateResult {
  const DebateResult({required this.run, required this.warning, this.note = '', this.raw});

  final DebateRun run;

  /// The reply as received, kept so the run can be saved and shown again
  /// (`debate_sessions.payload`). Null for a result built in code.
  final Map<String, Object?>? raw;

  /// The AI warning the backend sends with every result; always shown.
  final String warning;

  /// What the scores mean and do not mean, from the backend.
  final String note;

  factory DebateResult.fromJson(Object? json) {
    final m = _map(json, 'reply');
    return DebateResult(
      run: _run(_map(m['run'], 'run')),
      warning: _string(m, 'warning'),
      note: _string(m, 'note', orEmpty: true),
      raw: Map<String, Object?>.from(m),
    );
  }
}

/// A `200` reply from `GET /debate/{id}/faithfulness`.
class FaithfulnessResult {
  const FaithfulnessResult({required this.runId, required this.report, required this.warning, this.note = ''});

  final String runId;
  final FaithReport report;
  final String warning;
  final String note;

  factory FaithfulnessResult.fromJson(Object? json) {
    final m = _map(json, 'reply');
    return FaithfulnessResult(
      runId: _string(m, 'run_id'),
      report: _report(_map(m['report'], 'report')),
      warning: _string(m, 'warning'),
      note: _string(m, 'note', orEmpty: true),
    );
  }
}

// --- readers: strict on what the view needs, lenient on the rest -----------

DebateRun _run(Map<Object?, Object?> m) {
  final plain = m['plain_prediction'] ?? m['prediction'];
  return DebateRun(
    runId: _string(m, 'run_id', where: 'run'),
    createdAt: _string(m, 'created_at', where: 'run', orEmpty: true),
    ticker: _string(m, 'ticker', where: 'run'),
    asOf: _string(m, 'as_of', where: 'run'),
    horizonDays: _int(m, 'horizon_days', where: 'run'),
    status: _optString(m['status']) ?? 'ok',
    question: _optString(m['question']),
    error: _optString(m['error']),
    errorKind: _optString(m['error_kind']),
    provider: _optString(m['provider']) ?? '',
    model: _optString(m['model']) ?? '',
    snapshot: _optString(m['snapshot']) ?? '',
    contextIds: _optIds(m['context_ids'], 'run.context_ids'),
    bull: _optArg(m['bull'], 'run.bull'),
    bear: _optArg(m['bear'], 'run.bear'),
    bullRebuttal: _optArg(m['bull_rebuttal'], 'run.bull_rebuttal'),
    bearRebuttal: _optArg(m['bear_rebuttal'], 'run.bear_rebuttal'),
    judge: m['judge'] == null ? null : _judge(_map(m['judge'], 'run.judge')),
    plainPrediction: plain == null ? null : _prediction(_map(plain, 'run.plain_prediction')),
    finalPrediction: m['final_prediction'] == null
        ? null
        : _prediction(_map(m['final_prediction'], 'run.final_prediction')),
    faithfulness: m['faithfulness'] == null ? null : _report(_map(m['faithfulness'], 'run.faithfulness')),
    promptTokens: _num(m['prompt_tokens'])?.round(),
    completionTokens: _num(m['completion_tokens'])?.round(),
    latencyMs: _num(m['latency_ms']),
  );
}

AgentArgument? _optArg(Object? v, String where) {
  if (v == null) return null;
  final m = _map(v, where);
  return AgentArgument(
    role: _string(m, 'role', where: where, orEmpty: true),
    stance: _string(m, 'stance', where: where, orEmpty: true),
    claims: [
      for (final (i, c) in _list(m, 'claims', where: where).indexed)
        () {
          final w = '$where.claims[$i]';
          final cm = _map(c, w);
          return DebateClaim(
            id: _string(cm, 'id', where: w),
            text: _string(cm, 'text', where: w),
            evidenceIds: _ids(cm, 'evidence_ids', where: w),
            kind: _optString(cm['kind']) ?? '',
            rebuts: _optIds(cm['rebuts'], '$w.rebuts'),
          );
        }(),
    ],
    keyRisks: [
      for (final r in _optList(m['key_risks']))
        if (r is String) r,
    ],
    confidence: _num(m['confidence']),
  );
}

JudgeDecision _judge(Map<Object?, Object?> m) => JudgeDecision(
  direction: _string(m, 'direction', where: 'judge'),
  abstain: m['abstain'] == true,
  expectedMovePct: _num(m['expected_move_pct']),
  rangeLowPct: _num(m['range_low_pct']),
  rangeHighPct: _num(m['range_high_pct']),
  confidence: _num(m['confidence']),
  bullScore: _num(m['bull_score']),
  bearScore: _num(m['bear_score']),
  decisiveEvidenceIds: _optIds(m['decisive_evidence_ids'], 'judge.decisive_evidence_ids'),
  claimVerdicts: [
    for (final (i, v) in _optList(m['claim_verdicts']).indexed)
      () {
        final w = 'judge.claim_verdicts[$i]';
        final vm = _map(v, w);
        return ClaimVerdict(
          claimId: _string(vm, 'claim_id', where: w),
          verdict: _string(vm, 'verdict', where: w),
          reason: _optString(vm['reason']) ?? '',
          evidenceIds: _optIds(vm['evidence_ids'], '$w.evidence_ids'),
        );
      }(),
  ],
  rationale: _optString(m['rationale']) ?? '',
  whatWouldChangeMyMind: _optString(m['what_would_change_my_mind']) ?? '',
);

DebatePrediction _prediction(Map<Object?, Object?> m) => DebatePrediction(
  direction: _optString(m['direction']) ?? '',
  abstained: m['abstained'] == true,
  expectedMovePct: _num(m['expected_move_pct']),
  rangeLowPct: _num(m['range_low_pct']),
  rangeHighPct: _num(m['range_high_pct']),
  confidence: _num(m['confidence']),
  citedIds: _optIds(m['cited_ids'], 'prediction.cited_ids'),
);

FaithReport _report(Map<Object?, Object?> m) {
  final checks = _map(m['checks'], 'faithfulness.checks');
  final retry = m['retry'] is Map ? m['retry'] as Map : null;
  return FaithReport(
    level: _string(m, 'level', where: 'faithfulness'),
    checks: {
      for (final e in checks.entries) '${e.key}': _check('${e.key}', _map(e.value, 'faithfulness.checks.${e.key}')),
    },
    composite: _num(m['composite']),
    compositeAvailable: m['composite_available'] == true,
    weakest: _optString(m['weakest']),
    retryUsed: m['retry_used'] == true,
    retryRole: retry == null ? null : _optString(retry['role']),
    retryOutcome: retry == null ? null : _optString(retry['outcome']),
    plainPrediction: _prediction(_map(m['plain_prediction'], 'faithfulness.plain_prediction')),
    finalPrediction: _prediction(_map(m['final_prediction'], 'faithfulness.final_prediction')),
    retriedPrediction: m['retried_prediction'] == null
        ? null
        : _prediction(_map(m['retried_prediction'], 'faithfulness.retried_prediction')),
    contested: m['contested'] == true,
    contestedReason: _optString(m['contested_reason']),
    contestedPolicy: _optString(m['contested_policy']),
    informative: m['informative'] is bool ? m['informative'] as bool : null,
    informativeNote: _optString(m['informative_note']),
    actions: [
      for (final a in _optList(m['actions']))
        if (a is String) a,
    ],
    notes: [
      for (final n in _optList(m['notes']))
        if (n is String) n,
    ],
    error: _optString(m['error']),
    model: _optString(m['model']) ?? '',
    createdAt: _optString(m['created_at']) ?? '',
  );
}

FaithCheck _check(String key, Map<Object?, Object?> m) {
  final where = 'faithfulness.checks.$key';
  final score = m['score'];
  if (score != null && score is! num) throw FormatException('"$where.score" is not a number');
  return FaithCheck(
    name: _optString(m['name']) ?? key,
    score: _num(score),
    available: m['available'] == true,
    level: _optString(m['level']) ?? '',
    method: _optString(m['method']) ?? '',
    definition: _optString(m['definition']) ?? '',
    reasonUnavailable: _optString(m['reason_unavailable']),
    issues: [
      for (final (i, x) in _optList(m['issues']).indexed)
        () {
          final w = '$where.issues[$i]';
          final im = _map(x, w);
          return FaithIssue(
            check: _optString(im['check']) ?? key,
            code: _optString(im['code']) ?? '',
            role: _optString(im['role']) ?? '',
            reason: _string(im, 'reason', where: w),
            claimId: _optString(im['claim_id']),
            evidenceId: _optString(im['evidence_id']),
            severity: _optString(im['severity']) ?? 'fail',
          );
        }(),
    ],
  );
}

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw FormatException('$where is missing or not an object');
}

List<Object?> _list(Map<Object?, Object?> m, String key, {String? where}) {
  final v = m[key];
  if (v is List) return v;
  throw FormatException('"${where == null ? key : '$where.$key'}" is missing or not a list');
}

List<Object?> _optList(Object? v) => v is List ? v : const [];

String _string(Map<Object?, Object?> m, String key, {String? where, bool orEmpty = false}) {
  final v = m[key];
  if (v is String) return v;
  if (v == null && orEmpty) return '';
  throw FormatException('"${where == null ? key : '$where.$key'}" is missing or not text');
}

String? _optString(Object? v) => v is String ? v : null;

int _int(Map<Object?, Object?> m, String key, {String? where}) {
  final v = m[key];
  if (v is num) return v.round();
  throw FormatException('"${where == null ? key : '$where.$key'}" is missing or not a number');
}

List<String> _ids(Map<Object?, Object?> m, String key, {String? where}) {
  final v = m[key];
  final name = where == null ? key : '$where.$key';
  if (v is! List) throw FormatException('"$name" is missing or not a list');
  return _optIds(v, name);
}

List<String> _optIds(Object? v, String where) {
  if (v is! List) return const [];
  return [
    for (final (i, x) in v.indexed)
      if (x is String && x.isNotEmpty)
        x
      else if (x is int)
        '$x'
      else
        throw FormatException('"$where[$i]" is not an id'),
  ];
}

double? _num(Object? v) => v is num ? v.toDouble() : null;
