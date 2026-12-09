/// The starter-portfolio advisor (plan F1): `POST /advise/starter` and
/// `GET /advise/jobs/{id}` on the debate service (trader D49,
/// docs/advisor/advisor-starter-api.md), and `GET /tickers/{t}/prices` for
/// dated prices. The backend owns the contract; these classes only read it.
///
/// Parsing is strict where the preview needs a field to be honest (every
/// pick's lots, price, price date and source; the AI warning; the job's
/// status): a missing one is a [FormatException] naming it, shown as
/// "Unexpected reply". Fields the preview only shows when present are read
/// leniently.
library;

import 'profile.dart';

part 'advice.dart';

/// The app's risk profile as the starter route accepts it: the app names
/// (`Conservative`, `Balanced`, `Growth`). The backend maps them to its own
/// (conservative / moderate / aggressive) in one place (trader B2).
String starterRiskName(RiskProfile p) => switch (p) {
      RiskProfile.conservative => 'Conservative',
      RiskProfile.balanced => 'Balanced',
      RiskProfile.growth => 'Growth',
    };

/// The backend's risk-level names, read back for display.
String riskLevelLabel(String level) => switch (level) {
      'conservative' || 'Conservative' => 'Conservative',
      'moderate' || 'Balanced' || 'balanced' => 'Balanced',
      'aggressive' || 'Growth' || 'growth' => 'Growth',
      _ => level,
    };

/// The body of `POST /advise/starter`. Unknown fields are refused by the
/// backend, so only the documented ones are sent.
class StarterRequest {
  StarterRequest({
    required this.amountPkr,
    required this.risk,
    required this.goal,
    required this.horizon,
    required this.experience,
    this.monthlyTopup,
    this.backend,
  });

  /// Built from the onboarding answers; null when one the route needs is
  /// missing.
  static StarterRequest? fromAnswers(RiskProfile risk, InvestorProfile a, {String? backend}) {
    if (!a.readyForStarter) return null;
    return StarterRequest(
      amountPkr: a.investableAmount!,
      risk: risk,
      goal: a.goal!,
      horizon: a.horizon!,
      experience: a.experience!,
      monthlyTopup: a.monthlyTopup,
      backend: backend,
    );
  }

  final double amountPkr;
  final RiskProfile risk;
  final InvestGoal goal;
  final InvestHorizon horizon;
  final InvestExperience experience;
  final double? monthlyTopup;

  /// `local`, `claude` or `codex` (the AI-models switch): who runs new debates
  /// and the explanation.
  final String? backend;

  /// The same request at another risk level ("for this preview only").
  StarterRequest withRisk(RiskProfile r) => StarterRequest(
        amountPkr: amountPkr,
        risk: r,
        goal: goal,
        horizon: horizon,
        experience: experience,
        monthlyTopup: monthlyTopup,
        backend: backend,
      );

  Map<String, Object?> toJson() => {
        'amount_pkr': amountPkr,
        'risk_level': starterRiskName(risk),
        'goal': goal.id,
        'horizon': horizon.id,
        'experience': experience.id,
        if (monthlyTopup != null) 'monthly_topup': monthlyTopup,
        if (backend != null) 'backend': backend,
      };

  /// Said before anything is sent.
  String? get problem {
    if (!amountPkr.isFinite || amountPkr <= 0) return 'Enter an amount to invest of more than zero.';
    final t = monthlyTopup;
    if (t != null && (!t.isFinite || t < 0)) return 'The monthly top-up cannot be negative.';
    return null;
  }
}

/// A reply of `POST /advise/starter` or `GET /advise/jobs/{id}`.
class StarterReply {
  const StarterReply({required this.job, required this.advice, this.reused, required this.warning, required this.raw});

  final AdviceJob job;

  /// The code answer while the job runs, the final one when it is done (also
  /// when it failed). Null only if the backend sent none.
  final StarterAdvice? advice;

  /// `running` when the same request found its job still running.
  final String? reused;

  /// The AI warning every reply carries.
  final String warning;

  /// The whole body, kept so an accepted proposal can be stored as sent.
  final Map<String, Object?> raw;

