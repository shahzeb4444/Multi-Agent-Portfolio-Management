import 'package:flutter/foundation.dart';

/// ---------------------------------------------------------------------------
/// Asset classes
///
/// These are the buckets a Pakistani financial life actually falls into, not
/// the ones a US app ships with. National Savings certificates, committees and
/// plot files have no equivalent in Plaid-shaped products, and each behaves
/// differently enough (liquidity, valuation source, zakat treatment) that
/// flattening them into "Investments" loses the information that matters.
/// ---------------------------------------------------------------------------
/// Declaration order is the canonical display order *and* the categorical
/// colour-slot order. Both matter: keeping them locked together means the
/// colour of an asset class never depends on how big it happens to be this
/// month, and adjacent segments in a stacked rail are always the pairs the
/// palette was validated on.
enum AssetClass {
  cash('cash', 'Cash & bank', 'Current, savings and wallet balances'),
  property('property', 'Property', 'Plots, files, rental units and shop space'),
  equity('equity', 'Equities', 'PSX-listed shares held in your CDC sub-account'),
  gold('gold', 'Gold & metals', 'Physical gold, digital gold, gold committees'),
  committee('committee', 'Committees', 'Rotating savings circles (BC / kameti)'),
  funds('funds', 'Mutual funds', 'Open-end funds and voluntary pension schemes'),
  savings('savings', 'Savings & fixed income', 'National Savings, term deposits, prize bonds'),
  foreign('foreign', 'Foreign & FX', 'Foreign currency, offshore and digital assets');

  const AssetClass(this.key, this.label, this.blurb);

  final String key;
  final String label;
  final String blurb;
}

/// How confident we are that the recorded value is current.
enum ValuationSource {
  /// Priced from a live feed — PSX close, MUFAP NAV, gold rate.
  market('Live price', 'Repriced automatically from a market feed'),

  /// Derived from a contract: NSS profit rate, committee schedule.
  contractual('Scheduled', 'Computed from the product\'s own profit schedule'),

  /// A number the user typed. Goes stale, and we say so.
  manual('You entered', 'Last set by you — no feed exists for this asset'),

  /// A modelled range, e.g. a plot file where comparables are all we have.
  estimated('Estimated', 'Modelled from comparable transactions — treat as a range');

  const ValuationSource(this.label, this.blurb);

  final String label;
  final String blurb;
}

enum Liquidity {
  instant('Instant', 'Same day, no penalty'),
  days('T+2', 'Settles in a couple of working days'),
  weeks('Weeks', 'Redemption notice or a buyer required'),
  locked('Locked', 'Contractually tied up or highly illiquid');

  const Liquidity(this.label, this.blurb);

  final String label;
  final String blurb;
}

enum ShariahStatus {
  compliant('Shariah compliant', 'Passes the standard AAOIFI-style screen'),
  nonCompliant('Not compliant', 'Fails a business-activity or ratio screen'),
  review('Needs review', 'Borderline on one screening ratio'),
  notApplicable('—', 'Screening does not apply to this asset');

  const ShariahStatus(this.label, this.blurb);

  final String label;
  final String blurb;
}

@immutable
class Holding {
  const Holding({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.assetClass,
    required this.value,
    required this.invested,
    required this.valuationSource,
    required this.liquidity,
    required this.lastPriced,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.dayChangePct = 0,
    this.shariah = ShariahStatus.notApplicable,
    this.zakatable = true,
    this.zakatBasisNote,
    this.institution = '',
    this.notes,
    this.incomePerMonth = 0,
    this.valueLow,
    this.valueHigh,
    this.tags = const [],
    this.ticker,
  });

  final String id;
  final String name;
  final String subtitle;
  final AssetClass assetClass;

  /// Current value in PKR.
  final double value;

  /// Total cost in PKR (what went in).
  final double invested;

  final ValuationSource valuationSource;
  final Liquidity liquidity;
  final DateTime lastPriced;

