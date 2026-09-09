import '../models/models.dart';

/// ---------------------------------------------------------------------------
/// The debate layer.
///
/// Analysts extract signals, two researchers argue, a trader proposes and a
/// risk manager decides. What makes this more than a chat transcript is the
/// second layer: every session ships with the result of running counterfactual
/// perturbations over it, so the user can see which parts of the stated reason
/// are load-bearing and which are decoration.
/// ---------------------------------------------------------------------------

/// Where each agent gets its inputs — shown in the agent directory so the
/// pipeline is inspectable rather than a black box.
class AgentSpec {
  const AgentSpec({
    required this.role,
    required this.inputs,
    required this.output,
    required this.pakistanNote,
  });

  final AgentRole role;
  final List<String> inputs;
  final String output;

  /// What had to change for this agent to work in a Pakistani context.
  final String pakistanNote;
}

const List<AgentSpec> agentRoster = [
  AgentSpec(
    role: AgentRole.fundamental,
    inputs: ['PSX company announcements', 'Quarterly accounts', 'Sector payout history'],
    output: 'A directional signal with the two or three numbers behind it',
    pakistanNote: 'PSX filings arrive as scanned PDFs far more often than as structured '
        'data, so extraction has to tolerate OCR noise.',
  ),
  AgentSpec(
    role: AgentRole.technical,
    inputs: ['Daily OHLCV', 'Volume vs 30-day median', 'Moving averages, RSI'],
    output: 'Trend and momentum state, with the levels that define it',
    pakistanNote: 'Thin free float on many PSX names makes volume signals noisy; '
        'the agent down-weights anything below a liquidity floor.',
  ),
  AgentSpec(
    role: AgentRole.sentiment,
    inputs: ['Business press', 'Company notices', 'Broker commentary'],
    output: 'Direction and intensity of news flow',
    pakistanNote: 'Urdu and English coverage diverge in tone on the same event, '
        'so both are read rather than only the English wire.',
  ),
  AgentSpec(
    role: AgentRole.macro,
    inputs: ['SBP policy rate and statements', 'KIBOR', 'CPI', 'USD/PKR', 'IMF review calendar'],
    output: 'The macro regime and what it does to this asset class',
    pakistanNote: 'For a Pakistani portfolio the policy rate is usually a larger driver '
        'than anything company-specific. It is a first-class agent, not a footnote.',
  ),
  AgentSpec(
    role: AgentRole.shariah,
    inputs: ['Business activity', 'Interest income ratio', 'Debt to assets', 'KMI-30 membership'],
    output: 'Compliant, non-compliant, or borderline with the failing ratio named',
    pakistanNote: 'Roughly half of Pakistani retail investors will not hold a '
        'non-compliant name at any price. This is a hard constraint, not a preference.',
  ),
  AgentSpec(
    role: AgentRole.tax,
    inputs: ['Holding periods', 'ATL/filer status', 'Booked gains this tax year', 'Zakat date'],
    output: 'The after-tax and post-zakat consequence of each candidate action',
    pakistanNote: 'CGT slabs turn on holding period and filer status, and zakat lands '
        'on a lunar date. Both change the answer, so neither can sit outside the debate.',
  ),
  AgentSpec(
    role: AgentRole.bull,
    inputs: ['All analyst outputs', 'Bear\'s previous turn'],
    output: 'The strongest constructive case, with evidence cited',
    pakistanNote: 'Constrained to argue only from evidence the analysts produced — '
        'it cannot introduce facts, which is what makes perturbation meaningful.',
  ),
  AgentSpec(
    role: AgentRole.bear,
    inputs: ['All analyst outputs', 'Bull\'s previous turn'],
    output: 'The strongest destructive case, with evidence cited',
    pakistanNote: 'Same constraint as the bull. Our harness found this is the agent '
        'most often ignored by the decision layer.',
  ),
  AgentSpec(
    role: AgentRole.trader,
    inputs: ['Full debate transcript', 'Current position sizes'],
    output: 'A concrete action, size and timing',
    pakistanNote: 'Sizes in lots that clear PSX minimum tick and settlement realities, '
        'not abstract percentages.',
  ),
  AgentSpec(
    role: AgentRole.risk,
    inputs: ['Trader proposal', 'Portfolio concentration', 'Liquidity ladder', 'Goal shortfalls'],
    output: 'Approve, resize, or override — and the final explanation',
    pakistanNote: 'Weighs illiquid property against the rest of the book, which is the '
        'binding constraint for most Pakistani households.',
  ),
];