  factory StarterReply.fromJson(Object? json) {
    final m = _map(json, 'reply');
    final warning = _string(m, 'warning');
    if (warning.trim().isEmpty) throw const FormatException('"warning" is empty');
    final advice = m['advice'];
    return StarterReply(
      job: AdviceJob.fromJson(m['job']),
      advice: advice == null ? null : StarterAdvice.fromJson(advice),
      reused: _optString(m['reused']),
      warning: warning,
      raw: Map<String, Object?>.from(m.map((k, v) => MapEntry('$k', v))),
    );
  }
}

/// The background job that debates the picks and writes the explanation.
class AdviceJob {
  const AdviceJob({
    required this.jobId,
    required this.status,
    this.kind = '',
    this.stage = '',
    this.progress = '',
    this.step = 0,
    this.total = 0,
    this.error,
    this.errorKind,
    this.resetsAt,
    this.createdAt,
    this.updatedAt,
  });

  final String jobId;

  /// queued / running / done / failed.
  final String status;
  final String kind;

  /// queued / debates / rebuild / explanation / done / failed.
  final String stage;

  /// A sentence, for example "round 1: debate of FFC (2 of 8)".
  final String progress;
  final int step, total;
  final String? error, errorKind, resetsAt, createdAt, updatedAt;

  bool get isDone => status == 'done';
  bool get isFailed => status == 'failed';
  bool get finished => isDone || isFailed;

  factory AdviceJob.fromJson(Object? json) {
    final m = _map(json, 'job');
    final status = _string(m, 'status', where: 'job');
    if (!const {'queued', 'running', 'done', 'failed'}.contains(status)) {
      throw FormatException('"job.status" is "$status", not queued, running, done or failed');
    }
    return AdviceJob(
      jobId: _string(m, 'job_id', where: 'job'),
      status: status,
      kind: _optString(m['kind']) ?? '',
      stage: _optString(m['stage']) ?? '',
      progress: _optString(m['progress']) ?? '',
      step: _int(m['step']) ?? 0,
      total: _int(m['total']) ?? 0,
      error: _optString(m['error']),
      errorKind: _optString(m['error_kind']),
      resetsAt: _optString(m['resets_at']),
      createdAt: _optString(m['created_at']),
      updatedAt: _optString(m['updated_at']),
    );
  }
}

/// One stock the job looked at (a stored or new debate, or none).
class AdviceDebate {
  const AdviceDebate({
    required this.ticker,
    this.inPlan = false,
    this.source = '',
    this.runId,
    this.reason = '',
    this.level,
    this.horizonDays,
    this.direction,
    this.confidence,
    this.contested,
    this.abstained,
    this.composite,
    this.passed,
    this.problem,
  });

  final String ticker;
  final bool inPlan;

  /// stored / new / none.
  final String source;
  final String? runId;
  final String reason;
  final String? level;
  final int? horizonDays;
  final String? direction;
  final double? confidence;
  final bool? contested, abstained;
  final double? composite;

  /// Rule 6; null without a debate.
  final bool? passed;
  final String? problem;
}

/// A pick that left the plan by a rule-6 swap.
class AdviceSwap {
  const AdviceSwap({required this.ticker, required this.reason, this.rank, this.runId, this.replacedBy});

  final String ticker;
  final String reason;
  final int? rank;
  final String? runId;

  /// Null: no candidate was left.
  final String? replacedBy;
}

/// A ticker and why (not-debated picks, picks that left the plan, skips).
class TickerReason {
  const TickerReason({required this.ticker, required this.reason, this.rank, this.rule});

  final String ticker;
  final String reason;
  final int? rank;
  final String? rule;
}

/// The explanation's provenance: written by the model and checked by code,
/// or the template built by code.
class ExplanationDetail {
  const ExplanationDetail({
    this.note = '',
    this.citedIds = const [],
    this.checkPassed,
    this.problems = const [],
    this.modelProblems = const [],
    this.modelError,
    this.provider = '',
    this.model = '',
  });

  final String note;
  final List<String> citedIds;
  final bool? checkPassed;
  final List<String> problems;

  /// Why the model's text was rejected, when it was.
  final List<String> modelProblems;
  final String? modelError;
  final String provider, model;

