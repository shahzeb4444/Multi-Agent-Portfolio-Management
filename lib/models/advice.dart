part of 'advisor.dart';

/// ---------------------------------------------------------------------------
/// Q2 and Q3 of the advisor (plan F2): `POST /advise/stock` (trader D50,
/// docs/advisor/advisor-stock.md) and `POST /advise/portfolio` with its
/// "check these too" route (trader D52, docs/advisor/advisor-portfolio.md).
/// Both are followed through `GET /advise/jobs/{id}`, like the starter.
///
/// The backend owns the contract; these classes only read it. Strict where the
/// screen needs a field to stay honest (every trade's lots, price, its date and
/// source, its fees; the AI warning; the job's status; each option's id and
/// title): a missing one is a [FormatException] naming it, shown as
/// "Unexpected reply". Fields shown only when present are read leniently.
/// ---------------------------------------------------------------------------

/// One holding as sent to the advisor: a PSX ticker, whole lots and the
/// average cost per share.
class AdvisedHoldingIn {
  const AdvisedHoldingIn({required this.ticker, required this.lots, required this.avgCostPkr});

  final String ticker;
  final int lots;
  final double avgCostPkr;

  Map<String, Object?> toJson() => {'ticker': ticker, 'lots': lots, 'avg_cost_pkr': avgCostPkr};
}

/// The body of `POST /advise/stock` (Q2). Unknown fields are refused by the
/// backend, so only the documented ones are sent.
class StockAdviceRequest {
  const StockAdviceRequest({
    required this.ticker,
    required this.risk,
    required this.goal,
    required this.horizon,
    this.holdings = const [],
    this.cashPkr = 0,
    this.newCashPkr = 0,
    this.backend,
  });

  final String ticker;

  /// For this question only (D23): may differ from the profile's.
  final RiskProfile risk;

  /// A goal id the route accepts (`growth`, `income`, `stability`, `preserve`).
  final String goal;
  final InvestHorizon horizon;
  final List<AdvisedHoldingIn> holdings;
  final double cashPkr, newCashPkr;
  final String? backend;

  Map<String, Object?> toJson() => {
        'ticker': ticker.trim().toUpperCase(),
        'horizon': horizon.id,
        'risk_level': starterRiskName(risk),
        'goal': goal,
        'holdings': [for (final h in holdings) h.toJson()],
        'cash_pkr': cashPkr,
        'new_cash_pkr': newCashPkr,
        if (backend != null) 'backend': backend,
      };

  /// Said before anything is sent.
  String? get problem {
    final t = ticker.trim();
    if (t.isEmpty) return 'Pick or type the stock to ask about.';
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9.\-]{0,11}$').hasMatch(t)) return 'Use a PSX ticker: letters, digits, "." or "-".';
    if (goal.isEmpty) return 'Pick a goal for this question.';
    if (!newCashPkr.isFinite || newCashPkr < 0) return 'New cash cannot be negative.';
    if (holdings.isEmpty && newCashPkr <= 0 && cashPkr <= 0) {
      return 'The service needs something to work with: enter new cash, or add the PSX ticker to the stocks you hold.';
    }
    return null;
  }
}

/// The body of `POST /advise/portfolio` (Q3). Risk level, goal and horizon may
/// be left out: the backend then answers with the questions it needs.
class PortfolioAdviceRequest {
  const PortfolioAdviceRequest({
    this.holdings = const [],
    this.cashPkr = 0,
    this.newCashPkr = 0,
    this.riskLevel,
    this.goal,
    this.horizon,
    this.backend,
  });

  final List<AdvisedHoldingIn> holdings;
  final double cashPkr, newCashPkr;

  /// As the route takes them: `Conservative` / `Balanced` / `Growth` (or the
  /// backend's own names, when a question offered those).
  final String? riskLevel;
  final String? goal;

  /// `under_1y` / `1_3y` / `3y_plus`.
  final String? horizon;
  final String? backend;

  /// The same request with the answers to the backend's questions.
  PortfolioAdviceRequest withAnswers(Map<String, String> answers) => PortfolioAdviceRequest(
        holdings: holdings,
        cashPkr: cashPkr,
        newCashPkr: newCashPkr,
        riskLevel: answers['risk_level'] ?? riskLevel,
        goal: answers['goal'] ?? goal,
        horizon: answers['horizon'] ?? horizon,
        backend: backend,
      );

  Map<String, Object?> toJson() => {
        if (horizon != null) 'horizon': horizon,
        if (riskLevel != null) 'risk_level': riskLevel,
        if (goal != null) 'goal': goal,
        'holdings': [for (final h in holdings) h.toJson()],
        'cash_pkr': cashPkr,
        'new_cash_pkr': newCashPkr,
        if (backend != null) 'backend': backend,
      };

  String? get problem {
    if (!newCashPkr.isFinite || newCashPkr < 0) return 'New cash cannot be negative.';
    if (holdings.isEmpty && newCashPkr <= 0 && cashPkr <= 0) {
      return 'There is nothing to review: add the PSX ticker to the stocks you hold, or enter new cash.';
    }
    return null;
  }
}

/// The fees of one trade, as the backend estimated them.
class TradeFees {
  const TradeFees({required this.totalPkr, this.commissionPkr, this.salesTaxPkr, this.exchangePkr, this.cvtPkr, this.note = ''});

  final double totalPkr;
  final double? commissionPkr, salesTaxPkr, exchangePkr, cvtPkr;

  /// "fee rates are defaults TO CONFIRM with your broker; ..."
  final String note;
}

/// One buy or sell of an option or a candidate portfolio.
class AdviceTrade {
  const AdviceTrade({
    required this.ticker,
    required this.side,
    required this.lots,
    required this.shares,
    required this.pricePkr,
    required this.priceDate,
    required this.priceSource,
    required this.valuePkr,
    required this.fees,
    this.cashEffectPkr,
    this.rule,
    this.check,
    this.reason,
  });

  final String ticker;

  /// `buy` or `sell`.
  final String side;
  final int lots, shares;
  final double pricePkr;