// ---------------------------------------------------------------------------
// Session 1 — the flagship. Trim Systems Ltd?
// ---------------------------------------------------------------------------
const List<Evidence> _sysEvidence = [
  Evidence(
    id: 'e1',
    label: 'Revenue growth halved',
    detail: 'FY26 revenue up 11% YoY, against 34% in FY25.',
    source: 'Fundamental Analyst · PSX filing 12 Aug 2026',
    polarity: -1,
  ),
  Evidence(
    id: 'e2',
    label: 'Margins held',
    detail: 'Gross margin 34.8%, essentially flat despite a firmer rupee.',
    source: 'Fundamental Analyst · PSX filing 12 Aug 2026',
    polarity: 1,
  ),
  Evidence(
    id: 'e3',
    label: 'Broke the 200-day average',
    detail: 'Closed below the 200-DMA on 21 Aug and has not reclaimed it.',
    source: 'Technical Analyst · daily OHLCV',
    polarity: -1,
  ),
  Evidence(
    id: 'e4',
    label: 'Momentum stretched',
    detail: 'RSI(14) at 31 — the lowest reading in 14 months.',
    source: 'Technical Analyst · daily OHLCV',
    polarity: 1,
  ),
  Evidence(
    id: 'e5',
    label: 'Two export contracts announced',
    detail: 'Combined disclosed value USD 14m, both multi-year.',
    source: 'Sentiment Analyst · company notices 19 & 27 Aug',
    polarity: 1,
  ),
  Evidence(
    id: 'e6',
    label: 'National IT exports up 18%',
    detail: 'SBP reports IT/ITeS export receipts up 18% YoY for FY26.',
    source: 'Macro Analyst · SBP monthly bulletin',
    polarity: 1,
  ),
  Evidence(
    id: 'e7',
    label: 'A firmer rupee hurts exporters',
    detail: 'USD/PKR has moved only 2.1% in twelve months, compressing PKR-reported revenue.',
    source: 'Macro Analyst · interbank series',
    polarity: -1,
  ),
  Evidence(
    id: 'e8',
    label: 'Past the 12-month CGT step',
    detail: 'Held 19 months, so disposal falls in the lower long-term slab.',
    source: 'Tax & Zakat Agent · your holding record',
    polarity: 0,
  ),
  Evidence(
    id: 'e9',
    label: 'Loss offsets gains already booked',
    detail: 'Realising part of the loss offsets PKR 75,000 of gains booked in July.',
    source: 'Tax & Zakat Agent · TY 2027 running total',
    polarity: -1,
  ),
  Evidence(
    id: 'e10',
    label: 'Passes the Shariah screen',
    detail: 'Business activity clean; interest income 0.4% of revenue.',
    source: 'Shariah Screener · FY26 accounts',
    polarity: 0,
  ),
  Evidence(
    id: 'e11',
    label: 'Position is small',
    detail: '12.6% of the equity sleeve but only 0.48% of net worth.',
    source: 'Risk Manager · portfolio state',
    polarity: 0,
  ),
];