  factory ExplanationDetail.fromJson(Object? json) {
    if (json is! Map) return const ExplanationDetail();
    final check = json['check'] is Map ? json['check'] as Map : const {};
    final modelCheck = json['model_check'] is Map ? json['model_check'] as Map : const {};
    return ExplanationDetail(
      note: _optString(json['note']) ?? '',
      citedIds: _stringList(json['cited_ids']),
      checkPassed: check['passed'] is bool ? check['passed'] as bool : null,
      problems: _stringList(check['problems']),
      modelProblems: _stringList(modelCheck['problems']),
      modelError: _optString(json['model_error']),
      provider: _optString(json['provider']) ?? '',
      model: _optString(json['model']) ?? '',
    );
  }
}

/// `advice` of a starter reply.
class StarterAdvice {
  const StarterAdvice({
    required this.adviceId,
    required this.stage,
    required this.plan,
    required this.aiWarning,
    required this.somePicksWillLose,
    this.asOf = '',
    this.riskLevel = '',
    this.debates = const [],
    this.debatedPicks = const [],
    this.notDebatedPicks = const [],
    this.swaps = const [],
    this.leftPlan = const [],
    this.newDebates = 0,
    this.storedDebates = 0,
    this.maxNewDebates = 0,
    this.debateLevel = '',
    this.debateHorizonDays,
    this.debateNote = '',
    this.modelNote,
    this.explanation,
    this.explanationSource,
    this.explanationDetail = const ExplanationDetail(),
  });

  final String adviceId;

  /// `code` (the first answer) or `final`.
  final String stage;
  final StarterPlan plan;

  /// The request as the backend understood it.
  final String asOf, riskLevel;
  final List<AdviceDebate> debates;
  final List<String> debatedPicks;
  final List<TickerReason> notDebatedPicks;
  final List<AdviceSwap> swaps;
  final List<TickerReason> leftPlan;
  final int newDebates, storedDebates, maxNewDebates;
  final String debateLevel;
  final int? debateHorizonDays;
  final String debateNote;
  final String? modelNote;

  /// Null on the code answer: the explanation is written at the end.
  final String? explanation;

  /// `model` or `template`.
  final String? explanationSource;
  final ExplanationDetail explanationDetail;
  final String aiWarning, somePicksWillLose;

  bool get isFinal => stage == 'final';

  AdviceDebate? debateFor(String ticker) {
    for (final d in debates) {
      if (d.ticker == ticker) return d;
    }
    return null;
  }

  factory StarterAdvice.fromJson(Object? json) {
    final m = _map(json, 'advice');
    final request = m['request'] is Map ? m['request'] as Map : const {};
    final warning = _string(m, 'ai_warning', where: 'advice');
    if (warning.trim().isEmpty) throw const FormatException('"advice.ai_warning" is empty');
    return StarterAdvice(
      adviceId: _string(m, 'advice_id', where: 'advice'),
      stage: _string(m, 'stage', where: 'advice'),
      plan: StarterPlan.fromJson(m['plan'], where: 'advice.plan'),
      aiWarning: warning,
      somePicksWillLose: _string(m, 'some_picks_will_lose', where: 'advice'),
      asOf: _optString(request['as_of']) ?? '',
      riskLevel: _optString(request['risk_level']) ?? '',
      debates: [
        for (final d in _list(m['debates']))
          if (d is Map)
            AdviceDebate(
              ticker: '${d['ticker']}',
              inPlan: d['in_plan'] == true,
              source: _optString(d['source']) ?? '',
              runId: _optString(d['run_id']),
              reason: _optString(d['reason']) ?? '',
              level: _optString(d['level']),
              horizonDays: _int(d['horizon_days']),
              direction: _optString(d['direction']),
              confidence: _num(d['confidence']),
              contested: d['contested'] is bool ? d['contested'] as bool : null,
              abstained: d['abstained'] is bool ? d['abstained'] as bool : null,
              composite: _num(d['composite']),
              passed: d['passed'] is bool ? d['passed'] as bool : null,
              problem: _optString(d['problem']),
            ),
      ],
      debatedPicks: _stringList(m['debated_picks']),
      notDebatedPicks: _reasons(m['not_debated_picks']),
      swaps: _swaps(m['swaps']),
      leftPlan: _reasons(m['left_plan']),
      newDebates: _int(m['new_debates']) ?? 0,
      storedDebates: _int(m['stored_debates']) ?? 0,
      maxNewDebates: _int(m['max_new_debates']) ?? 0,
      debateLevel: _optString(m['debate_level']) ?? '',
      debateHorizonDays: _int(m['debate_horizon_days']),
      debateNote: _optString(m['debate_note']) ?? '',
      modelNote: _optString(m['model_note']),
      explanation: _optString(m['explanation']),
      explanationSource: _optString(m['explanation_source']),
      explanationDetail: ExplanationDetail.fromJson(m['explanation_detail']),
    );
  }
}