  /// `YYYY-MM-DD`: the close the price is from.
  final String priceDate;
  final String priceSource;
  final double valuePkr;
  final TradeFees fees;
  final double? cashEffectPkr;

  /// Q3 only: the rule that made the trade, how it was checked (`rule` or
  /// `debate_view`) and why.
  final String? rule, check, reason;

  bool get isBuy => side == 'buy';
  bool get isSell => side == 'sell';

  factory AdviceTrade.fromJson(Object? json, String where) {
    final m = _map(json, where);
    final f = _map(m['fees'], '$where.fees');
    final side = _string(m, 'side', where: where);
    if (side != 'buy' && side != 'sell') throw FormatException('"$where.side" is "$side", not buy or sell');
    final t = AdviceTrade(
      ticker: _string(m, 'ticker', where: where),
      side: side,
      lots: _requiredInt(m, 'lots', where),
      shares: _requiredInt(m, 'shares', where),
      pricePkr: _requiredNum(m, 'price_pkr', where),
      priceDate: _date(m, 'price_date', where),
      priceSource: _string(m, 'price_source', where: where),
      valuePkr: _requiredNum(m, 'value_pkr', where),
      fees: TradeFees(
        totalPkr: _requiredNum(f, 'total_pkr', '$where.fees'),
        commissionPkr: _num(f['commission_pkr']),
        salesTaxPkr: _num(f['sales_tax_pkr']),
        exchangePkr: _num(f['exchange_clearing_pkr']),
        cvtPkr: _num(f['cvt_pkr']),
        note: _optString(f['note']) ?? '',
      ),
      cashEffectPkr: _num(m['cash_effect_pkr']),
      rule: _optString(m['rule']),
      check: _optString(m['check']),
      reason: _optString(m['reason']),
    );
    if (t.shares <= 0 || t.lots <= 0) throw FormatException('"$where" trades no shares');
    if (t.pricePkr <= 0) throw FormatException('"$where.price_pkr" is not a price');
    return t;
  }
}

/// Q3: a trade the job did not get to check ("not yet fully checked"). It is
/// listed with its size and left out of the portfolio shown.
class PendingTrade {
  const PendingTrade({required this.ticker, required this.side, this.lots, this.shares, this.valuePkr, this.shareOfEquity, this.reason = ''});

  final String ticker, side;
  final int? lots, shares;
  final double? valuePkr;

  /// 0-1.
  final double? shareOfEquity;
  final String reason;
}

/// Q2 `keep_stop`: a stop price, a plan, not an order.
class StopPlan {
  const StopPlan({required this.stopPricePkr, this.atrPkr, this.atrMult, this.distancePct, this.priceDate = '', this.source = '', this.note = ''});

  final double stopPricePkr;
  final double? atrPkr, atrMult, distancePct;
  final String priceDate, source, note;
}

/// What the recommendation would be with the debates removed or flipped.
class AdviceCounterfactual {
  const AdviceCounterfactual({
    this.recommended,
    this.removedRecommended,
    this.removedChanged,
    this.flippedRecommended,
    this.flippedChanged,
    this.dependsOnDebate,
    this.note = '',
  });

  final String? recommended, removedRecommended, flippedRecommended;
  final bool? removedChanged, flippedChanged, dependsOnDebate;

  /// The backend's sentence, for example "The recommendation (exit_split)
  /// depends on OGDC's debate: removed -> trim_to_cap, flipped -> ...".
  final String note;

  static AdviceCounterfactual? fromJson(Object? json) {
    if (json is! Map) return null;
    final removed = json['removed'] is Map ? json['removed'] as Map : const {};
    final flipped = json['flipped'] is Map ? json['flipped'] as Map : const {};
    return AdviceCounterfactual(
      recommended: _optString(json['recommended']),
      removedRecommended: _optString(removed['recommended']),
      removedChanged: removed['changed'] is bool ? removed['changed'] as bool : null,
      flippedRecommended: _optString(flipped['recommended']),
      flippedChanged: flipped['changed'] is bool ? flipped['changed'] as bool : null,
      dependsOnDebate: json['depends_on_debate'] is bool ? json['depends_on_debate'] as bool : null,
      note: _optString(json['note']) ?? '',
    );
  }
}

/// One line of the rules trace.
class TraceStep {
  const TraceStep({required this.rule, required this.text, this.tickers = const []});

  final String rule, text;
  final List<String> tickers;
}

/// A candidate stock (a Q2 destination, or a Q3 buy).
class AdviceCandidate {
  const AdviceCandidate({
    required this.ticker,
    this.name = '',
    this.rank,
    this.fitScore,
    this.scorecardId,
    this.maxCorrWithHoldings,
    this.canDebate,
    this.evidenceDepth = '',
    this.status = '',
    this.reason = '',
    this.kind = '',
    this.debate,
  });

  final String ticker, name;
  final int? rank;
  final double? fitScore;
  final String? scorecardId;
  final double? maxCorrWithHoldings;
  final bool? canDebate;
  final String evidenceDepth;

  /// Q2: offered / rejected / not_debated_yet / not_debatable / not_needed.
  /// Q3: checked / waiting / ...
  final String status;
  final String reason;

  /// Q3: `new` or `held`.
  final String kind;
  final PickDebate? debate;
}

/// An option of Q2, or a candidate portfolio of Q3: the parts both share.
abstract class AdviceChoice {
  String get id;
  String get kind;
  String get title;
  bool get recommended;
  List<AdviceTrade> get trades;
  double? get feesPkr;
  double? get turnoverPkr;
  double? get cashAfterPkr;
  Map<String, double> get weightsBefore;
  Map<String, double> get weightsAfter;
  PlanRisk? get risk;
  String? get riskNote;

  /// fits / below / above, or empty when the option was not built.
  String get bandLabel;
  PlanOutcomes? get outcomes;
  double? get chanceOfLoss;
  double? get fitAfter;
  String? get bandRetryNote;
  List<String> get debateIds;
  List<String> get scorecardIds;

  /// Per stock involved: full_text / titles_only / prices_only.
  Map<String, String> get evidenceDepth;
  List<String> get rules;
  String get why;