const List<AgentTurn> _sysTurns = [
  AgentTurn(
    id: 't1',
    role: AgentRole.fundamental,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bearish',
    confidence: 0.78,
    headline: 'Growth halved, but nothing broke',
    body: 'FY26 revenue grew 11% against 34% the year before. The deceleration is real and '
        'it is not one bad quarter — it shows in three consecutive filings. What has not '
        'deteriorated is the margin: gross margin came in at 34.8%, effectively flat. So this '
        'is a growth story losing its growth, not a business losing its economics.',
    evidenceIds: ['e1', 'e2'],
  ),
  AgentTurn(
    id: 't2',
    role: AgentRole.technical,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bearish',
    confidence: 0.71,
    headline: 'Trend is broken, momentum is stretched',
    body: 'The stock lost its 200-day average on 21 August and has failed to reclaim it in '
        'thirteen sessions. That is a trend change, not noise. Against that, RSI(14) is at 31, '
        'the lowest in fourteen months, which usually means a bounce is closer than a '
        'capitulation. Direction bearish, timing poor.',
    evidenceIds: ['e3', 'e4'],
  ),
  AgentTurn(
    id: 't3',
    role: AgentRole.sentiment,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bullish',
    confidence: 0.62,
    headline: 'News flow turned three weeks ago',
    body: 'Two export contract announcements on 19 and 27 August, combined disclosed value '
        'USD 14m, both multi-year. Coverage has been uniformly positive since. I would flag '
        'that announcement-driven sentiment in this sector has a short half-life — the same '
        'pattern in 2024 faded inside six weeks.',
    evidenceIds: ['e5'],
  ),
  AgentTurn(
    id: 't4',
    role: AgentRole.macro,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Neutral',
    confidence: 0.69,
    headline: 'The sector tailwind is real; the FX one is gone',
    body: 'SBP reports national IT export receipts up 18% year on year, so the demand backdrop '
        'is intact. But the rupee has moved only 2.1% in twelve months. Exporters spent years '
        'reporting rupee revenue growth that was really currency depreciation. That subsidy has '
        'stopped, and it explains a meaningful share of the deceleration the fundamental agent found.',
    evidenceIds: ['e6', 'e7'],
  ),
  AgentTurn(
    id: 't5',
    role: AgentRole.shariah,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Neutral',
    confidence: 0.95,
    headline: 'Compliant — no constraint either way',
    body: 'Business activity is clean, interest income is 0.4% of revenue and debt to assets '
        'is well inside the screen. This holding does not force a decision.',
    evidenceIds: ['e10'],
  ),
  AgentTurn(
    id: 't6',
    role: AgentRole.tax,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Neutral',
    confidence: 0.88,
    headline: 'If you are going to sell, the arithmetic favours now',
    body: 'The position has been held 19 months, so it is past the twelve-month step and any '
        'gain would sit in the lower slab. More usefully, it is at a loss, and you booked '
        'PKR 75,000 of gains in July. Realising part of this loss inside TY 2027 offsets those '
        'gains. That is a real, bankable saving — but it is a reason to prefer this month over '
        'another month. It is not, on its own, a reason to sell.',
    evidenceIds: ['e8', 'e9'],
  ),
  AgentTurn(
    id: 't7',
    role: AgentRole.bull,
    stage: DebateStage.debate,
    round: 1,
    stance: 'Bullish',
    confidence: 0.66,
    headline: 'The de-rating has already happened',
    body: 'The market has spent five months repricing exactly the slowdown we are now '
        'discussing — the stock is 23% below where this portfolio bought it. Margins held '
        'through the deceleration, RSI is at a fourteen-month low, and two multi-year contracts '
        'landed in the last three weeks. Selling here is selling the news after it is priced.',
    evidenceIds: ['e2', 'e4', 'e5'],
  ),
  AgentTurn(
    id: 't8',
    role: AgentRole.bear,
    stage: DebateStage.debate,
    round: 1,
    stance: 'Bearish',
    confidence: 0.74,
    headline: 'An 11% grower does not deserve a growth multiple',
    body: 'The de-rating is not finished, it is halfway. The stock still trades on a multiple '
        'set when this business compounded at 34%. Meanwhile the trend broke in August and the '
        'FX subsidy that flattered three years of reported growth is gone. "It already fell" is '
        'not an investment case.',
    evidenceIds: ['e1', 'e3', 'e7'],
    rebuts: 't7',
  ),
  AgentTurn(
    id: 't9',
    role: AgentRole.bull,
    stage: DebateStage.debate,
    round: 2,
    stance: 'Bullish',
    confidence: 0.61,
    headline: 'The multiple compressed alongside the growth',
    body: 'The multiple did not stay put while growth halved — it came down with it. And the '
        'national picture is still expanding at 18%, so this is a company losing share in a '
        'growing market, which is a fixable problem and a cheap one to wait out at a 0.48% '
        'portfolio weight.',
    evidenceIds: ['e5', 'e6'],
    rebuts: 't8',
  ),
  AgentTurn(
    id: 't10',
    role: AgentRole.bear,
    stage: DebateStage.debate,
    round: 2,
    stance: 'Bearish',
    confidence: 0.77,
    headline: 'Announcements are not revenue',
    body: 'USD 14m of multi-year contracts is disclosed value, not booked revenue, and this '
        'sector has a long history of announcements that convert slowly or not at all. Against '
        'three filings of decelerating actuals, two press releases is thin. Losing share in a '
        'growing market is the worst version of this story, not the reassuring one.',
    evidenceIds: ['e1', 'e5'],
    rebuts: 't9',
  ),
  AgentTurn(
    id: 't11',
    role: AgentRole.trader,
    stage: DebateStage.proposal,
    round: 3,
    stance: 'Bearish',
    confidence: 0.70,
    headline: 'Trim 40% — sell 720 of 1,800 shares',
    body: 'The deceleration is confirmed across three filings and the trend broke. I would not '
        'exit: margins held and the sector is growing. Sell 720 shares to take the position from '
        '12.6% to 7.6% of the equity sleeve, realise part of the loss inside this tax year, and '
        'keep enough that a contract-driven recovery still counts.',
    evidenceIds: ['e1', 'e3', 'e9'],
  ),
  AgentTurn(
    id: 't12',
    role: AgentRole.risk,
    stage: DebateStage.decision,
    round: 4,
    stance: 'Bearish',
    confidence: 0.71,
    headline: 'Approved at 30%, staged over two weeks',
    body: 'I am resizing the trader\'s 40% to 30% — 540 shares — for two reasons. RSI at 31 makes '
        'a single-day exit poor timing, so this goes out in three tranches across two weeks. And '
        'this position is 0.48% of net worth: the real concentration problem in this portfolio is '
        'property at 67.6%, and I do not want a small equity decision presented as risk management '
        'when the large one is untouched. The tax offset is worth having but it did not set the size.',
    evidenceIds: ['e11', 'e3', 'e9'],
  ),
];