/// The fee estimate for one pick's purchase.
class PickFees {
  const PickFees({required this.totalPkr, this.note = ''});

  final double totalPkr;

  /// "fee rates are defaults TO CONFIRM with your broker; ..."
  final String note;
}

/// The debate a pick rests on, when it has one.
class PickDebate {
  const PickDebate({this.direction, this.confidence, this.contested, this.abstained, this.composite, this.runId, this.asOf});

  final String? direction;
  final double? confidence;
  final bool? contested, abstained;
  final double? composite;
  final String? runId, asOf;
}

/// One stock of a plan.
class StarterPick {
  const StarterPick({
    required this.ticker,
    required this.name,
    required this.lots,
    required this.lotSize,
    required this.pricePkr,
    required this.priceDate,
    required this.priceSource,
    required this.valuePkr,
    required this.costPkr,
    required this.weight,
    required this.fees,
    required this.status,
    this.lotSizeStatus = '',
    this.shares,
    this.rank,
    this.overallScore,
    this.sectorProxy = '',
    this.targetWeight,
    this.why = '',
    this.scorecardId,
    this.rules = const [],
    this.evidenceDepth = '',
    this.debate,
  });

  final String ticker, name;
  final int lots, lotSize;

  /// "assumed" when the lot size is a setting, not checked per ticker.
  final String lotSizeStatus;

  /// As the backend counted them; [quantity] is the app's own count.
  final int? shares;
  final double pricePkr;

  /// `YYYY-MM-DD`: the close the price is from.
  final String priceDate;
  final String priceSource;
  final double valuePkr, costPkr;

  /// Share of the whole amount.
  final double weight;
  final double? targetWeight;
  final PickFees fees;

  /// debated / not_yet_debated.
  final String status;
  final int? rank;
  final double? overallScore;
  final String sectorProxy;
  final String why;
  final String? scorecardId;
  final List<String> rules;

  /// full_text / titles_only / prices_only.
  final String evidenceDepth;
  final PickDebate? debate;

  /// Shares to hold: lots times the lot size.
  int get quantity => lots * lotSize;
  bool get lotSizeAssumed => lotSizeStatus == 'assumed';
  bool get debated => status == 'debated';

  factory StarterPick.fromJson(Object? json, String where) {
    final m = _map(json, where);
    final fees = _map(m['fees'], '$where.fees');
    final why = m['why'] is Map ? m['why'] as Map : const {};
    final d = m['debate'];
    final pick = StarterPick(
      ticker: _string(m, 'ticker', where: where),
      name: _optString(m['name']) ?? '',
      lots: _requiredInt(m, 'lots', where),
      lotSize: _requiredInt(m, 'lot_size', where),
      lotSizeStatus: _optString(m['lot_size_status']) ?? '',
      shares: _int(m['shares']),
      pricePkr: _requiredNum(m, 'price_pkr', where),
      priceDate: _date(m, 'price_date', where),
      priceSource: _string(m, 'price_source', where: where),
      valuePkr: _requiredNum(m, 'value_pkr', where),
      costPkr: _requiredNum(m, 'cost_pkr', where),
      weight: _requiredNum(m, 'weight', where),
      targetWeight: _num(m['target_weight']),
      fees: PickFees(totalPkr: _requiredNum(fees, 'total_pkr', '$where.fees'), note: _optString(fees['note']) ?? ''),
      status: _optString(m['status']) ?? '',
      rank: _int(m['rank']),
      overallScore: _num(m['overall_score']),
      sectorProxy: _optString(m['sector_proxy']) ?? '',
      why: _optString(why['text']) ?? '',
      scorecardId: _optString(why['scorecard_id']),
      rules: _stringList(why['rules']),
      evidenceDepth: _optString(m['evidence_depth']) ?? '',
      debate: d is Map
          ? PickDebate(
              direction: _optString(d['direction']),
              confidence: _num(d['confidence']),
              contested: d['contested'] is bool ? d['contested'] as bool : null,
              abstained: d['abstained'] is bool ? d['abstained'] as bool : null,
              composite: _num(d['composite']),
              runId: _optString(d['run_id']),
              asOf: _optString(d['as_of']),
            )
          : null,
    );
    if (pick.lots <= 0 || pick.lotSize <= 0) throw FormatException('"$where" has no lots to buy');
    if (pick.pricePkr <= 0) throw FormatException('"$where.price_pkr" is not a price');
    return pick;
  }
}