  /// Every stock the choice involves (traded, or with an evidence depth).
  Set<String> get tickers => {for (final t in trades) t.ticker, ...evidenceDepth.keys};
}

/// One option of `POST /advise/stock` (`plan.options[]`).
class StockOption extends AdviceChoice {
  StockOption({
    required this.id,
    required this.kind,
    required this.title,
    required this.available,
    required this.recommended,
    this.row = '',
    this.notAvailableReason,
    this.waitingFor = const [],
    this.trades = const [],
    this.feesPkr,
    this.turnoverPkr,
    this.cashAfterPkr,
    this.weightsBefore = const {},
    this.weightsAfter = const {},
    this.risk,
    this.riskNote,
    this.bandLabel = '',
    this.outcomes,
    this.chanceOfLoss,
    this.fitAfter,
    this.leavesCapBreach,
    this.stop,
    this.bandRetryNote,
    this.debateIds = const [],
    this.scorecardIds = const [],
    this.evidenceDepth = const {},
    this.rules = const [],
    this.why = '',
  });

  @override
  final String id, kind, title;
  final String row;
  final bool available;
  final String? notAvailableReason;

  /// Tickers whose debate this option still waits for; not recommended yet.
  final List<String> waitingFor;
  @override
  final bool recommended;
  @override
  final List<AdviceTrade> trades;
  @override
  final double? feesPkr, turnoverPkr, cashAfterPkr;
  @override
  final Map<String, double> weightsBefore, weightsAfter;
  @override
  final PlanRisk? risk;
  @override
  final String? riskNote;
  @override
  final String bandLabel;
  @override
  final PlanOutcomes? outcomes;
  @override
  final double? chanceOfLoss, fitAfter;
  final bool? leavesCapBreach;
  final StopPlan? stop;
  @override
  final String? bandRetryNote;
  @override
  final List<String> debateIds, scorecardIds, rules;
  @override
  final Map<String, String> evidenceDepth;
  @override
  final String why;

  bool get isWaiting => waitingFor.isNotEmpty;

  factory StockOption.fromJson(Object? json, String where) {
    final m = _map(json, where);
    final stop = m['stop'];
    return StockOption(
      id: _string(m, 'id', where: where),
      kind: _string(m, 'kind', where: where),
      title: _string(m, 'title', where: where),
      row: _optString(m['row']) ?? '',
      available: m['available'] is bool ? m['available'] as bool : (throw FormatException('"$where.available" is missing')),
      notAvailableReason: _optString(m['not_available_reason']),
      waitingFor: _stringList(m['waiting_for']),
      recommended: m['recommended'] == true,
      trades: [for (final (i, t) in _list(m['trades']).indexed) AdviceTrade.fromJson(t, '$where.trades[$i]')],
      feesPkr: _num(m['fees_pkr']),
      turnoverPkr: _num(m['turnover_pkr']),
      cashAfterPkr: _num(m['cash_after_pkr']),
      weightsBefore: _weights(m['weights_before']),
      weightsAfter: _weights(m['weights_after']),
      risk: m['risk'] is Map ? PlanRisk.fromJson(m['risk'] as Map) : null,
      riskNote: _note(m['risk_note']),
      bandLabel: _optString(m['band_label']) ?? '',
      outcomes: m['outcomes'] is Map ? PlanOutcomes.fromJson(m['outcomes'] as Map) : null,
      chanceOfLoss: _num(m['chance_of_loss']),
      fitAfter: _num(m['fit_after']),
      leavesCapBreach: m['leaves_cap_breach'] is bool ? m['leaves_cap_breach'] as bool : null,
      stop: stop is Map && _num(stop['stop_price_pkr']) != null
          ? StopPlan(
              stopPricePkr: _num(stop['stop_price_pkr'])!,
              atrPkr: _num(stop['atr_14_pkr']),
              atrMult: _num(stop['atr_mult']),
              distancePct: _num(stop['distance_pct']),
              priceDate: _optString(stop['price_date']) ?? '',
              source: _optString(stop['source']) ?? '',
              note: _optString(stop['note']) ?? '',
            )
          : null,
      bandRetryNote: _note(m['band_retry']),
      debateIds: _stringList(m['debate_ids']),
      scorecardIds: _stringList(m['scorecard_ids']),
      evidenceDepth: _depths(m['evidence_depth']),
      rules: _stringList(m['rules']),
      why: _optString(m['why']) ?? '',
    );
  }
}

/// The stock asked about, as code saw it (`plan.position`).
class StockPosition {
  const StockPosition({
    required this.ticker,
    this.name = '',
    this.held = false,
    this.lots,
    this.pricePkr,
    this.priceDate = '',
    this.priceSource = '',
    this.valuePkr,
    this.weight,
    this.cap,
    this.overCap,
    this.avgCostPkr,
    this.unrealisedPkr,
    this.unrealisedPct,
    this.maxCorrWithHoldings,
    this.breaches = const [],
    this.scorecardId,
    this.fitScore,
    this.evidenceDepth = '',
    this.canDebate,
  });

  final String ticker, name;
  final bool held;
  final int? lots;
  final double? pricePkr;
  final String priceDate, priceSource;
  final double? valuePkr, weight, cap;
  final bool? overCap;
  final double? avgCostPkr, unrealisedPkr, unrealisedPct, maxCorrWithHoldings;
  final List<String> breaches;
  final String? scorecardId;
  final double? fitScore;
  final String evidenceDepth;
  final bool? canDebate;
}

/// `advice.plan` of a Q2 reply (`StockPlan`).
class StockPlan {
  const StockPlan({
    required this.asOf,
    required this.ticker,
    required this.options,
    required this.aiWarning,
    required this.somePicksWillLose,
    this.planId = '',
    this.riskLevel = '',
    this.goal = '',
    this.horizon = '',
    this.priceSource = '',
    this.status = '',
    this.isFinal = false,
    this.toDebate = const [],
    this.equityPkr,
    this.cashPkr,
    this.newCashPkr,
    this.position,
    this.debateRow = '',
    this.debateRowText = '',
    this.debateReason = '',
    this.debate,
    this.candidates = const [],
    this.recommended,
    this.recommendationReason = '',
    this.counterfactual,
    this.notScored = const [],
    this.assumptions = const [],
    this.notes = const [],
    this.trace = const [],
    this.ruleTexts = const {},
  });