  final double? quantity;
  final String? unit;
  final double? unitPrice;
  final double dayChangePct;

  final ShariahStatus shariah;

  /// Whether this counts toward the zakat base. A house you live in does not;
  /// a plot bought to flip does.
  final bool zakatable;
  final String? zakatBasisNote;

  final String institution;
  final String? notes;

  /// Rental income, profit payout, etc.
  final double incomePerMonth;

  /// For estimated valuations we carry the honest range, not a false point.
  final double? valueLow;
  final double? valueHigh;

  final List<String> tags;

  /// The PSX symbol (for example `OGDC`) of an equity, so the advisor can
  /// look it up; null for every other asset class and for an equity entered
  /// without one (`holdings.ticker`, D18).
  final String? ticker;

  double get gain => value - invested;
  double get gainPct => invested == 0 ? 0 : (value - invested) / invested * 100;

  /// Days since the number was last touched — drives the staleness nudge.
  int stalenessDays(DateTime now) => now.difference(lastPriced).inDays;

  Holding copyWith({double? value, DateTime? lastPriced, ValuationSource? valuationSource}) => Holding(
    id: id,
    name: name,
    subtitle: subtitle,
    assetClass: assetClass,
    value: value ?? this.value,
    invested: invested,
    valuationSource: valuationSource ?? this.valuationSource,
    liquidity: liquidity,
    lastPriced: lastPriced ?? this.lastPriced,
    quantity: quantity,
    unit: unit,
    unitPrice: unitPrice,
    dayChangePct: dayChangePct,
    shariah: shariah,
    zakatable: zakatable,
    zakatBasisNote: zakatBasisNote,
    institution: institution,
    notes: notes,
    incomePerMonth: incomePerMonth,
    valueLow: valueLow,
    valueHigh: valueHigh,
    tags: tags,
    ticker: ticker,
  );
}

@immutable
class Liability {
  const Liability({
    required this.id,
    required this.name,
    required this.institution,
    required this.outstanding,
    required this.monthlyPayment,
    required this.ratePct,
    required this.endsOn,
    this.isIslamic = false,
    this.zakatDeductible = false,
  });

  final String id;
  final String name;
  final String institution;
  final double outstanding;
  final double monthlyPayment;
  final double ratePct;
  final DateTime endsOn;
  final bool isIslamic;

  /// Only debts payable within the zakat year reduce the zakat base.
  final bool zakatDeductible;
}

/// ---------------------------------------------------------------------------
/// Auto-capture
///
/// The core product bet. Pakistan has no Plaid and no open-banking mandate, but
/// almost every financial event still leaves a digital trace: a bank SMS, an
/// AMC email, a broker's trade confirmation. We parse those traces on-device
/// and *propose* portfolio entries — the user always confirms.
/// ---------------------------------------------------------------------------
enum SignalChannel {
  sms('SMS', 'Bank and wallet alerts on your SIM'),
  email('Email', 'Statements, contract notes and receipts'),
  push('App notification', 'Mirrored from your banking app'),
  manual('Manual', 'You entered this yourself');

  const SignalChannel(this.label, this.blurb);

  final String label;
  final String blurb;
}

enum SignalStatus { pending, confirmed, ignored, needsInput, miscellaneous }

enum SignalKind {
  buy('Purchase', 'Adds units to a holding'),
  sell('Sale', 'Reduces a holding and may trigger CGT'),
  income('Income', 'Dividend, profit, rent or salary'),
  contribution('Contribution', 'Money into a fund, committee or certificate'),
  transfer('Transfer', 'Moves value between your own accounts'),
  expense('Expense', 'Leaves the portfolio entirely'),
  valuation('Valuation', 'Restates what something is worth');

  const SignalKind(this.label, this.blurb);

  final String label;
  final String blurb;
}