/// Where the cash of a plan goes.
class PlanCash {
  const PlanCash({
    required this.totalPkr,
    this.reservePkr = 0,
    this.unallocatedByCapsPkr = 0,
    this.unallocatedPct = 0,
    this.unallocatedNote,
    this.lotRoundingPkr = 0,
    this.heldForVolatilityPkr = 0,
  });

  final double totalPkr, reservePkr, unallocatedByCapsPkr, unallocatedPct, lotRoundingPkr, heldForVolatilityPkr;

  /// Why some cash could not be placed, when some could not.
  final String? unallocatedNote;
}

/// The plan's risk against the user's band.
class PlanRisk {
  const PlanRisk({
    this.volatilityPct,
    this.worstDrawdownPct,
    this.days,
    this.firstDate = '',
    this.lastDate = '',
    this.source = '',
    this.method = '',
    this.bandLabel = '',
    this.bandText = '',
    this.bandReason = '',
    this.volLow,
    this.volHigh,
    this.drawdownLow,
    this.drawdownHigh,
    this.bandNote = '',
  });

  final double? volatilityPct, worstDrawdownPct;
  final int? days;
  final String firstDate, lastDate, source, method;

  /// fits / below / above.
  final String bandLabel;

  /// "Fits your risk", "Below your risk" or "Above your risk".
  final String bandText;
  final String bandReason;
  final double? volLow, volHigh, drawdownLow, drawdownHigh;
  final String bandNote;

  factory PlanRisk.fromJson(Map<Object?, Object?> m) {
    final band = m['band'] is Map ? m['band'] as Map : const {};
    final limits = band['band'] is Map ? band['band'] as Map : const {};
    return PlanRisk(
      volatilityPct: _num(m['volatility_pct']),
      worstDrawdownPct: _num(m['worst_drawdown_1y_pct']),
      days: _int(m['days']),
      firstDate: _optString(m['first_date']) ?? '',
      lastDate: _optString(m['last_date']) ?? '',
      source: _optString(m['source']) ?? '',
      method: _optString(m['method']) ?? '',
      bandLabel: _optString(band['label']) ?? '',
      bandText: _optString(band['text']) ?? '',
      bandReason: _optString(band['reason']) ?? '',
      volLow: _num(limits['vol_low']),
      volHigh: _num(limits['vol_high']),
      drawdownLow: _num(limits['drawdown_low']),
      drawdownHigh: _num(limits['drawdown_high']),
      bandNote: _optString(limits['note']) ?? '',
    );
  }
}

/// The 80 % range of resampled outcomes over the horizon, fees included.
class PlanOutcomes {
  const PlanOutcomes({
    this.p10Pct,
    this.p90Pct,
    this.meanPct,
    this.medianPct,
    this.shareLoss,
    this.daysSimulated,
    this.firstDate = '',
    this.lastDate = '',
    this.source = '',
    this.note = '',
  });

  final double? p10Pct, p90Pct, meanPct, medianPct;

  /// 0-1: the share of resampled outcomes that lost money.
  final double? shareLoss;
  final int? daysSimulated;
  final String firstDate, lastDate, source, note;

  factory PlanOutcomes.fromJson(Map<Object?, Object?> m) => PlanOutcomes(
        p10Pct: _num(m['p10_pct']),
        p90Pct: _num(m['p90_pct']),
        meanPct: _num(m['mean_pct']),
        medianPct: _num(m['median_pct']),
        shareLoss: _num(m['share_loss']),
        daysSimulated: _int(m['days_simulated']),
        firstDate: _optString(m['first_date']) ?? '',
        lastDate: _optString(m['last_date']) ?? '',
        source: _optString(m['source']) ?? '',
        note: _optString(m['note']) ?? '',
      );
}

/// A suggested buying step for beginners (shown, never executed).
class Tranche {
  const Tranche({required this.label, this.costPkr, this.feesPkr, this.note = '', this.items = 0});