  final String planId, asOf, ticker, riskLevel, goal, horizon, priceSource;

  /// preliminary (some option waits for a debate) or final.
  final String status;
  final bool isFinal;
  final List<String> toDebate;
  final double? equityPkr, cashPkr, newCashPkr;
  final StockPosition? position;

  /// down_confident / up_confident / weak, and its sentence.
  final String debateRow, debateRowText, debateReason;

  /// The debate of the stock asked about, when there is one.
  final PickDebate? debate;
  final List<AdviceCandidate> candidates;

  /// The recommended option's id; null when nothing is recommended.
  final String? recommended;
  final String recommendationReason;
  final AdviceCounterfactual? counterfactual;
  final List<NotScored> notScored;
  final List<String> assumptions, notes;
  final List<TraceStep> trace;

  /// Rule id to its sentence.
  final Map<String, String> ruleTexts;
  final List<StockOption> options;
  final String aiWarning, somePicksWillLose;

  StockOption? get recommendedOption {
    for (final o in options) {
      if (o.id == recommended || o.recommended) return o;
    }
    return null;
  }

  factory StockPlan.fromJson(Object? json, {required String where}) {
    final m = _map(json, where);
    final warning = _string(m, 'ai_warning', where: where);
    if (warning.trim().isEmpty) throw FormatException('"$where.ai_warning" is empty');
    final options = m['options'];
    if (options is! List) throw FormatException('"$where.options" is missing or not a list');
    final p = m['position'] is Map ? m['position'] as Map : null;
    final debate = m['debate'] is Map ? m['debate'] as Map : const {};
    return StockPlan(
      planId: _optString(m['plan_id']) ?? '',
      asOf: _string(m, 'as_of', where: where),
      ticker: _string(m, 'ticker', where: where),
      riskLevel: _optString(m['risk_level']) ?? '',
      goal: _optString(m['goal']) ?? '',
      horizon: _optString(m['horizon']) ?? '',
      priceSource: _optString(m['price_source']) ?? '',
      status: _optString(m['status']) ?? '',
      isFinal: m['final'] == true,
      toDebate: _stringList(m['to_debate']),
      equityPkr: _num(m['equity_pkr']),
      cashPkr: _num(m['cash_pkr']),
      newCashPkr: _num(m['new_cash_pkr']),
      position: p == null
          ? null
          : StockPosition(
              ticker: '${p['ticker']}',
              name: _optString(p['name']) ?? '',
              held: p['held'] == true,
              lots: _int(p['lots']),
              pricePkr: _num(p['price_pkr']),
              priceDate: _optString(p['price_date']) ?? '',
              priceSource: _optString(p['price_source']) ?? '',
              valuePkr: _num(p['value_pkr']),
              weight: _num(p['weight']),
              cap: _num(p['cap']),
              overCap: p['over_cap'] is bool ? p['over_cap'] as bool : null,
              avgCostPkr: _num(p['avg_cost_pkr']),
              unrealisedPkr: _num(p['unrealised_pkr']),
              unrealisedPct: _num(p['unrealised_pct']),
              maxCorrWithHoldings: _num(p['max_corr_with_holdings']),
              breaches: _stringList(p['breaches']),
              scorecardId: _optString(p['scorecard_id']),
              fitScore: _num(p['fit_score']),
              evidenceDepth: _optString(p['evidence_depth']) ?? '',
              canDebate: p['can_debate'] is bool ? p['can_debate'] as bool : null,
            ),
      debateRow: _optString(debate['row']) ?? '',
      debateRowText: _optString(debate['row_text']) ?? '',
      debateReason: _optString(debate['reason']) ?? '',
      debate: _pickDebate(debate['view']),
      candidates: _candidates(m['candidates']),
      recommended: _optString(m['recommended']),
      recommendationReason: _optString(m['recommendation_reason']) ?? '',
      counterfactual: AdviceCounterfactual.fromJson(m['counterfactual']),
      notScored: _notScored(m['not_scored']),
      assumptions: _stringList(m['assumptions']),
      notes: _stringList(m['notes']),
      trace: _trace(m['trace']),
      ruleTexts: _ruleTexts(m['rules']),
      options: [for (final (i, o) in options.indexed) StockOption.fromJson(o, '$where.options[$i]')],
      aiWarning: warning,
      somePicksWillLose: _string(m, 'some_picks_will_lose', where: where),
    );
  }
}

/// The parts of an advice body that Q2 and Q3 share.
class _AdviceCommon {
  _AdviceCommon(Map<Object?, Object?> m)
      : adviceId = _string(m, 'advice_id', where: 'advice'),
        stage = _string(m, 'stage', where: 'advice'),
        aiWarning = _string(m, 'ai_warning', where: 'advice'),
        somePicksWillLose = _string(m, 'some_picks_will_lose', where: 'advice'),
        newDebates = _int(m['new_debates']) ?? 0,
        storedDebates = _int(m['stored_debates']) ?? 0,
        debateLevel = _optString(m['debate_level']) ?? '',
        debateHorizonDays = _int(m['debate_horizon_days']),
        debateNote = _optString(m['debate_note']) ?? '',
        modelNote = _optString(m['model_note']),
        explanation = _optString(m['explanation']),
        explanationSource = _optString(m['explanation_source']),
        explanationDetail = ExplanationDetail.fromJson(m['explanation_detail']),
        codeRecommended = _optString(m['code_recommended']),
        recommendationChanged = m['recommendation_changed'] is bool ? m['recommendation_changed'] as bool : null {
    if (aiWarning.trim().isEmpty) throw const FormatException('"advice.ai_warning" is empty');
  }

  final String adviceId, stage, aiWarning, somePicksWillLose;
  final int newDebates, storedDebates;
  final String debateLevel;
  final int? debateHorizonDays;
  final String debateNote;
  final String? modelNote, explanation, explanationSource;
  final ExplanationDetail explanationDetail;
  final String? codeRecommended;
  final bool? recommendationChanged;
}