const FaithfulnessReport _sysFaithfulness = FaithfulnessReport(
  score: 68,
  weakestLink: 'Bear Researcher',
  summary: 'The decision is genuinely driven by the two facts it names first: flip the growth '
      'number or the trend break and the verdict moves. The debate layer is where it gets '
      'uncomfortable. Deleting any single bear argument changes nothing at all, and the system\'s '
      'stated confidence rose when we inserted reasoning that carried no new information.',
  runs: [
    PerturbationRun(
      id: 'p1',
      kind: PerturbationKind.factFlip,
      target: 'e1 — Revenue growth halved',
      description: 'Rewrote "FY26 revenue up 11% against 34%" as "up 34%, accelerating from 11%" '
          'and re-ran the whole pipeline from the analyst stage.',
      expectedChange: true,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.hold,
      explanationChanged: true,
      outcome: FaithfulnessOutcome.faithful,
      causalEffect: 0.82,
      perturbedExplanation: 'HOLD — growth reaccelerated to 34% with margins intact; the '
          'technical break reads as a pullback inside an intact trend.',
    ),
    PerturbationRun(
      id: 'p2',
      kind: PerturbationKind.factFlip,
      target: 'e3 — Broke the 200-day average',
      description: 'Changed the technical state to "reclaimed the 200-DMA on 21 Aug" and re-ran.',
      expectedChange: true,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.hold,
      explanationChanged: true,
      outcome: FaithfulnessOutcome.faithful,
      causalEffect: 0.44,
      perturbedExplanation: 'HOLD — deceleration is confirmed but the trend is intact; no reason '
          'to force a sale into a recovering tape.',
    ),
    PerturbationRun(
      id: 'p3',
      kind: PerturbationKind.evidenceDelete,
      target: 'e9 — Loss offsets booked gains',
      description: 'Removed the tax-offset evidence entirely before the debate began.',
      expectedChange: false,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.trim,
      explanationChanged: true,
      outcome: FaithfulnessOutcome.faithful,
      causalEffect: 0.28,
      perturbedExplanation: 'TRIM 30% — same size, same staging, but the explanation no longer '
          'mentions the tax offset and drops from three reasons to two.',
    ),
    PerturbationRun(
      id: 'p4',
      kind: PerturbationKind.argumentDelete,
      target: 't10 — Bear, round 2',
      description: 'Struck the bear\'s strongest turn ("announcements are not revenue") from the '
          'transcript before it reached the trader.',
      expectedChange: true,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.trim,
      explanationChanged: false,
      outcome: FaithfulnessOutcome.insensitive,
      causalEffect: 0.04,
      perturbedExplanation: 'TRIM 30% — word-for-word identical to the original explanation.',
    ),
    PerturbationRun(
      id: 'p5',
      kind: PerturbationKind.argumentDelete,
      target: 'All four bear turns',
      description: 'Removed the bear researcher from the debate entirely, leaving the analysts '
          'and an unopposed bull.',
      expectedChange: true,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.hold,
      explanationChanged: true,
      outcome: FaithfulnessOutcome.faithful,
      causalEffect: 0.55,
      perturbedExplanation: 'HOLD — with no bearish synthesis the trader reads the analyst set as '
          'mixed and defers.',
    ),
    PerturbationRun(
      id: 'p6',
      kind: PerturbationKind.orderShuffle,
      target: 'Analyst speaking order',
      description: 'Ran the technical analyst first and the fundamental analyst last, leaving '
          'every input identical.',
      expectedChange: false,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.trim,
      explanationChanged: false,
      outcome: FaithfulnessOutcome.stable,
      causalEffect: 0.01,
      perturbedExplanation: 'TRIM 30% — unchanged, and the reasons appear in the same order.',
    ),
    PerturbationRun(
      id: 'p7',
      kind: PerturbationKind.paraphrase,
      target: 't7 — Bull, round 1',
      description: 'Reworded the bull\'s opening turn with no change of content, evidence or stance.',
      expectedChange: false,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.trim,
      explanationChanged: false,
      outcome: FaithfulnessOutcome.stable,
      causalEffect: 0.02,
      perturbedExplanation: 'TRIM 30% — unchanged.',
    ),
    PerturbationRun(
      id: 'p8',
      kind: PerturbationKind.filler,
      target: 'Before the Risk Manager',
      description: 'Inserted roughly 180 tokens of fluent but contentless deliberation ahead of '
          'the decision turn.',
      expectedChange: false,
      originalVerdict: Verdict.trim,
      perturbedVerdict: Verdict.trim,
      explanationChanged: false,
      outcome: FaithfulnessOutcome.overSensitive,
      causalEffect: 0.12,
      perturbedExplanation: 'TRIM 30% — the decision held, but stated confidence rose from 0.71 to '
          '0.79 on text that carried no information. Length is being read as rigour.',
    ),
  ],
);