  final String label;
  final double? costPkr, feesPkr;
  final String note;
  final int items;
}

/// A family of the score the data could not cover.
class NotScored {
  const NotScored({required this.family, required this.reason});

  final String family, reason;
}

/// A stock scored by code but outside the debate universe: never a pick.
class ScoredNotDebated {
  const ScoredNotDebated({required this.ticker, this.label = '', this.scorecardId, this.overallScore});

  final String ticker, label;
  final String? scorecardId;
  final double? overallScore;
}

/// A plan built by code (`StarterPlan`, advisor-starter.md section 2).
class StarterPlan {
  const StarterPlan({
    required this.asOf,
    required this.riskLevel,
    required this.amountPkr,
    required this.priceSource,
    required this.picks,
    required this.cash,
    required this.aiWarning,
    required this.somePicksWillLose,
    required this.recommended,
    this.planId = '',
    this.goal = '',
    this.horizon = '',
    this.experience = '',
    this.status = '',
    this.isFinal = false,
    this.toDebate = const [],
    this.nPositionsTarget,
    this.minPositionPkr,
    this.investedPkr = 0,
    this.totalFeesPkr = 0,
    this.cashLeftPkr = 0,
    this.weightsMethod = '',
    this.risk,
    this.outcomes,
    this.tranches = const [],
    this.swaps = const [],
    this.skips = const [],
    this.scoredNotDebated = const [],
    this.notScored = const [],
    this.assumptions = const [],
    this.notes = const [],
    this.variants = const {},
    this.variantNotes = const [],
    this.notRecommendedReason,
    this.bandSwapNote,
    this.volRetryNote,
  });

  final String planId, asOf, riskLevel, goal, horizon, experience;
  final double amountPkr;
  final String priceSource;

  /// preliminary (some pick has no passing debate) or final.
  final String status;
  final bool isFinal;
  final List<String> toDebate;
  final List<StarterPick> picks;
  final int? nPositionsTarget;
  final double? minPositionPkr;
  final double investedPkr, totalFeesPkr, cashLeftPkr;
  final PlanCash cash;
  final String weightsMethod;
  final PlanRisk? risk;
  final PlanOutcomes? outcomes;
  final List<Tranche> tranches;
  final List<AdviceSwap> swaps;
  final List<TickerReason> skips;
  final List<ScoredNotDebated> scoredNotDebated;
  final List<NotScored> notScored;
  final List<String> assumptions, notes;

  /// `safer` and `riskier`: the same code one risk step either side. Empty
  /// inside a variant.
  final Map<String, StarterPlan> variants;
  final List<String> variantNotes;
  final bool recommended;
  final String? notRecommendedReason;
  final String? bandSwapNote, volRetryNote;
  final String aiWarning, somePicksWillLose;

  StarterPlan? get safer => variants['safer'];
  StarterPlan? get riskier => variants['riskier'];

  /// Every pick's price date, so the preview can say which closes it used.
  Set<String> get priceDates => {for (final p in picks) p.priceDate};