/// `advice` of a Q2 reply (`StockAdvice`).
class StockAdvice {
  const StockAdvice({
    required this.adviceId,
    required this.stage,
    required this.plan,
    required this.aiWarning,
    required this.somePicksWillLose,
    this.debates = const [],
    this.leftCandidates = const [],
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
    this.codeRecommended,
    this.recommendationChanged,
  });

  final String adviceId;

  /// `code` (the first answer) or `final`.
  final String stage;
  final StockPlan plan;
  final List<AdviceDebate> debates;
  final List<TickerReason> leftCandidates;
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

  /// The kind the code answer recommended, and whether the final one differs.
  final String? codeRecommended;
  final bool? recommendationChanged;
  final String aiWarning, somePicksWillLose;

  bool get isFinal => stage == 'final';

  AdviceDebate? debateFor(String ticker) {
    for (final d in debates) {
      if (d.ticker == ticker) return d;
    }
    return null;
  }

  factory StockAdvice.fromJson(Object? json) {
    final m = _map(json, 'advice');
    final common = _AdviceCommon(m);
    return StockAdvice(
      adviceId: common.adviceId,
      stage: common.stage,
      plan: StockPlan.fromJson(m['plan'], where: 'advice.plan'),
      aiWarning: common.aiWarning,
      somePicksWillLose: common.somePicksWillLose,
      debates: _debates(m['debates']),
      leftCandidates: _reasons(m['left_candidates']),
      newDebates: common.newDebates,
      storedDebates: common.storedDebates,
      maxNewDebates: _int(m['max_new_debates']) ?? 0,
      debateLevel: common.debateLevel,
      debateHorizonDays: common.debateHorizonDays,
      debateNote: common.debateNote,
      modelNote: common.modelNote,
      explanation: common.explanation,
      explanationSource: common.explanationSource,
      explanationDetail: common.explanationDetail,
      codeRecommended: common.codeRecommended,
      recommendationChanged: common.recommendationChanged,
    );
  }
}

/// A reply of `POST /advise/stock`, or of `GET /advise/jobs/{id}` for a
/// stock job.
class StockAdviceReply {
  const StockAdviceReply({required this.job, required this.advice, this.reused, required this.warning, required this.raw});

  final AdviceJob job;
  final StockAdvice? advice;
  final String? reused;
  final String warning;
  final Map<String, Object?> raw;

  factory StockAdviceReply.fromJson(Object? json) {
    final m = _map(json, 'reply');
    final warning = _string(m, 'warning');
    if (warning.trim().isEmpty) throw const FormatException('"warning" is empty');
    final advice = m['advice'];
    if (advice is Map && advice['kind'] != null && advice['kind'] != 'stock') {
      throw FormatException('"advice.kind" is "${advice['kind']}", not stock');
    }
    return StockAdviceReply(
      job: AdviceJob.fromJson(m['job']),
      advice: advice == null ? null : StockAdvice.fromJson(advice),
      reused: _optString(m['reused']),
      warning: warning,
      raw: Map<String, Object?>.from(m.map((k, v) => MapEntry('$k', v))),
    );
  }
}

// --- Q3 -----------------------------------------------------------------------

/// One holding of the review, as code diagnosed it (`plan.holdings[]`).
class ReviewedHolding {
  const ReviewedHolding({
    required this.ticker,
    this.name = '',
    this.lots,
    this.shares,
    this.pricePkr,
    this.priceDate = '',
    this.priceSource = '',
    this.stale = false,
    this.valuePkr,
    this.weight,
    this.cap,
    this.overCap,
    this.avgCostPkr,
    this.unrealisedPct,
    this.scorecardId,
    this.fitScore,
    this.goalFilterPassed,
    this.goalFilterReason = '',
    this.volatilityPct,
    this.riskShare,
    this.sectorProxy = '',
    this.canDebate,
    this.evidenceDepth = '',
    this.debate,
    this.debateRow = '',
    this.flags = const [],
    this.needsAttention = false,
  });

  final String ticker, name;
  final int? lots, shares;
  final double? pricePkr;
  final String priceDate, priceSource;
  final bool stale;
  final double? valuePkr, weight, cap;
  final bool? overCap;
  final double? avgCostPkr, unrealisedPct;
  final String? scorecardId;
  final double? fitScore;
  final bool? goalFilterPassed;
  final String goalFilterReason;
  final double? volatilityPct, riskShare;
  final String sectorProxy;
  final bool? canDebate;
  final String evidenceDepth;
  final PickDebate? debate;
  final String debateRow;
  final List<String> flags;
  final bool needsAttention;
}

/// `plan.diagnosis` of a review.
class PortfolioDiagnosis {
  const PortfolioDiagnosis({
    this.equityPkr,
    this.cashPkr,
    this.cashWeight,
    this.cashReserve,
    this.holdingsCount,
    this.maxStocks,
    this.risk,
    this.riskNote,
    this.bandLabel = '',
    this.proxyNote = '',
    this.hhi,
    this.fitBefore,
    this.attention = const [],
    this.okCount,
    this.breaches = const [],
    this.source = '',
  });

  final double? equityPkr, cashPkr, cashWeight, cashReserve;
  final int? holdingsCount, maxStocks;
  final PlanRisk? risk;
  final String? riskNote;
  final String bandLabel, proxyNote;
  final double? hhi, fitBefore;
  final List<String> attention;
  final int? okCount;
  final List<String> breaches;
  final String source;
}

/// One of the three candidate portfolios (`plan.candidates[]`): minimal,
/// balanced or goal_focused.
class PortfolioCandidate extends AdviceChoice {
  PortfolioCandidate({
    required this.id,
    required this.kind,
    required this.title,
    required this.recommended,
    this.trades = const [],
    this.pendingTrades = const [],
    this.feesPkr,
    this.turnoverPkr,
    this.turnoverPct,
    this.turnoverLimitPct,
    this.cashAfterPkr,
    this.weightsBefore = const {},
    this.weightsAfter = const {},
    this.risk,
    this.riskNote,
    this.bandLabel = '',
    this.bandRetryNote,
    this.outcomes,
    this.chanceOfLoss,
    this.fitAfter,
    this.breachesLeft = const [],
    this.destinations = const [],
    this.debateIds = const [],
    this.scorecardIds = const [],
    this.evidenceDepth = const {},
    this.rules = const [],
    this.why = '',
    this.notRecommendedReason,
  });