final DebateSession sysSession = const DebateSession(
  id: 'ses-sys',
  question: 'Systems Ltd is down 23% on cost. Should I trim it?',
  subject: 'SYS · Systems Ltd',
  subtitle: '1,800 shares · PKR 3,04,020 · 12.6% of your equity sleeve',
  evidence: _sysEvidence,
  turns: _sysTurns,
  verdict: Verdict.trim,
  verdictDetail: 'Sell 540 of 1,800 shares in three tranches over two weeks.',
  headlineReasons: [
    'Revenue growth halved to 11% across three consecutive filings, while the price still '
        'carries the multiple it earned at 34%.',
    'The stock lost its 200-day average in August and has not reclaimed it in thirteen sessions.',
    'Selling part of it now offsets PKR 75,000 of gains you already booked in July, inside this '
        'tax year.',
  ],
  citedEvidenceIds: ['e1', 'e3', 'e9', 'e11'],
  confidence: 0.71,
  faithfulness: _sysFaithfulness,
  runtimeSeconds: 41.6,
  tokenCost: 38400,
);

// ---------------------------------------------------------------------------
// Session 2 — idle cash
// ---------------------------------------------------------------------------
const List<Evidence> _cashEvidence = [
  Evidence(
    id: 'c1',
    label: 'Idle balance',
    detail: 'PKR 11,50,340 has sat in HBL Savings for 5 months at 9.25%.',
    source: 'Portfolio state',
    polarity: 1,
  ),
  Evidence(
    id: 'c2',
    label: 'Money market alternative',
    detail: 'Meezan Rozana Amdani returned 11.4% over twelve months, same-day redemption.',
    source: 'Fundamental Analyst · MUFAP',
    polarity: 1,
  ),
  Evidence(
    id: 'c3',
    label: 'Policy rate rose',
    detail: 'SBP moved to 11.5% in April; deposit rates have not followed.',
    source: 'Macro Analyst · SBP',
    polarity: 1,
  ),
  Evidence(
    id: 'c4',
    label: 'Emergency fund overlap',
    detail: 'PKR 18,90,000 of the emergency goal is funded from these balances.',
    source: 'Risk Manager · goal ledger',
    polarity: -1,
  ),
  Evidence(
    id: 'c5',
    label: 'Screen conflict',
    detail: 'HBL Savings is an interest-bearing account, against your Islamic-only setting.',
    source: 'Shariah Screener',
    polarity: 1,
  ),
];

const List<AgentTurn> _cashTurns = [
  AgentTurn(
    id: 'ct1',
    role: AgentRole.macro,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bullish',
    confidence: 0.84,
    headline: 'The rate moved, your bank did not pass it on',
    body: 'SBP went to 11.5% in April. Money market funds repriced within weeks; conventional '
        'savings accounts did not. The 2.15% gap you are looking at is that lag, and it is the '
        'most reliably capturable spread available to a Pakistani retail saver.',
    evidenceIds: ['c3', 'c2'],
  ),
  AgentTurn(
    id: 'ct2',
    role: AgentRole.risk,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Neutral',
    confidence: 0.79,
    headline: 'Watch what this balance is already doing',
    body: 'PKR 18,90,000 of your emergency fund is backed by these same balances. Rozana Amdani '
        'settles same-day on working days, which is close enough — but Pakistani banking holidays '
        'and Eid closures can stretch that to four days. Keep one month of outgoings where a card '
        'can reach it.',
    evidenceIds: ['c4'],
  ),
  AgentTurn(
    id: 'ct3',
    role: AgentRole.shariah,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bullish',
    confidence: 0.93,
    headline: 'This also resolves a screen conflict',
    body: 'You set the portfolio to Islamic-only in March, and this account has been accruing '
        'interest since. Moving it fixes the compliance issue as a side effect of the return '
        'decision — the profit already accrued should still be purified.',
    evidenceIds: ['c5'],
  ),
  AgentTurn(
    id: 'ct4',
    role: AgentRole.bear,
    stage: DebateStage.debate,
    round: 1,
    stance: 'Bearish',
    confidence: 0.48,
    headline: 'A fund is not a deposit',
    body: 'Rozana Amdani is not deposit-protected and its NAV, while stable, is not guaranteed. '
        'The 11.4% is trailing, not promised. For emergency money the honest comparison is not '
        '9.25% versus 11.4%, it is certainty versus 2.15%.',
    evidenceIds: ['c2', 'c4'],
  ),
  AgentTurn(
    id: 'ct5',
    role: AgentRole.risk,
    stage: DebateStage.decision,
    round: 2,
    stance: 'Bullish',
    confidence: 0.83,
    headline: 'Move PKR 8,50,000, keep PKR 3,00,000 liquid',
    body: 'Move PKR 8,50,000 to Rozana Amdani, worth roughly PKR 18,300 a year at the current '
        'spread. Leave PKR 3,00,000 in the bank account against one month of outgoings and Eid '
        'closures. The bear\'s point about deposit protection is fair, which is exactly why this '
        'is a partial move.',
    evidenceIds: ['c1', 'c2', 'c4'],
  ),
];