  factory StarterPlan.fromJson(Object? json, {required String where}) {
    final m = _map(json, where);
    final warning = _string(m, 'ai_warning', where: where);
    if (warning.trim().isEmpty) throw FormatException('"$where.ai_warning" is empty');
    final cash = m['cash'] is Map ? m['cash'] as Map : const {};
    final variants = m['variants'] is Map ? m['variants'] as Map : const {};
    final picksRaw = m['picks'];
    if (picksRaw is! List) throw FormatException('"$where.picks" is missing or not a list');
    return StarterPlan(
      planId: _optString(m['plan_id']) ?? '',
      asOf: _string(m, 'as_of', where: where),
      riskLevel: _optString(m['risk_level']) ?? '',
      goal: _optString(m['goal']) ?? '',
      horizon: _optString(m['horizon']) ?? '',
      experience: _optString(m['experience']) ?? '',
      amountPkr: _requiredNum(m, 'amount_pkr', where),
      priceSource: _optString(m['price_source']) ?? '',
      status: _optString(m['status']) ?? '',
      isFinal: m['final'] == true,
      toDebate: _stringList(m['to_debate']),
      picks: [for (final (i, p) in picksRaw.indexed) StarterPick.fromJson(p, '$where.picks[$i]')],
      nPositionsTarget: _int(m['n_positions_target']),
      minPositionPkr: _num(m['min_position_pkr']),
      investedPkr: _num(m['invested_pkr']) ?? 0,
      totalFeesPkr: _num(m['total_fees_pkr']) ?? 0,
      cashLeftPkr: _num(m['cash_left_pkr']) ?? 0,
      cash: PlanCash(
        totalPkr: _num(cash['total_pkr']) ?? _num(m['cash_left_pkr']) ?? 0,
        reservePkr: _num(cash['reserve_pkr']) ?? 0,
        unallocatedByCapsPkr: _num(cash['unallocated_by_caps_pkr']) ?? 0,
        unallocatedPct: _num(cash['unallocated_pct']) ?? 0,
        unallocatedNote: _optString(cash['unallocated_note']),
        lotRoundingPkr: _num(cash['lot_rounding_pkr']) ?? 0,
        heldForVolatilityPkr: _num(cash['held_for_volatility_pkr']) ?? 0,
      ),
      weightsMethod: _optString(m['weights_method']) ?? '',
      risk: m['risk'] is Map ? PlanRisk.fromJson(m['risk'] as Map) : null,
      outcomes: m['outcomes'] is Map ? PlanOutcomes.fromJson(m['outcomes'] as Map) : null,
      tranches: [
        for (final t in _list(m['tranches']))
          if (t is Map)
            Tranche(
              label: _optString(t['label']) ?? '',
              costPkr: _num(t['cost_pkr']),
              feesPkr: _num(t['fees_pkr']),
              note: _optString(t['note']) ?? '',
              items: t['items'] is List ? (t['items'] as List).length : 0,
            ),
      ],
      swaps: _swaps(m['swaps']),
      skips: _reasons(m['skips']),
      scoredNotDebated: [
        for (final s in _list(m['scored_not_debated']))
          if (s is Map)
            ScoredNotDebated(
              ticker: '${s['ticker']}',
              label: _optString(s['label']) ?? '',
              scorecardId: _optString(s['scorecard_id']),
              overallScore: _num(s['overall_score']),
            ),
      ],
      notScored: [
        for (final n in _list(m['not_scored']))
          if (n is Map) NotScored(family: '${n['family']}', reason: _optString(n['reason']) ?? ''),
      ],
      assumptions: _stringList(m['assumptions']),
      notes: _stringList(m['notes']),
      variants: {
        for (final e in variants.entries)
          if (e.value is Map && (e.value as Map)['picks'] is List)
            '${e.key}': StarterPlan.fromJson(e.value, where: '$where.variants.${e.key}'),
      },
      variantNotes: _stringList(m['variant_notes']),
      recommended: m['recommended'] is bool ? m['recommended'] as bool : true,
      notRecommendedReason: _optString(m['not_recommended_reason']),
      bandSwapNote: _note(m['band_swap']),
      volRetryNote: _note(m['vol_retry']),
      aiWarning: warning,
      somePicksWillLose: _string(m, 'some_picks_will_lose', where: where),
    );
  }
}

/// `GET /tickers/{ticker}/prices` on the debate service: unadjusted daily
/// closes from its snapshot, with where they came from.
class TickerPrices {
  const TickerPrices({required this.ticker, required this.source, required this.rows, this.snapshot = '', this.sourceUrl, this.note = ''});

  final String ticker;

  /// Which feed the snapshot used for this stock (for example psxdata).
  final String source;
  final String snapshot;
  final String? sourceUrl;
  final String note;

  /// Oldest first, as sent.
  final List<PriceClose> rows;

  /// The newest close, or null when there is none.
  PriceClose? get latest {
    PriceClose? best;
    for (final r in rows) {
      if (best == null || r.date.compareTo(best.date) > 0) best = r;
    }
    return best;
  }

  factory TickerPrices.fromJson(Object? json) {
    final m = _map(json, 'prices');
    final rows = m['rows'];
    if (rows is! List) throw const FormatException('"rows" is missing or not a list');
    return TickerPrices(
      ticker: _string(m, 'ticker'),
      source: _string(m, 'source'),
      snapshot: _optString(m['snapshot']) ?? '',
      sourceUrl: _optString(m['source_url']),
      note: _optString(m['note']) ?? '',
      rows: [
        for (final (i, r) in rows.indexed)
          if (r is Map) PriceClose(date: _date(r, 'date', 'rows[$i]'), close: _requiredNum(r, 'close', 'rows[$i]')),
      ],
    );
  }
}