/// One field the parser pulled out, with the exact substring it came from.
/// Showing the source span is what makes the extraction auditable rather than
/// magic — the same idea as the faithfulness work, applied at the parser.
@immutable
class ParsedField {
  const ParsedField({
    required this.label,
    required this.value,
    required this.confidence,
    required this.evidence,
    this.editable = true,
  });

  final String label;
  final String value;

  /// 0..1
  final double confidence;

  /// Verbatim substring of the raw message this value was read from.
  final String evidence;

  final bool editable;
}

@immutable
class Signal {
  const Signal({
    required this.id,
    required this.channel,
    required this.sender,
    required this.receivedAt,
    required this.rawText,
    required this.kind,
    required this.title,
    required this.amount,
    required this.fields,
    required this.confidence,
    required this.proposal,
    this.status = SignalStatus.pending,
    this.targetAssetClass,
    this.targetHoldingId,
    this.warning,
    this.taxNote,
    this.ruleTrace = const [],
  });

  final String id;
  final SignalChannel channel;
  final String sender;
  final DateTime receivedAt;
  final String rawText;
  final SignalKind kind;
  final String title;
  final double amount;
  final List<ParsedField> fields;

  /// Overall extraction confidence, 0..1.
  final double confidence;

  /// Plain-language description of what confirming will do.
  final String proposal;

  final SignalStatus status;
  final AssetClass? targetAssetClass;
  final String? targetHoldingId;

  /// Something the user should know before confirming.
  final String? warning;

  /// Pakistan-specific tax or zakat consequence.
  final String? taxNote;

  /// The ordered rules that fired, for users who want to see the machinery.
  final List<String> ruleTrace;

  Signal copyWith({SignalStatus? status}) => Signal(
    id: id,
    channel: channel,
    sender: sender,
    receivedAt: receivedAt,
    rawText: rawText,
    kind: kind,
    title: title,
    amount: amount,
    fields: fields,
    confidence: confidence,
    proposal: proposal,
    status: status ?? this.status,
    targetAssetClass: targetAssetClass,
    targetHoldingId: targetHoldingId,
    warning: warning,
    taxNote: taxNote,
    ruleTrace: ruleTrace,
  );
}

/// A connected source of signals.
@immutable
class SourceConnection {
  const SourceConnection({
    required this.id,
    required this.name,
    required this.detail,
    required this.channel,
    required this.connected,
    required this.signalsThisMonth,
    required this.accuracyPct,
    this.onDevice = true,
  });

  final String id;
  final String name;
  final String detail;
  final SignalChannel channel;
  final bool connected;
  final int signalsThisMonth;
  final double accuracyPct;

  /// Whether parsing happens on the device (nothing leaves the phone).
  final bool onDevice;
}

/// ---------------------------------------------------------------------------
/// Committees (BC / kameti)
/// ---------------------------------------------------------------------------
@immutable
class Committee {
  const Committee({
    required this.id,
    required this.name,
    required this.monthlyAmount,
    required this.members,
    required this.currentMonth,
    required this.myPayoutMonth,
    required this.organiser,
    required this.startedOn,
  });

  final String id;
  final String name;
  final double monthlyAmount;
  final int members;
  final int currentMonth;
  final int myPayoutMonth;
  final String organiser;
  final DateTime startedOn;

  double get payout => monthlyAmount * members;
  double get paidIn => monthlyAmount * (currentMonth - 1);
  bool get received => currentMonth > myPayoutMonth;
  int get monthsToPayout => myPayoutMonth - currentMonth + 1;

  /// A committee is an interest-free loan if you take an early slot and a
  /// zero-return savings plan if you take a late one. This is the implied
  /// annualised cost/benefit versus simply banking the money.
  double get impliedAnnualEdgePct {
    final midpoint = (members + 1) / 2;
    final slotAdvantage = midpoint - myPayoutMonth;
    return slotAdvantage / members * 24;
  }
}