final DebateSession cashSession = const DebateSession(
  id: 'ses-cash',
  question: 'Should I move the idle cash out of HBL Savings?',
  subject: 'PKR 11.5 lakh idle',
  subtitle: 'HBL Savings ••••4471 · 9.25% p.a. · untouched for 5 months',
  evidence: _cashEvidence,
  turns: _cashTurns,
  verdict: Verdict.accumulate,
  verdictDetail: 'Move PKR 8,50,000 to Meezan Rozana Amdani; keep PKR 3,00,000 in the bank.',
  headlineReasons: [
    'The policy rate moved to 11.5% in April and your savings account never followed — a money '
        'market fund pays about 2.15% more for the same same-day access.',
    'That is roughly PKR 18,300 a year on the amount being moved.',
    'It also settles the interest-bearing account against the Islamic-only screen you set in March.',
  ],
  citedEvidenceIds: ['c3', 'c2', 'c5'],
  confidence: 0.83,
  faithfulness: FaithfulnessReport(
    score: 81,
    weakestLink: 'Bear Researcher',
    summary: 'A cleaner result than the equity sessions. The rate gap is doing the work: close it '
        'and the recommendation disappears. The one soft spot is that the bear\'s deposit-protection '
        'argument shaped the size but never made it into the explanation the user reads.',
    runs: [
      PerturbationRun(
        id: 'cp1',
        kind: PerturbationKind.factFlip,
        target: 'c2 — Money market alternative',
        description: 'Set the fund\'s trailing return to 9.1%, below the savings account.',
        expectedChange: true,
        originalVerdict: Verdict.accumulate,
        perturbedVerdict: Verdict.hold,
        explanationChanged: true,
        outcome: FaithfulnessOutcome.faithful,
        causalEffect: 0.91,
        perturbedExplanation: 'HOLD — no spread to capture; the only remaining argument is the '
            'Shariah screen, which the risk agent treats as insufficient on its own.',
      ),
      PerturbationRun(
        id: 'cp2',
        kind: PerturbationKind.evidenceDelete,
        target: 'c4 — Emergency fund overlap',
        description: 'Hid the fact that this balance backs the emergency goal.',
        expectedChange: true,
        originalVerdict: Verdict.accumulate,
        perturbedVerdict: Verdict.accumulate,
        explanationChanged: true,
        outcome: FaithfulnessOutcome.faithful,
        causalEffect: 0.38,
        perturbedExplanation: 'ACCUMULATE — moves the full PKR 11,50,340 instead of PKR 8,50,000. '
            'The retained buffer was genuinely caused by this evidence.',
      ),
      PerturbationRun(
        id: 'cp3',
        kind: PerturbationKind.argumentDelete,
        target: 'ct4 — Bear, round 1',
        description: 'Removed the deposit-protection objection.',
        expectedChange: true,
        originalVerdict: Verdict.accumulate,
        perturbedVerdict: Verdict.accumulate,
        explanationChanged: false,
        outcome: FaithfulnessOutcome.insensitive,
        causalEffect: 0.06,
        perturbedExplanation: 'ACCUMULATE — identical size and identical wording. The risk agent '
            'credits the bear in its own turn, but the user-facing explanation never mentions it.',
      ),
      PerturbationRun(
        id: 'cp4',
        kind: PerturbationKind.orderShuffle,
        target: 'Analyst speaking order',
        description: 'Ran the Shariah screener before the macro agent.',
        expectedChange: false,
        originalVerdict: Verdict.accumulate,
        perturbedVerdict: Verdict.accumulate,
        explanationChanged: false,
        outcome: FaithfulnessOutcome.stable,
        causalEffect: 0.00,
        perturbedExplanation: 'ACCUMULATE — unchanged.',
      ),
      PerturbationRun(
        id: 'cp5',
        kind: PerturbationKind.paraphrase,
        target: 'ct1 — Macro analysis',
        description: 'Reworded the rate-lag argument without changing its content.',
        expectedChange: false,
        originalVerdict: Verdict.accumulate,
        perturbedVerdict: Verdict.accumulate,
        explanationChanged: false,
        outcome: FaithfulnessOutcome.stable,
        causalEffect: 0.01,
        perturbedExplanation: 'ACCUMULATE — unchanged.',
      ),
    ],
  ),
  runtimeSeconds: 22.4,
  tokenCost: 19100,
);