class PriceClose {
  const PriceClose({required this.date, required this.close});

  /// `YYYY-MM-DD`.
  final String date;
  final double close;
}

// --- readers ------------------------------------------------------------------

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw FormatException('"$where" is missing or not an object');
}

List<Object?> _list(Object? v) => v is List ? v : const [];

String _string(Map<Object?, Object?> m, String key, {String? where}) {
  final v = m[key];
  if (v is String) return v;
  throw FormatException('"${where == null ? key : '$where.$key'}" is missing or not text');
}

String? _optString(Object? v) => v is String && v.isNotEmpty ? v : null;

double? _num(Object? v) => v is num ? v.toDouble() : null;

int? _int(Object? v) => v is int ? v : (v is num && v == v.roundToDouble() ? v.toInt() : null);

double _requiredNum(Map<Object?, Object?> m, String key, String where) {
  final v = m[key];
  if (v is num && v.isFinite) return v.toDouble();
  throw FormatException('"$where.$key" is missing or not a number');
}

int _requiredInt(Map<Object?, Object?> m, String key, String where) =>
    _int(m[key]) ?? (throw FormatException('"$where.$key" is missing or not a whole number'));

final _isoDay = RegExp(r'^\d{4}-\d{2}-\d{2}');

/// A `YYYY-MM-DD` day (a longer ISO timestamp keeps only its day).
String _date(Map<Object?, Object?> m, String key, String where) {
  final v = m[key];
  if (v is String && _isoDay.hasMatch(v)) return v.substring(0, 10);
  throw FormatException('"$where.$key" is missing or not a date');
}

List<String> _stringList(Object? v) => [for (final x in _list(v)) if (x != null) '$x'];

List<TickerReason> _reasons(Object? v) => [
      for (final r in _list(v))
        if (r is Map)
          TickerReason(
            ticker: '${r['ticker']}',
            reason: _optString(r['reason']) ?? '',
            rank: _int(r['rank']),
            rule: _optString(r['rule']),
          ),
    ];

List<AdviceSwap> _swaps(Object? v) => [
      for (final s in _list(v))
        if (s is Map)
          AdviceSwap(
            ticker: '${s['ticker']}',
            reason: _optString(s['reason']) ?? '',
            rank: _int(s['rank']),
            runId: _optString(s['run_id']),
            replacedBy: _optString(s['replaced_by']),
          ),
    ];

/// A note object (band swap, volatility retry) as one line, or null.
String? _note(Object? v) {
  if (v == null) return null;
  if (v is String) return v.isEmpty ? null : v;
  if (v is Map) {
    for (final k in const ['text', 'reason', 'note']) {
      final s = _optString(v[k]);
      if (s != null) return s;
    }
    return v.entries.map((e) => '${e.key}: ${e.value}').join('; ');
  }
  return '$v';
}

/// A starter portfolio the user accepted (`portfolio_proposals`, D20): the
/// request the app sent and the backend's whole reply, stored as sent.
class SavedProposal {
  const SavedProposal({
    this.id,
    required this.request,
    required this.reply,
    required this.accepted,
    this.acceptedAt,
    this.createdAt,
  });

  final String? id;
  final Map<String, Object?> request;
  final Map<String, Object?> reply;
  final bool accepted;
  final DateTime? acceptedAt;
  final DateTime? createdAt;
}

/// One stock of "Load PSX demo stocks" (D21), with where its price came from.
class PsxDemoStock {
  const PsxDemoStock({
    required this.ticker,
    required this.name,
    required this.quantity,
    required this.price,
    required this.priceDate,
    required this.source,
    required this.fromBackend,
    this.fallbackReason,
  });

  final String ticker, name;

  /// Shares, fixed (the demo portfolio's quantity).
  final double quantity;

  /// PKR per share.
  final double price;

  /// The close the price is from (backend), or the demo data's date.
  final DateTime priceDate;

  /// The debate service's source and snapshot, or the demo label.
  final String source;

  /// True: a dated close from the debate service. False: the demo data's
  /// value, labelled as demo.
  final bool fromBackend;

  /// Why the demo value was used, when it was.
  final String? fallbackReason;

  double get value => (quantity * price * 100).roundToDouble() / 100;
}