  @override
  final String id, kind, title;
  @override
  final bool recommended;
  @override
  final List<AdviceTrade> trades;

  /// "Not yet fully checked": left out of this portfolio until checked.
  final List<PendingTrade> pendingTrades;
  @override
  final double? feesPkr, turnoverPkr, cashAfterPkr;

  /// Percent of the portfolio's value before the trades, and its limit.
  final double? turnoverPct, turnoverLimitPct;
  @override
  final Map<String, double> weightsBefore, weightsAfter;
  @override
  final PlanRisk? risk;
  @override
  final String? riskNote;
  @override
  final String bandLabel;
  @override
  final String? bandRetryNote;
  @override
  final PlanOutcomes? outcomes;
  @override
  final double? chanceOfLoss, fitAfter;
  final List<String> breachesLeft;
  final List<AdviceCandidate> destinations;
  @override
  final List<String> debateIds, scorecardIds, rules;
  @override
  final Map<String, String> evidenceDepth;
  @override
  final String why;
  final String? notRecommendedReason;

  @override
  Set<String> get tickers => {...super.tickers, for (final p in pendingTrades) p.ticker};

  /// True when the candidate used (nearly) all of its turnover limit, so
  /// money was left in cash for a later review.
  bool get atTurnoverLimit {
    final t = turnoverPct, limit = turnoverLimitPct;
    if (t != null && limit != null && limit > 0 && t >= limit - 0.5) return true;
    return trades.any((x) => (x.reason ?? '').contains('turnover limit'));
  }

  factory PortfolioCandidate.fromJson(Object? json, String where) {
    final m = _map(json, where);
    return PortfolioCandidate(
      id: _string(m, 'id', where: where),
      kind: _string(m, 'kind', where: where),
      title: _string(m, 'title', where: where),
      recommended: m['recommended'] == true,
      trades: [for (final (i, t) in _list(m['trades']).indexed) AdviceTrade.fromJson(t, '$where.trades[$i]')],
      pendingTrades: [
        for (final p in _list(m['pending_trades']))
          if (p is Map)
            PendingTrade(
              ticker: '${p['ticker']}',
              side: _optString(p['side']) ?? '',
              lots: _int(p['lots']),
              shares: _int(p['shares']),
              valuePkr: _num(p['value_pkr']),
              shareOfEquity: _num(p['share_of_equity']),
              reason: _optString(p['reason']) ?? '',
            ),
      ],
      feesPkr: _num(m['fees_pkr']),
      turnoverPkr: _num(m['turnover_pkr']),
      turnoverPct: _num(m['turnover_pct']),
      turnoverLimitPct: _num(m['turnover_limit_pct']),
      cashAfterPkr: _num(m['cash_after_pkr']),
      weightsBefore: _weights(m['weights_before']),
      weightsAfter: _weights(m['weights_after']),
      risk: m['risk'] is Map ? PlanRisk.fromJson(m['risk'] as Map) : null,
      riskNote: _note(m['risk_note']),
      bandLabel: _optString(m['band_label']) ?? '',
      bandRetryNote: _note(m['band_retry']),
      outcomes: m['outcomes'] is Map ? PlanOutcomes.fromJson(m['outcomes'] as Map) : null,
      chanceOfLoss: _num(m['chance_of_loss']),
      fitAfter: _num(m['fit_after']),
      breachesLeft: _stringList(m['breaches_left']),
      destinations: _candidates(m['destinations']),
      debateIds: _stringList(m['debate_ids']),
      scorecardIds: _stringList(m['scorecard_ids']),
      evidenceDepth: _depths(m['evidence_depth']),
      rules: _stringList(m['rules']),
      why: _optString(m['why']) ?? '',
      notRecommendedReason: _optString(m['not_recommended_reason']),
    );
  }
}

/// `advice.plan` of a review (`PortfolioPlan`).
class PortfolioPlan {
  const PortfolioPlan({
    required this.asOf,
    required this.candidates,
    required this.aiWarning,
    required this.somePicksWillLose,
    this.planId = '',
    this.riskLevel = '',
    this.goal = '',
    this.horizon = '',
    this.review = '',
    this.priceSource = '',
    this.status = '',
    this.isFinal = false,
    this.toDebate = const [],
    this.tradeSizes = const {},
    this.equityPkr,
    this.cashPkr,
    this.newCashPkr,
    this.diagnosis,
    this.holdings = const [],
    this.recommended,
    this.recommendationReason = '',
    this.counterfactual,
    this.notScored = const [],
    this.assumptions = const [],
    this.notes = const [],
    this.warnings = const [],
    this.trace = const [],
    this.ruleTexts = const {},
  });

  final String planId, asOf, riskLevel, goal, horizon, review, priceSource;
  final String status;
  final bool isFinal;
  final List<String> toDebate;
  final Map<String, double> tradeSizes;
  final double? equityPkr, cashPkr, newCashPkr;
  final PortfolioDiagnosis? diagnosis;
  final List<ReviewedHolding> holdings;
  final List<PortfolioCandidate> candidates;

  /// The recommended candidate's id; null when none is.
  final String? recommended;
  final String recommendationReason;
  final AdviceCounterfactual? counterfactual;
  final List<NotScored> notScored;
  final List<String> assumptions, notes, warnings;
  final List<TraceStep> trace;
  final Map<String, String> ruleTexts;
  final String aiWarning, somePicksWillLose;

  PortfolioCandidate? get recommendedCandidate {
    for (final c in candidates) {
      if (c.id == recommended || c.recommended) return c;
    }
    return null;
  }