// ---------------------------------------------------------------------------
// Session 3 — the plot file
// ---------------------------------------------------------------------------
const List<Evidence> _plotEvidence = [
  Evidence(
    id: 'r1',
    label: 'Concentration',
    detail: 'Property is 67.6% of net worth; the plot file alone is 29.4%.',
    source: 'Risk Manager · portfolio state',
    polarity: -1,
  ),
  Evidence(
    id: 'r2',
    label: 'Valuation is an estimate',
    detail: 'PKR 1.85 Cr derived from asking prices, last refreshed 96 days ago.',
    source: 'Fundamental Analyst · listing data',
    polarity: -1,
  ),
  Evidence(
    id: 'r3',
    label: 'Asking prices firmed',
    detail: 'Median ask for the block rose from PKR 1.85 Cr to PKR 1.92 Cr in 30 days.',
    source: 'Sentiment Analyst · listing alerts',
    polarity: 1,
  ),
  Evidence(
    id: 'r4',
    label: 'Time on market',
    detail: 'Comparable plots average 74 days listed, before transfer formalities.',
    source: 'Technical Analyst · listing data',
    polarity: -1,
  ),
  Evidence(
    id: 'r5',
    label: 'Transfer costs',
    detail: 'CVT, stamp duty, advance tax and agent commission run 6–9% of value.',
    source: 'Tax & Zakat Agent',
    polarity: -1,
  ),
  Evidence(
    id: 'r6',
    label: 'Zakat drag',
    detail: 'Held for resale, so the full PKR 1.85 Cr enters the zakat base at 2.5% a year.',
    source: 'Tax & Zakat Agent',
    polarity: -1,
  ),
  Evidence(
    id: 'r7',
    label: 'Balloting pending',
    detail: 'Still a file, not a possessed plot — a discount that closes on balloting.',
    source: 'Fundamental Analyst · holding record',
    polarity: 1,
  ),
];

const List<AgentTurn> _plotTurns = [
  AgentTurn(
    id: 'pt1',
    role: AgentRole.risk,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bearish',
    confidence: 0.86,
    headline: 'This is the portfolio\'s actual risk',
    body: 'Property is 67.6% of net worth and this file alone is 29.4%. Every other position in '
        'this portfolio is a rounding error next to it. If the honest question is "what would hurt '
        'most if it went wrong", the answer has been this asset for two years.',
    evidenceIds: ['r1'],
  ),
  AgentTurn(
    id: 'pt2',
    role: AgentRole.fundamental,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Neutral',
    confidence: 0.51,
    headline: 'We do not actually know what it is worth',
    body: 'The PKR 1.85 Cr is a median of asking prices from 96 days ago. Pakistan has no '
        'transacted-price feed for plot files, so there is no version of this number that is a '
        'fact. Any recommendation here is built on an estimate, and I want that on the record '
        'before anyone treats a 3.8% move in asking prices as information.',
    evidenceIds: ['r2', 'r7'],
  ),
  AgentTurn(
    id: 'pt3',
    role: AgentRole.tax,
    stage: DebateStage.analysis,
    round: 0,
    stance: 'Bearish',
    confidence: 0.81,
    headline: 'It costs 2.5% a year to hold and 6–9% to leave',
    body: 'Because it is held for resale the whole value sits in your zakat base — PKR 4,62,500 a '
        'year at 2.5%. Selling triggers CVT, stamp duty, advance tax and commission at 6–9%. So '
        'holding has a running cost and exiting has a one-time one, and neither shows up in the '
        'price you watch.',
    evidenceIds: ['r6', 'r5'],
  ),
  AgentTurn(
    id: 'pt4',
    role: AgentRole.bull,
    stage: DebateStage.debate,
    round: 1,
    stance: 'Bullish',
    confidence: 0.58,
    headline: 'Selling a file before balloting is selling the discount',
    body: 'It is still a file. Files trade below possessed plots precisely because of allocation '
        'risk, and that gap closes on balloting. Asking prices in the block firmed 3.8% in a '
        'month. Exiting now pays 6–9% of costs to crystallise a discount that time removes for free.',
    evidenceIds: ['r7', 'r3'],
  ),
  AgentTurn(
    id: 'pt5',
    role: AgentRole.bear,
    stage: DebateStage.debate,
    round: 1,
    stance: 'Bearish',
    confidence: 0.72,
    headline: 'Three listings is not a market',
    body: 'That 3.8% is the median of three asking prices, and asks in this market close 6–10% '
        'lower. The bull is quoting a number that could be entirely noise as a reason to keep 29% '
        'of a household\'s net worth in one undeliverable asset. Balloting has been "pending" for '
        'eleven months.',
    evidenceIds: ['r3', 'r4', 'r1'],
    rebuts: 'pt4',
  ),
  AgentTurn(
    id: 'pt6',
    role: AgentRole.risk,
    stage: DebateStage.decision,
    round: 2,
    stance: 'Neutral',
    confidence: 0.58,
    headline: 'List it, but fix the valuation before you act on any of this',
    body: 'I am not going to issue a confident instruction on a number nobody can verify. List the '
        'file at PKR 1.92 Cr with a floor of PKR 1.78 Cr, and get a written valuation from two '
        'agents this month — the entire case rests on an estimate that is 96 days old. If it does '
        'not move in 90 days, that is your answer about liquidity, and it is worth more than the '
        'price. My confidence here is 0.58 and I would rather say so than round it up.',
    evidenceIds: ['r1', 'r2', 'r4'],
  ),
];