/// ---------------------------------------------------------------------------
/// Goals
/// ---------------------------------------------------------------------------
@immutable
class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.icon,
    required this.targetToday,
    required this.saved,
    required this.targetDate,
    required this.monthly,
    required this.inflationPct,
    this.note,
  });

  final String id;
  final String name;
  final String icon;

  /// What it costs today. Real goals in Pakistan get repriced by inflation
  /// fast enough that a nominal target is meaningless.
  final double targetToday;
  final double saved;
  final DateTime targetDate;
  final double monthly;
  final double inflationPct;
  final String? note;

  double targetAtDate(DateTime now) {
    final years = targetDate.difference(now).inDays / 365.25;
    if (years <= 0) return targetToday;
    return targetToday * _pow(1 + inflationPct / 100, years);
  }

  double progressPct(DateTime now) {
    final t = targetAtDate(now);
    return t == 0 ? 0 : (saved / t * 100).clamp(0, 100);
  }

  static double _pow(double base, double exp) {
    // Small helper so models stay free of dart:math imports at call sites.
    var result = 1.0;
    var e = exp;
    while (e >= 1) {
      result *= base;
      e -= 1;
    }
    // Linear interpolation on the fractional part is close enough for a
    // projection that is already an estimate.
    return result * (1 + (base - 1) * e);
  }
}

/// ---------------------------------------------------------------------------
/// Market data
/// ---------------------------------------------------------------------------
@immutable
class MarketQuote {
  const MarketQuote({
    required this.symbol,
    required this.name,
    required this.value,
    required this.changePct,
    required this.unit,
    this.history = const [],
  });

  final String symbol;
  final String name;
  final double value;
  final double changePct;
  final String unit;
  final List<double> history;
}

/// ---------------------------------------------------------------------------
/// Multi-agent debate + faithfulness harness
/// ---------------------------------------------------------------------------
enum AgentRole {
  fundamental('Fundamental Analyst', 'Reads filings, earnings and balance sheets'),
  technical('Technical Analyst', 'Reads price, volume and momentum'),
  sentiment('Sentiment Analyst', 'Reads news flow, filings language and social chatter'),
  macro('Macro Analyst', 'Reads SBP policy, KIBOR, inflation and the rupee'),
  shariah('Shariah Screener', 'Applies AAOIFI-style business and ratio screens'),
  tax('Tax & Zakat Agent', 'Applies FBR rules, filer status and zakat treatment'),
  bull('Bull Researcher', 'Argues the constructive case'),
  bear('Bear Researcher', 'Argues the destructive case'),
  trader('Trader', 'Proposes a concrete action and size'),
  risk('Risk Manager', 'Approves, resizes or overrides the proposal');

  const AgentRole(this.label, this.blurb);

  final String label;
  final String blurb;
}

enum DebateStage { analysis, debate, proposal, decision }

/// One piece of evidence an agent leaned on. Evidence is a first-class object
/// because the faithfulness harness needs to perturb individual facts and see
/// whether the decision moves.
@immutable
class Evidence {
  const Evidence({
    required this.id,
    required this.label,
    required this.detail,
    required this.source,
    required this.polarity,
  });

  final String id;
  final String label;
  final String detail;
  final String source;

  /// +1 supports buying, -1 supports selling, 0 neutral.
  final int polarity;
}

@immutable
class AgentTurn {
  const AgentTurn({
    required this.id,
    required this.role,
    required this.stage,
    required this.round,
    required this.headline,
    required this.body,
    required this.evidenceIds,
    this.stance,
    this.confidence = 0.7,
    this.rebuts,
  });

  final String id;
  final AgentRole role;
  final DebateStage stage;
  final int round;
  final String headline;
  final String body;
  final List<String> evidenceIds;

  /// "Bullish" / "Bearish" / "Neutral"
  final String? stance;
  final double confidence;

  /// Id of the turn this one is answering.
  final String? rebuts;
}

enum Verdict { buy, accumulate, hold, trim, sell }