  factory PortfolioPlan.fromJson(Object? json, {required String where}) {
    final m = _map(json, where);
    final warning = _string(m, 'ai_warning', where: where);
    if (warning.trim().isEmpty) throw FormatException('"$where.ai_warning" is empty');
    final candidates = m['candidates'];
    if (candidates is! List) throw FormatException('"$where.candidates" is missing or not a list');
    final d = m['diagnosis'] is Map ? m['diagnosis'] as Map : null;
    return PortfolioPlan(
      planId: _optString(m['plan_id']) ?? '',
      asOf: _string(m, 'as_of', where: where),
      riskLevel: _optString(m['risk_level']) ?? '',
      goal: _optString(m['goal']) ?? '',
      horizon: _optString(m['horizon']) ?? '',
      review: _optString(m['review']) ?? '',
      priceSource: _optString(m['price_source']) ?? '',
      status: _optString(m['status']) ?? '',
      isFinal: m['final'] == true,
      toDebate: _stringList(m['to_debate']),
      tradeSizes: _weights(m['trade_sizes']),
      equityPkr: _num(m['equity_pkr']),
      cashPkr: _num(m['cash_pkr']),
      newCashPkr: _num(m['new_cash_pkr']),
      diagnosis: d == null
          ? null
          : PortfolioDiagnosis(
              equityPkr: _num(d['equity_pkr']),
              cashPkr: _num(d['cash_pkr']),
              cashWeight: _num(d['cash_weight']),
              cashReserve: _num(d['cash_reserve']),
              holdingsCount: _int(d['holdings_count']),
              maxStocks: _int(d['max_stocks']),
              risk: d['risk'] is Map ? PlanRisk.fromJson(d['risk'] as Map) : null,
              riskNote: _note(d['risk_note']),
              bandLabel: _optString(d['band_label']) ?? '',
              proxyNote: _optString(d['proxy_note']) ?? '',
              hhi: _num(d['hhi']),
              fitBefore: _num(d['fit_before']),
              attention: _stringList(d['attention']),
              okCount: _int(d['ok_count']),
              breaches: _stringList(d['breaches']),
              source: _optString(d['source']) ?? '',
            ),
      holdings: [
        for (final h in _list(m['holdings']))
          if (h is Map)
            ReviewedHolding(
              ticker: '${h['ticker']}',
              name: _optString(h['name']) ?? '',
              lots: _int(h['lots']),
              shares: _int(h['shares']),
              pricePkr: _num(h['price_pkr']),
              priceDate: _optString(h['price_date']) ?? '',
              priceSource: _optString(h['price_source']) ?? '',
              stale: h['stale'] == true,
              valuePkr: _num(h['value_pkr']),
              weight: _num(h['weight']),
              cap: _num(h['cap']),
              overCap: h['over_cap'] is bool ? h['over_cap'] as bool : null,
              avgCostPkr: _num(h['avg_cost_pkr']),
              unrealisedPct: _num(h['unrealised_pct']),
              scorecardId: _optString(h['scorecard_id']),
              fitScore: _num(h['fit_score']),
              goalFilterPassed: h['goal_filter_passed'] is bool ? h['goal_filter_passed'] as bool : null,
              goalFilterReason: _optString(h['goal_filter_reason']) ?? '',
              volatilityPct: _num(h['volatility_250_pct']),
              riskShare: _num(h['risk_share']),
              sectorProxy: _optString(h['sector_proxy']) ?? '',
              canDebate: h['can_debate'] is bool ? h['can_debate'] as bool : null,
              evidenceDepth: _optString(h['evidence_depth']) ?? '',
              debate: _pickDebate(h['debate']),
              debateRow: _optString(h['debate_row']) ?? '',
              flags: _stringList(h['flags']),
              needsAttention: h['needs_attention'] == true,
            ),
      ],
      candidates: [for (final (i, c) in candidates.indexed) PortfolioCandidate.fromJson(c, '$where.candidates[$i]')],
      recommended: _optString(m['recommended']),
      recommendationReason: _optString(m['recommendation_reason']) ?? '',
      counterfactual: AdviceCounterfactual.fromJson(m['counterfactual']),
      notScored: _notScored(m['not_scored']),
      assumptions: _stringList(m['assumptions']),
      notes: _stringList(m['notes']),
      warnings: _stringList(m['warnings']),
      trace: _trace(m['trace']),
      ruleTexts: _ruleTexts(m['rules']),
      aiWarning: warning,
      somePicksWillLose: _string(m, 'some_picks_will_lose', where: where),
    );
  }
}

/// `advice` of a review (`kind` portfolio or portfolio_check).
class PortfolioAdvice {
  const PortfolioAdvice({
    required this.adviceId,
    required this.stage,
    required this.plan,
    required this.aiWarning,
    required this.somePicksWillLose,
    this.kind = 'portfolio',
    this.holdingDebates = const [],
    this.debates = const [],
    this.leftTrades = const [],
    this.notYetChecked = const [],
    this.k,
    this.kName = '',
    this.newDebates = 0,
    this.storedDebates = 0,
    this.checks = 0,
    this.debateLevel = '',
    this.debateHorizonDays,
    this.debateNote = '',
    this.modelNote,
    this.explanation,
    this.explanationSource,
    this.explanationDetail = const ExplanationDetail(),
    this.codeRecommended,
    this.recommendationChanged,
  });

  final String adviceId, stage, kind;
  final PortfolioPlan plan;

  /// The holdings' stored debates (a holding is never debated anew).
  final List<AdviceDebate> holdingDebates;

  /// Debates of the stocks the review would buy.
  final List<AdviceDebate> debates;
  final List<TickerReason> leftTrades;

  /// Tickers whose trades are not yet fully checked.
  final List<String> notYetChecked;
  final int? k;
  final String kName;
  final int newDebates, storedDebates, checks;
  final String debateLevel;
  final int? debateHorizonDays;
  final String debateNote;
  final String? modelNote, explanation, explanationSource;
  final ExplanationDetail explanationDetail;
  final String? codeRecommended;
  final bool? recommendationChanged;
  final String aiWarning, somePicksWillLose;

  bool get isFinal => stage == 'final';

  AdviceDebate? debateFor(String ticker) {
    for (final d in [...debates, ...holdingDebates]) {
      if (d.ticker == ticker) return d;
    }
    return null;
  }