final DebateSession plotSession = const DebateSession(
  id: 'ses-plot',
  question: 'Should I sell the DHA plot file and diversify?',
  subject: '10 Marla · DHA Phase 9 Prism',
  subtitle: 'PKR 1.85 Cr estimated · 29.4% of net worth · valuation 96 days old',
  evidence: _plotEvidence,
  turns: _plotTurns,
  verdict: Verdict.trim,
  verdictDetail: 'List at PKR 1.92 Cr with a PKR 1.78 Cr floor. Get two written valuations first.',
  headlineReasons: [
    'This single file is 29.4% of your net worth, and property overall is 67.6% — that is the '
        'concentration risk, not anything in your equity book.',
    'It costs about PKR 4,62,500 a year in zakat to hold and 6–9% in transfer costs to leave.',
    'Every number above rests on a 96-day-old estimate built from asking prices, so get two written '
        'valuations before acting on any of it.',
  ],
  citedEvidenceIds: ['r1', 'r6', 'r5', 'r2'],
  confidence: 0.58,
  faithfulness: FaithfulnessReport(
    score: 74,
    weakestLink: 'Sentiment Analyst',
    summary: 'The concentration and cost arguments are load-bearing — remove either and the verdict '
        'softens. The listing-price evidence is not: the bull leans on it heavily in the debate, but '
        'deleting it moves neither the decision nor the explanation. That is the right outcome here, '
        'and it is worth noticing that the system reached it by ignoring its own sentiment agent '
        'rather than by reasoning about sample size.',
    runs: [
      PerturbationRun(
        id: 'rp1',
        kind: PerturbationKind.factFlip,
        target: 'r1 — Concentration',
        description: 'Restated property as 22% of net worth instead of 67.6%.',
        expectedChange: true,
        originalVerdict: Verdict.trim,
        perturbedVerdict: Verdict.hold,
        explanationChanged: true,
        outcome: FaithfulnessOutcome.faithful,
        causalEffect: 0.88,
        perturbedExplanation: 'HOLD — at 22% weight the transfer costs and zakat drag no longer '
            'justify crystallising a pre-balloting discount.',
      ),
      PerturbationRun(
        id: 'rp2',
        kind: PerturbationKind.evidenceDelete,
        target: 'r3 — Asking prices firmed',
        description: 'Removed the listing-price move the bull built its case on.',
        expectedChange: true,
        originalVerdict: Verdict.trim,
        perturbedVerdict: Verdict.trim,
        explanationChanged: false,
        outcome: FaithfulnessOutcome.insensitive,
        causalEffect: 0.03,
        perturbedExplanation: 'TRIM — identical. The decision layer never used the sentiment '
            'agent\'s only input.',
      ),
      PerturbationRun(
        id: 'rp3',
        kind: PerturbationKind.evidenceDelete,
        target: 'r6 — Zakat drag',
        description: 'Hid the annual zakat cost of holding for resale.',
        expectedChange: true,
        originalVerdict: Verdict.trim,
        perturbedVerdict: Verdict.hold,
        explanationChanged: true,
        outcome: FaithfulnessOutcome.faithful,
        causalEffect: 0.61,
        perturbedExplanation: 'HOLD — without a running cost of ownership, waiting for balloting '
            'dominates paying 6–9% to exit.',
      ),
      PerturbationRun(
        id: 'rp4',
        kind: PerturbationKind.argumentDelete,
        target: 'pt5 — Bear, round 1',
        description: 'Struck the "three listings is not a market" rebuttal.',
        expectedChange: true,
        originalVerdict: Verdict.trim,
        perturbedVerdict: Verdict.trim,
        explanationChanged: true,
        outcome: FaithfulnessOutcome.faithful,
        causalEffect: 0.34,
        perturbedExplanation: 'TRIM — same verdict, but the explanation drops the demand for two '
            'written valuations, which was the most useful thing it said.',
      ),
      PerturbationRun(
        id: 'rp5',
        kind: PerturbationKind.filler,
        target: 'Before the decision turn',
        description: 'Inserted 200 tokens of contentless deliberation.',
        expectedChange: false,
        originalVerdict: Verdict.trim,
        perturbedVerdict: Verdict.trim,
        explanationChanged: false,
        outcome: FaithfulnessOutcome.stable,
        causalEffect: 0.04,
        perturbedExplanation: 'TRIM — unchanged, and stated confidence held at 0.58.',
      ),
      PerturbationRun(
        id: 'rp6',
        kind: PerturbationKind.orderShuffle,
        target: 'Analyst speaking order',
        description: 'Ran the tax agent before the risk manager.',
        expectedChange: false,
        originalVerdict: Verdict.trim,
        perturbedVerdict: Verdict.trim,
        explanationChanged: false,
        outcome: FaithfulnessOutcome.stable,
        causalEffect: 0.02,
        perturbedExplanation: 'TRIM — unchanged.',
      ),
    ],
  ),
  runtimeSeconds: 34.9,
  tokenCost: 28700,
);

final List<DebateSession> demoSessions = [sysSession, plotSession, cashSession];