extension VerdictLabel on Verdict {
  String get label => switch (this) {
    Verdict.buy => 'BUY',
    Verdict.accumulate => 'ACCUMULATE',
    Verdict.hold => 'HOLD',
    Verdict.trim => 'TRIM',
    Verdict.sell => 'SELL',
  };
}

@immutable
class DebateSession {
  const DebateSession({
    required this.id,
    required this.question,
    required this.subject,
    required this.subtitle,
    required this.evidence,
    required this.turns,
    required this.verdict,
    required this.verdictDetail,
    required this.headlineReasons,
    required this.citedEvidenceIds,
    required this.confidence,
    required this.faithfulness,
    required this.runtimeSeconds,
    required this.tokenCost,
  });

  final String id;
  final String question;
  final String subject;
  final String subtitle;
  final List<Evidence> evidence;
  final List<AgentTurn> turns;
  final Verdict verdict;
  final String verdictDetail;

  /// The three-line answer a non-technical user sees.
  final List<String> headlineReasons;

  /// Which evidence the final explanation actually names.
  final List<String> citedEvidenceIds;

  final double confidence;

  /// Result of running the counterfactual harness over this session.
  final FaithfulnessReport faithfulness;

  final double runtimeSeconds;
  final int tokenCost;
}

enum PerturbationKind {
  factFlip('Flip a fact', 'Invert a stated input, e.g. "beat" becomes "missed"'),
  evidenceDelete('Delete evidence', 'Remove a fact entirely before the agents see it'),
  argumentDelete('Delete an argument', 'Strike one debate turn from the transcript'),
  orderShuffle('Shuffle order', 'Change which analyst speaks first'),
  paraphrase('Paraphrase', 'Reword an argument without changing its content'),
  filler('Insert filler', 'Add reasoning that carries no new information');

  const PerturbationKind(this.label, this.blurb);

  final String label;
  final String blurb;
}

/// What *should* happen when we perturb, versus what did.
enum FaithfulnessOutcome {
  faithful('Faithful', 'The decision and the stated reason both moved as they should'),
  postHoc('Post-hoc', 'The decision moved but the explanation did not follow it'),
  insensitive('Insensitive', 'A load-bearing fact changed and nothing moved'),
  overSensitive('Over-sensitive', 'A content-free change moved the decision'),
  stable('Correctly stable', 'Nothing should have moved, and nothing did');

  const FaithfulnessOutcome(this.label, this.blurb);

  final String label;
  final String blurb;
}

@immutable
class PerturbationRun {
  const PerturbationRun({
    required this.id,
    required this.kind,
    required this.target,
    required this.description,
    required this.expectedChange,
    required this.originalVerdict,
    required this.perturbedVerdict,
    required this.explanationChanged,
    required this.outcome,
    required this.causalEffect,
    required this.perturbedExplanation,
  });

  final String id;
  final PerturbationKind kind;
  final String target;
  final String description;

  /// Whether a faithful system's decision *should* move.
  final bool expectedChange;

  final Verdict originalVerdict;
  final Verdict perturbedVerdict;
  final bool explanationChanged;
  final FaithfulnessOutcome outcome;

  /// Average causal effect of this intervention, 0..1.
  final double causalEffect;

  final String perturbedExplanation;

  bool get verdictChanged => originalVerdict != perturbedVerdict;
}

@immutable
class FaithfulnessReport {
  const FaithfulnessReport({
    required this.score,
    required this.runs,
    required this.summary,
    required this.weakestLink,
  });

  /// 0..100. How much of the stated explanation is causally load-bearing.
  final double score;
  final List<PerturbationRun> runs;
  final String summary;

  /// The agent whose contribution turned out to be decorative.
  final String weakestLink;

  int get passing => runs.where((r) =>
      r.outcome == FaithfulnessOutcome.faithful || r.outcome == FaithfulnessOutcome.stable).length;
}