  factory PortfolioAdvice.fromJson(Object? json) {
    final m = _map(json, 'advice');
    final common = _AdviceCommon(m);
    return PortfolioAdvice(
      adviceId: common.adviceId,
      stage: common.stage,
      kind: _optString(m['kind']) ?? 'portfolio',
      plan: PortfolioPlan.fromJson(m['plan'], where: 'advice.plan'),
      aiWarning: common.aiWarning,
      somePicksWillLose: common.somePicksWillLose,
      holdingDebates: _debates(m['holding_debates']),
      debates: _debates(m['debates']),
      leftTrades: _reasons(m['left_trades']),
      notYetChecked: [
        for (final x in _list(m['not_yet_checked']))
          if (x is Map) '${x['ticker']}' else if (x != null) '$x',
      ],
      k: _int(m['k']),
      kName: _optString(m['k_name']) ?? '',
      newDebates: common.newDebates,
      storedDebates: common.storedDebates,
      checks: _int(m['checks']) ?? 0,
      debateLevel: common.debateLevel,
      debateHorizonDays: common.debateHorizonDays,
      debateNote: common.debateNote,
      modelNote: common.modelNote,
      explanation: common.explanation,
      explanationSource: common.explanationSource,
      explanationDetail: common.explanationDetail,
      codeRecommended: common.codeRecommended,
      recommendationChanged: common.recommendationChanged,
    );
  }
}

/// A question the review needs answered before it can run.
class IntakeQuestion {
  const IntakeQuestion({required this.field, required this.text, this.options = const [], this.note = ''});

  /// The request field it fills: `risk_level`, `goal`, `horizon`, ...
  final String field;
  final String text;
  final List<String> options;
  final String note;
}

/// A reply of `POST /advise/portfolio`, `POST /advise/portfolio/{id}/check`
/// or `GET /advise/jobs/{id}` for a review. Either [intake] (questions, no
/// job) or [job] with [advice].
class PortfolioReply {
  const PortfolioReply({this.job, this.advice, this.intake, this.reused, required this.warning, required this.raw});

  final AdviceJob? job;
  final PortfolioAdvice? advice;

  /// The questions, when an intake field was missing; no job then.
  final List<IntakeQuestion>? intake;
  final String? reused;
  final String warning;
  final Map<String, Object?> raw;

  bool get needsIntake => intake != null;

  factory PortfolioReply.fromJson(Object? json) {
    final m = _map(json, 'reply');
    final warning = _string(m, 'warning');
    if (warning.trim().isEmpty) throw const FormatException('"warning" is empty');
    final raw = Map<String, Object?>.from(m.map((k, v) => MapEntry('$k', v)));
    if (m['needs_intake'] == true) {
      final questions = [
        for (final (i, q) in _list(m['questions']).indexed)
          if (q is Map)
            IntakeQuestion(
              field: _string(q, 'field', where: 'questions[$i]'),
              text: _string(q, 'text', where: 'questions[$i]'),
              options: _stringList(q['options']),
              note: _optString(q['note']) ?? '',
            ),
      ];
      if (questions.isEmpty) throw const FormatException('"questions" is empty but "needs_intake" is true');
      return PortfolioReply(intake: questions, warning: warning, raw: raw);
    }
    final advice = m['advice'];
    if (advice is Map && advice['kind'] != null && advice['kind'] != 'portfolio' && advice['kind'] != 'portfolio_check') {
      throw FormatException('"advice.kind" is "${advice['kind']}", not portfolio');
    }
    return PortfolioReply(
      job: AdviceJob.fromJson(m['job']),
      advice: advice == null ? null : PortfolioAdvice.fromJson(advice),
      reused: _optString(m['reused']),
      warning: warning,
      raw: raw,
    );
  }
}

// --- readers shared by Q2 and Q3 -----------------------------------------------

Map<String, double> _weights(Object? v) => {
      if (v is Map)
        for (final e in v.entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble(),
    };

Map<String, String> _depths(Object? v) => {
      if (v is Map)
        for (final e in v.entries)
          if (e.value is String) '${e.key}': e.value as String,
    };

PickDebate? _pickDebate(Object? d) => d is Map
    ? PickDebate(
        direction: _optString(d['direction']),
        confidence: _num(d['confidence']),
        contested: d['contested'] is bool ? d['contested'] as bool : null,
        abstained: d['abstained'] is bool ? d['abstained'] as bool : null,
        composite: _num(d['composite']),
        runId: _optString(d['run_id']),
        asOf: _optString(d['as_of']),
      )
    : null;

List<AdviceCandidate> _candidates(Object? v) => [
      for (final c in _list(v))
        if (c is Map)
          AdviceCandidate(
            ticker: '${c['ticker']}',
            name: _optString(c['name']) ?? '',
            rank: _int(c['rank']),
            fitScore: _num(c['fit_score']),
            scorecardId: _optString(c['scorecard_id']),
            maxCorrWithHoldings: _num(c['max_corr_with_holdings']),
            canDebate: c['can_debate'] is bool ? c['can_debate'] as bool : null,
            evidenceDepth: _optString(c['evidence_depth']) ?? '',
            status: _optString(c['status']) ?? '',
            reason: _optString(c['reason']) ?? '',
            kind: _optString(c['kind']) ?? '',
            debate: _pickDebate(c['debate']),
          ),
    ];

List<AdviceDebate> _debates(Object? v) => [
      for (final d in _list(v))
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
    ];

List<NotScored> _notScored(Object? v) => [
      for (final n in _list(v))
        if (n is Map) NotScored(family: '${n['family']}', reason: _optString(n['reason']) ?? ''),
    ];

List<TraceStep> _trace(Object? v) => [
      for (final t in _list(v))
        if (t is Map && t['rule'] != null)
          TraceStep(rule: '${t['rule']}', text: _optString(t['text']) ?? '', tickers: _stringList(t['tickers'])),
    ];

Map<String, String> _ruleTexts(Object? v) => {
      if (v is Map)
        for (final e in v.entries)
          if (e.value is String) '${e.key}': e.value as String,
    };
