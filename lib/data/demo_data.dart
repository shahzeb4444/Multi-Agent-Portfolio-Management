import '../models/models.dart';

/// ---------------------------------------------------------------------------
/// Demo dataset
///
/// Every figure here is illustrative, but the *shapes* are real: NSS profit
/// rates, gold quoted per tola, plot files valued from asking prices, a
/// committee slot, 15% dividend withholding for a filer, IT-export receipts
/// under the 0.25% final tax regime. The point of the POC is that the data
/// model survives contact with a Pakistani balance sheet.
///
/// Reference date for the whole demo.
/// ---------------------------------------------------------------------------
final DateTime kToday = DateTime(2026, 9, 9, 16, 20);

class Persona {
  static const String name = 'Ayesha Tariq';
  static const String initials = 'AT';
  static const String city = 'Lahore';
  static const String occupation = 'Product lead · salaried + IT export freelancing';
  static const bool isFiler = true;
  static const String cnicMasked = '35202-•••••••-4';
  static const String phoneMasked = '+92 301-•••-8820';
  static const String zakatDateNote = '12 Ramadan (locked to the lunar year)';
}

/// Market rates the whole app prices against.
class Rates {
  Rates._();

  static const double usdPkr = 291.40;
  static const double goldPerTola = 462136;
  static const double silverPerTola = 5240;
  static const double policyRate = 11.50;
  static const double kibor6m = 11.86;
  static const double cpiYoY = 7.05;
  static const double kse100 = 168420.55;

  /// Nisab thresholds. 87.48 g gold / 612.36 g silver, converted to tola then
  /// to rupees. The silver nisab is far lower, so it captures more people —
  /// the cautious and more commonly recommended basis.
  static double get nisabGold => goldPerTola * nisabGoldTola;
  static double get nisabSilver => silverPerTola * nisabSilverTola;

  /// The nisab weights in tola, so a price per tola gives the threshold.
  static const double nisabGoldTola = 87.48 / 11.6638;
  static const double nisabSilverTola = 612.36 / 11.6638;
}

// ---------------------------------------------------------------------------
// Holdings
// ---------------------------------------------------------------------------
final List<Holding> demoHoldings = [
  // --- Cash & bank -------------------------------------------------------
  Holding(
    id: 'cash-meezan',
    name: 'Meezan Bank — Current',
    subtitle: 'A/c ••••8820',
    assetClass: AssetClass.cash,
    value: 842400,
    invested: 842400,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 3)),
    institution: 'Meezan Bank',
    shariah: ShariahStatus.compliant,
    tags: ['Primary', 'Raast enabled'],
  ),
  Holding(
    id: 'cash-hbl',
    name: 'HBL — Savings',
    subtitle: 'A/c ••••4471 · profit 9.25% p.a.',
    assetClass: AssetClass.cash,
    value: 1150340,
    invested: 1150340,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 6)),
    institution: 'Habib Bank',
    incomePerMonth: 8867,
    shariah: ShariahStatus.nonCompliant,
    zakatBasisNote: 'Interest-bearing — profit portion should be purified, not spent.',
    tags: ['Idle'],
  ),
  Holding(
    id: 'cash-alfalah',
    name: 'Bank Alfalah — Salary',
    subtitle: 'A/c ••••2109',
    assetClass: AssetClass.cash,
    value: 318600,
    invested: 318600,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'Bank Alfalah',
  ),
  Holding(
    id: 'cash-sadapay',
    name: 'SadaPay',
    subtitle: 'Freelance receiving wallet',
    assetClass: AssetClass.cash,
    value: 61200,
    invested: 61200,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 9)),
    institution: 'SadaPay (EMI)',
  ),
  Holding(
    id: 'cash-easypaisa',
    name: 'Easypaisa',
    subtitle: 'Day-to-day wallet',
    assetClass: AssetClass.cash,
    value: 24500,
    invested: 24500,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 5)),
    institution: 'Telenor Microfinance Bank',
  ),

  // --- PSX equities ------------------------------------------------------
  Holding(
    id: 'eq-mebl',
    name: 'MEBL',
    subtitle: 'Meezan Bank Ltd',
    assetClass: AssetClass.equity,
    value: 462720,
    invested: 288000,
    quantity: 1200,
    unit: 'shares',
    unitPrice: 385.60,
    dayChangePct: 1.24,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.compliant,
    incomePerMonth: 4800,
    tags: ['KMI-30'],
  ),
  Holding(
    id: 'eq-luck',
    name: 'LUCK',
    subtitle: 'Lucky Cement Ltd',
    assetClass: AssetClass.equity,
    value: 423600,
    invested: 398400,
    quantity: 300,
    unit: 'shares',
    unitPrice: 1412.00,
    dayChangePct: -0.62,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.compliant,
    tags: ['KSE-30', 'Bought 8 Sep'],
  ),
  Holding(
    id: 'eq-ogdc',
    name: 'OGDC',
    subtitle: 'Oil & Gas Development Co',
    assetClass: AssetClass.equity,
    value: 429600,
    invested: 352500,
    quantity: 1500,
    unit: 'shares',
    unitPrice: 286.40,
    dayChangePct: 0.41,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.compliant,
    incomePerMonth: 6250,
    tags: ['State-linked'],
  ),
  Holding(
    id: 'eq-sys',
    name: 'SYS',
    subtitle: 'Systems Ltd',
    assetClass: AssetClass.equity,
    value: 304020,
    invested: 396000,
    quantity: 1800,
    unit: 'shares',
    unitPrice: 168.90,
    dayChangePct: -1.85,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.compliant,
    notes: 'Down 23% on cost. Held 19 months — past the 12-month CGT step.',
    tags: ['Tech', 'Loss position'],
  ),
  Holding(
    id: 'eq-ffc',
    name: 'FFC',
    subtitle: 'Fauji Fertilizer Co',
    assetClass: AssetClass.equity,
    value: 316470,
    invested: 241500,
    quantity: 700,
    unit: 'shares',
    unitPrice: 452.10,
    dayChangePct: 0.28,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.compliant,
    incomePerMonth: 11667,
    tags: ['High yield'],
  ),
  Holding(
    id: 'eq-hubc',
    name: 'HUBC',
    subtitle: 'Hub Power Co',
    assetClass: AssetClass.equity,
    value: 282000,
    invested: 264000,
    quantity: 1600,
    unit: 'shares',
    unitPrice: 176.25,
    dayChangePct: 0.74,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.review,
    incomePerMonth: 8000,
    notes: 'Interest income to total revenue sits just under the 5% screen.',
  ),
  Holding(
    id: 'eq-ubl',
    name: 'UBL',
    subtitle: 'United Bank Ltd',
    assetClass: AssetClass.equity,
    value: 186250,
    invested: 152000,
    quantity: 500,
    unit: 'shares',
    unitPrice: 372.50,
    dayChangePct: 1.02,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 2)),
    institution: 'AKD Securities · CDC ••••0447',
    shariah: ShariahStatus.nonCompliant,
    incomePerMonth: 6875,
    notes: 'Conventional bank — fails the business-activity screen outright.',
    tags: ['Flagged'],
  ),

  // --- Mutual funds & pension -------------------------------------------
  Holding(
    id: 'fund-mif',
    name: 'Meezan Islamic Fund',
    subtitle: 'Islamic equity · Al Meezan',
    assetClass: AssetClass.funds,
    value: 1840000,
    invested: 1350000,
    quantity: 18240.52,
    unit: 'units',
    unitPrice: 100.87,
    dayChangePct: 0.66,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 20)),
    institution: 'Al Meezan Investments',
    shariah: ShariahStatus.compliant,
    tags: ['NAV from MUFAP'],
  ),
  Holding(
    id: 'fund-rozana',
    name: 'Meezan Rozana Amdani',
    subtitle: 'Islamic money market · daily payout',
    assetClass: AssetClass.funds,
    value: 1268400,
    invested: 1180000,
    quantity: 24515.30,
    unit: 'units',
    unitPrice: 51.74,
    dayChangePct: 0.03,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 20)),
    institution: 'Al Meezan Investments',
    shariah: ShariahStatus.compliant,
    incomePerMonth: 11380,
    tags: ['Cash alternative'],
  ),
  Holding(
    id: 'fund-nbp',
    name: 'NBP Islamic Sarmaya Izafa',
    subtitle: 'Asset allocation fund',
    assetClass: AssetClass.funds,
    value: 640000,
    invested: 600000,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 20)),
    institution: 'NBP Fund Management',
    shariah: ShariahStatus.compliant,
  ),
  Holding(
    id: 'fund-vps',
    name: 'Meezan Tahaffuz Pension Fund',
    subtitle: 'Voluntary Pension Scheme · 60/30/10',
    assetClass: AssetClass.funds,
    value: 1120000,
    invested: 840000,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.locked,
    lastPriced: kToday.subtract(const Duration(hours: 20)),
    institution: 'Al Meezan Investments',
    shariah: ShariahStatus.compliant,
    zakatable: false,
    zakatBasisNote: 'Not accessible before 60 — most scholars defer zakat until withdrawal.',
    notes: 'Contributions carry a tax credit under s.63 of the Income Tax Ordinance.',
    tags: ['Tax credit'],
  ),

  // --- Savings & fixed income -------------------------------------------
  Holding(
    id: 'nss-dsc',
    name: 'Defence Savings Certificate',
    subtitle: '10 year · 10.24% p.a. · CDNS',
    assetClass: AssetClass.savings,
    value: 1500000,
    invested: 1200000,
    valuationSource: ValuationSource.contractual,
    liquidity: Liquidity.weeks,
    lastPriced: kToday.subtract(const Duration(days: 8)),
    institution: 'Central Directorate of National Savings',
    shariah: ShariahStatus.nonCompliant,
    zakatBasisNote: 'Principal is zakatable. Profit is riba-based — purification applies.',
    notes: 'Encashable early with a profit penalty.',
  ),
  Holding(
    id: 'nss-ric',
    name: 'Regular Income Certificate',
    subtitle: '5 year · 11.52% p.a. · monthly profit',
    assetClass: AssetClass.savings,
    value: 1000000,
    invested: 1000000,
    valuationSource: ValuationSource.contractual,
    liquidity: Liquidity.weeks,
    lastPriced: kToday.subtract(const Duration(days: 8)),
    institution: 'Central Directorate of National Savings',
    incomePerMonth: 9600,
    shariah: ShariahStatus.nonCompliant,
  ),
  Holding(
    id: 'td-alfalah',
    name: 'Alfalah Term Deposit',
    subtitle: '1 year · 10.75% · matures 14 Feb 2027',
    assetClass: AssetClass.savings,
    value: 800000,
    invested: 800000,
    valuationSource: ValuationSource.contractual,
    liquidity: Liquidity.locked,
    lastPriced: kToday.subtract(const Duration(days: 14)),
    institution: 'Bank Alfalah',
    shariah: ShariahStatus.nonCompliant,
  ),
  Holding(
    id: 'pb-premium',
    name: 'Premium Prize Bonds',
    subtitle: '6 × Rs 40,000 · registered to CNIC',
    assetClass: AssetClass.savings,
    value: 240000,
    invested: 240000,
    quantity: 6,
    unit: 'bonds',
    unitPrice: 40000,
    valuationSource: ValuationSource.contractual,
    liquidity: Liquidity.weeks,
    lastPriced: kToday.subtract(const Duration(days: 21)),
    institution: 'Central Directorate of National Savings',
    incomePerMonth: 2100,
    notes: 'Bi-annual profit plus quarterly draw. Face value never moves.',
    tags: ['Next draw 10 Sep'],
  ),

  // --- Gold ---------------------------------------------------------------
  Holding(
    id: 'gold-physical',
    name: 'Physical gold',
    subtitle: '8.00 tola · 22K bangles and coins',
    assetClass: AssetClass.gold,
    value: 3697088,
    invested: 2080000,
    quantity: 8,
    unit: 'tola',
    unitPrice: Rates.goldPerTola,
    dayChangePct: -0.22,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 4)),
    institution: 'Home safe · Lahore',
    zakatBasisNote: 'Jewellery for personal use is still zakatable in the Hanafi position.',
    notes: 'Priced at the Karachi Saraafa rate. Sale realises 3–6% below quote.',
    tags: ['Inflation hedge'],
  ),
  Holding(
    id: 'gold-digital',
    name: 'Digital gold',
    subtitle: '1.50 tola · vaulted, monthly instalment',
    assetClass: AssetClass.gold,
    value: 693204,
    invested: 540000,
    quantity: 1.5,
    unit: 'tola',
    unitPrice: Rates.goldPerTola,
    dayChangePct: -0.22,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.days,
    lastPriced: kToday.subtract(const Duration(hours: 4)),
    institution: 'Vaulted gold plan',
    tags: ['Rs 25,000/mo'],
  ),

  // --- Property -----------------------------------------------------------
  Holding(
    id: 'prop-dha',
    name: '10 Marla plot file',
    subtitle: 'DHA Phase 9 Prism, Block D · Lahore',
    assetClass: AssetClass.property,
    value: 18500000,
    invested: 11200000,
    valueLow: 17200000,
    valueHigh: 19800000,
    valuationSource: ValuationSource.estimated,
    liquidity: Liquidity.weeks,
    lastPriced: kToday.subtract(const Duration(days: 96)),
    institution: 'File · transfer pending balloting',
    zakatBasisNote: 'Bought to resell, so the full market value enters the zakat base.',
    notes: 'Estimated from 11 comparable asking prices. No transacted-price feed exists.',
    tags: ['Illiquid', 'Estimate is 96 days old'],
  ),
  Holding(
    id: 'prop-gulberg',
    name: '2-bed apartment',
    subtitle: 'Gulberg III, Lahore · tenanted',
    assetClass: AssetClass.property,
    value: 24000000,
    invested: 17500000,
    valuationSource: ValuationSource.manual,
    liquidity: Liquidity.weeks,
    lastPriced: kToday.subtract(const Duration(days: 210)),
    institution: 'Own name · registered',
    incomePerMonth: 145000,
    zakatable: false,
    zakatBasisNote: 'Held to rent, not to trade — the capital is exempt, the rent is not.',
    notes: 'Yield 7.25% gross. Lease renews 01 Jan 2027.',
    tags: ['Rented', 'Valuation 7 months old'],
  ),

  // --- Committee ----------------------------------------------------------
  Holding(
    id: 'bc-modeltown',
    name: 'Ladies Committee — Model Town',
    subtitle: 'Rs 50,000 × 20 · month 9 of 20',
    assetClass: AssetClass.committee,
    value: 400000,
    invested: 400000,
    valuationSource: ValuationSource.contractual,
    liquidity: Liquidity.locked,
    lastPriced: kToday.subtract(const Duration(days: 6)),
    institution: 'Organised by Zainab M.',
    notes: 'Your slot is month 14. Payout Rs 10,00,000.',
    tags: ['5 months to payout'],
  ),

  // --- Foreign & FX -------------------------------------------------------
  Holding(
    id: 'fx-meezan-fcy',
    name: 'Foreign currency account',
    subtitle: 'USD 6,000 · Meezan FCY',
    assetClass: AssetClass.foreign,
    value: 1748400,
    invested: 1602000,
    quantity: 6000,
    unit: 'USD',
    unitPrice: Rates.usdPkr,
    dayChangePct: 0.11,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 3)),
    institution: 'Meezan Bank',
    notes: 'Export proceeds. Retention rules apply to the freelance portion.',
    tags: ['Rupee hedge'],
  ),
  Holding(
    id: 'fx-wise',
    name: 'Wise balance',
    subtitle: 'USD 4,200 · client receipts',
    assetClass: AssetClass.foreign,
    value: 1223880,
    invested: 1180000,
    quantity: 4200,
    unit: 'USD',
    unitPrice: Rates.usdPkr,
    dayChangePct: 0.11,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(hours: 3)),
    institution: 'Wise',
    tags: ['Freelance'],
  ),
  Holding(
    id: 'fx-btc',
    name: 'Bitcoin',
    subtitle: '0.045 BTC · self-custody',
    assetClass: AssetClass.foreign,
    value: 1442430,
    invested: 890000,
    quantity: 0.045,
    unit: 'BTC',
    dayChangePct: 2.31,
    valuationSource: ValuationSource.market,
    liquidity: Liquidity.instant,
    lastPriced: kToday.subtract(const Duration(minutes: 40)),
    institution: 'Hardware wallet',
    shariah: ShariahStatus.review,
    notes: 'Banking channels for crypto remain restricted in Pakistan. Held and '
        'declared at your own risk — we track it, we do not move it.',
    tags: ['Regulatory grey area'],
  ),
];

// ---------------------------------------------------------------------------
// Liabilities
// ---------------------------------------------------------------------------
final List<Liability> demoLiabilities = [
  Liability(
    id: 'lia-ijarah',
    name: 'Car Ijarah — Honda City',
    institution: 'Meezan Bank',
    outstanding: 1850000,
    monthlyPayment: 62400,
    ratePct: 12.4,
    endsOn: DateTime(2028, 5, 1),
    isIslamic: true,
    zakatDeductible: true,
  ),
  Liability(
    id: 'lia-card',
    name: 'Credit card',
    institution: 'HBL',
    outstanding: 184300,
    monthlyPayment: 18430,
    ratePct: 43.5,
    endsOn: DateTime(2027, 3, 1),
    zakatDeductible: true,
  ),
];

// ---------------------------------------------------------------------------
// Committee
// ---------------------------------------------------------------------------
final Committee demoCommittee = Committee(
  id: 'bc-modeltown',
  name: 'Ladies Committee — Model Town',
  monthlyAmount: 50000,
  members: 20,
  currentMonth: 9,
  myPayoutMonth: 14,
  organiser: 'Zainab M.',
  startedOn: DateTime(2026, 1, 5),
);

// ---------------------------------------------------------------------------
// Goals
// ---------------------------------------------------------------------------
final List<Goal> demoGoals = [
  Goal(
    id: 'goal-hajj',
    name: 'Hajj for two',
    icon: '🕋',
    targetToday: 3600000,
    saved: 1420000,
    targetDate: DateTime(2029, 5, 1),
    monthly: 55000,
    inflationPct: 11,
    note: 'Package cost tracks the rupee more than local inflation.',
  ),
  Goal(
    id: 'goal-emergency',
    name: 'Emergency fund',
    icon: '🛡️',
    targetToday: 2100000,
    saved: 1890000,
    targetDate: DateTime(2027, 3, 1),
    monthly: 40000,
    inflationPct: 7.05,
    note: '6 months of household outgoings. Must stay same-day liquid.',
  ),
  Goal(
    id: 'goal-education',
    name: "Hania's university",
    icon: '🎓',
    targetToday: 8500000,
    saved: 960000,
    targetDate: DateTime(2038, 8, 1),
    monthly: 35000,
    inflationPct: 12,
    note: 'Private university fees have outrun CPI every year since 2019.',
  ),
  Goal(
    id: 'goal-house',
    name: 'Home upgrade — down payment',
    icon: '🏡',
    targetToday: 6000000,
    saved: 2450000,
    targetDate: DateTime(2028, 12, 1),
    monthly: 70000,
    inflationPct: 9,
  ),
];

// ---------------------------------------------------------------------------
// Market rail
// ---------------------------------------------------------------------------
final List<MarketQuote> demoQuotes = [
  const MarketQuote(
    symbol: 'KSE-100',
    name: 'Pakistan Stock Exchange',
    value: 168420.55,
    changePct: 0.84,
    unit: '',
    history: [151, 148, 153, 159, 157, 162, 166, 163, 167, 165, 168, 168.4],
  ),
  const MarketQuote(
    symbol: 'GOLD',
    name: 'Per tola, Karachi',
    value: 462136,
    changePct: -0.22,
    unit: 'PKR',
    history: [392, 401, 415, 428, 424, 437, 449, 455, 451, 460, 463, 462],
  ),
  const MarketQuote(
    symbol: 'USD/PKR',
    name: 'Interbank',
    value: 291.40,
    changePct: 0.11,
    unit: '',
    history: [279, 281, 282, 284, 285, 286, 288, 287, 289, 290, 291, 291.4],
  ),
  const MarketQuote(
    symbol: 'SBP RATE',
    name: 'Policy rate',
    value: 11.50,
    changePct: 0,
    unit: '%',
    history: [13, 13, 12.5, 12.5, 12, 12, 11, 11, 10.5, 10.5, 11.5, 11.5],
  ),
  const MarketQuote(
    symbol: 'KIBOR 6M',
    name: 'Benchmark lending',
    value: 11.86,
    changePct: 0.34,
    unit: '%',
    history: [13.2, 13.1, 12.7, 12.6, 12.2, 12.1, 11.4, 11.3, 11.0, 11.1, 11.8, 11.86],
  ),
  const MarketQuote(
    symbol: 'CPI',
    name: 'Inflation, YoY',
    value: 7.05,
    changePct: -0.42,
    unit: '%',
    history: [11.8, 10.9, 9.7, 9.1, 8.4, 8.0, 7.6, 7.9, 7.4, 7.2, 7.5, 7.05],
  ),
];

/// 24 months of net worth, in PKR. Steps up in month 15 when the plot file was
/// revalued — a reminder that a big part of this curve is an estimate, not a
/// trade.
final List<double> demoNetWorthHistory = [
  41200000, 41850000, 42100000, 41700000, 43050000, 43900000,
  44300000, 45100000, 44600000, 46200000, 47400000, 48050000,
  48900000, 49700000, 54200000, 55100000, 55800000, 56900000,
  57600000, 58900000, 59400000, 60800000, 61900000, 62881872,
];

// ---------------------------------------------------------------------------
// Connected sources
// ---------------------------------------------------------------------------
final List<SourceConnection> demoSources = [
  const SourceConnection(
    id: 'src-meezan',
    name: 'Meezan Bank',
    detail: 'SMS alerts from 8558 · A/c ••••8820',
    channel: SignalChannel.sms,
    connected: true,
    signalsThisMonth: 34,
    accuracyPct: 98.2,
  ),
  const SourceConnection(
    id: 'src-hbl',
    name: 'HBL',
    detail: 'SMS alerts from HBL · A/c ••••4471',
    channel: SignalChannel.sms,
    connected: true,
    signalsThisMonth: 21,
    accuracyPct: 97.1,
  ),
  const SourceConnection(
    id: 'src-alfalah',
    name: 'Bank Alfalah',
    detail: 'SMS alerts from Alfalah · A/c ••••2109',
    channel: SignalChannel.sms,
    connected: true,
    signalsThisMonth: 9,
    accuracyPct: 99.0,
  ),
  const SourceConnection(
    id: 'src-jazzcash',
    name: 'JazzCash',
    detail: 'SMS alerts from 4444',
    channel: SignalChannel.sms,
    connected: true,
    signalsThisMonth: 17,
    accuracyPct: 91.4,
  ),
  const SourceConnection(
    id: 'src-easypaisa',
    name: 'Easypaisa',
    detail: 'SMS alerts from 3737',
    channel: SignalChannel.sms,
    connected: true,
    signalsThisMonth: 12,
    accuracyPct: 92.8,
  ),
  const SourceConnection(
    id: 'src-gmail',
    name: 'Gmail — statements',
    detail: 'Read-only, filtered to 6 senders',
    channel: SignalChannel.email,
    connected: true,
    signalsThisMonth: 23,
    accuracyPct: 96.5,
    onDevice: false,
  ),
  const SourceConnection(
    id: 'src-akd',
    name: 'AKD Securities',
    detail: 'Contract notes to your inbox',
    channel: SignalChannel.email,
    connected: true,
    signalsThisMonth: 6,
    accuracyPct: 99.4,
    onDevice: false,
  ),
  const SourceConnection(
    id: 'src-zameen',
    name: 'Property listing alerts',
    detail: 'Saved search: DHA Phase 9 Prism, 10 marla',
    channel: SignalChannel.email,
    connected: true,
    signalsThisMonth: 4,
    accuracyPct: 61.0,
    onDevice: false,
  ),
  const SourceConnection(
    id: 'src-cdns',
    name: 'National Savings',
    detail: 'Not connected — CDNS sends no alerts',
    channel: SignalChannel.manual,
    connected: false,
    signalsThisMonth: 0,
    accuracyPct: 0,
  ),
];

// ---------------------------------------------------------------------------
// Inbox signals
// ---------------------------------------------------------------------------
final List<Signal> demoSignals = [
  Signal(
    id: 'sig-luck',
    channel: SignalChannel.email,
    sender: 'contractnotes@akdsecurities.com',
    receivedAt: DateTime(2026, 9, 8, 16, 42),
    kind: SignalKind.buy,
    title: 'Bought 300 LUCK at PKR 1,412.00',
    amount: 424383.66,
    confidence: 0.97,
    targetAssetClass: AssetClass.equity,
    targetHoldingId: 'eq-luck',
    rawText: 'AKD Securities Ltd — Contract Note CN-4471182\n'
        'Account: 03-08812-0447 (AYESHA TARIQ)\n'
        'Trade date: 08-Sep-2026   Settlement: T+2\n'
        'BUY 300 LUCK @ PKR 1,412.00\n'
        'Gross PKR 423,600.00 | Commission PKR 635.40 | CDC & SECP PKR 148.26\n'
        'Net payable PKR 424,383.66',
    fields: [
      ParsedField(label: 'Symbol', value: 'LUCK', confidence: 0.99, evidence: 'BUY 300 LUCK'),
      ParsedField(label: 'Quantity', value: '300 shares', confidence: 0.99, evidence: 'BUY 300 LUCK'),
      ParsedField(label: 'Price', value: 'PKR 1,412.00', confidence: 0.99, evidence: '@ PKR 1,412.00'),
      ParsedField(label: 'Charges', value: 'PKR 783.66', confidence: 0.94, evidence: 'Commission PKR 635.40 | CDC & SECP PKR 148.26'),
      ParsedField(label: 'Settles', value: '10 Sep 2026 (T+2)', confidence: 0.90, evidence: 'Settlement: T+2'),
    ],
    proposal: 'Add 300 LUCK to your CDC sub-account and debit PKR 4,24,384 from Meezan Current.',
    taxNote: 'Starts a fresh CGT holding clock. Selling before 08 Sep 2027 lands in the higher slab.',
    ruleTrace: [
      'Sender matches trusted broker allow-list (AKD Securities)',
      'Template matched: akd.contract_note.v3 — 11 of 11 anchors found',
      'Symbol LUCK resolved against the PSX listed-securities table',
      'Cross-checked net payable against gross + charges — reconciles to PKR 0.00',
      'Existing holding eq-luck found; merging rather than creating',
    ],
  ),
  Signal(
    id: 'sig-rent',
    channel: SignalChannel.sms,
    sender: 'Meezan (8558)',
    receivedAt: DateTime(2026, 9, 5, 15, 12),
    kind: SignalKind.income,
    title: 'PKR 1,45,000 received — looks like rent',
    amount: 145000,
    confidence: 0.86,
    targetAssetClass: AssetClass.property,
    targetHoldingId: 'prop-gulberg',
    rawText: 'Meezan Bank: Rs.145,000.00 credited to A/c ***8820 from '
        'RAZA AHMED via RAAST on 05-SEP-26 15:12. Avl Bal Rs.842,400.00',
    fields: [
      ParsedField(label: 'Amount', value: 'PKR 1,45,000', confidence: 0.99, evidence: 'Rs.145,000.00 credited'),
      ParsedField(label: 'From', value: 'Raza Ahmed', confidence: 0.95, evidence: 'from RAZA AHMED'),
      ParsedField(label: 'Rail', value: 'Raast', confidence: 0.98, evidence: 'via RAAST'),
      ParsedField(label: 'Classified as', value: 'Rental income — Gulberg apartment', confidence: 0.71, evidence: 'RAZA AHMED'),
    ],
    proposal: 'Book PKR 1,45,000 as September rent against the Gulberg apartment.',
    warning: 'The tenant link is inferred from eight identical monthly transfers, '
        'not from anything the bank confirms. Rename the sender to lock it in.',
    taxNote: 'Property income for TY 2027 reaches PKR 17,40,000 — above the PKR 3,00,000 exemption.',
    ruleTrace: [
      'Sender 8558 matched to Meezan Bank credit-alert template',
      'Amount and account parsed with high confidence',
      'Counterparty RAZA AHMED seen 8× at PKR 1,45,000 on days 3–6 of the month',
      'Recurring-payer heuristic fired → proposed category "rental income"',
      'Category confidence capped at 0.71: no user confirmation of this payer yet',
    ],
  ),
  Signal(
    id: 'sig-zameen',
    channel: SignalChannel.email,
    sender: 'alerts@property-listings.pk',
    receivedAt: DateTime(2026, 9, 7, 9, 5),
    kind: SignalKind.valuation,
    title: 'Your DHA Phase 9 plot may be worth 3.8% more',
    amount: 19200000,
    confidence: 0.55,
    targetAssetClass: AssetClass.property,
    targetHoldingId: 'prop-dha',
    rawText: 'Saved search: 10 Marla · DHA Phase 9 Prism · Block D\n'
        '3 new listings this week.\n'
        'Median asking PKR 1.92 Cr (30 days ago: PKR 1.85 Cr)\n'
        'Listings: 1.88 Cr · 1.92 Cr · 1.97 Cr\n'
        'Average days on market: 74',
    fields: [
      ParsedField(label: 'Median asking', value: 'PKR 1.92 Cr', confidence: 0.88, evidence: 'Median asking PKR 1.92 Cr'),
      ParsedField(label: 'Sample size', value: '3 listings', confidence: 0.99, evidence: '3 new listings this week'),
      ParsedField(label: 'Suggested value', value: 'PKR 1.79 Cr', confidence: 0.42, evidence: 'Median asking PKR 1.92 Cr'),
    ],
    proposal: 'Re-estimate the plot at PKR 1.79 Cr — the median asking price less a 7% negotiation gap.',
    warning: 'These are asking prices, not transacted prices. Pakistani plot listings '
        'typically close 6–10% below ask, and three listings is a thin sample. '
        'Accepting this marks the holding as an estimate, not a valuation.',
    ruleTrace: [
      'Listing alert matched to holding prop-dha by locality + plot size',
      'Median of 3 asking prices computed: PKR 1.92 Cr',
      'Applied ask-to-close discount of 7% from 214 historical DHA Lahore transfers',
      'Confidence held at 0.55 — sample size below the n≥8 threshold',
      'Flagged: no transacted-price feed exists for Pakistani plot files',
    ],
  ),
  Signal(
    id: 'sig-committee',
    channel: SignalChannel.sms,
    sender: 'JazzCash (4444)',
    receivedAt: DateTime(2026, 9, 3, 11, 28),
    kind: SignalKind.contribution,
    title: 'PKR 50,000 sent — committee instalment?',
    amount: 50000,
    confidence: 0.62,
    status: SignalStatus.needsInput,
    targetAssetClass: AssetClass.committee,
    targetHoldingId: 'bc-modeltown',
    rawText: 'JazzCash: You have sent Rs 50,000 to 0301-4478821 (ZAINAB M). '
        'TID 992817441. Fee Rs 0. Bal Rs 24,500. 03-Sep-26 11:28',
    fields: [
      ParsedField(label: 'Amount', value: 'PKR 50,000', confidence: 0.99, evidence: 'sent Rs 50,000'),
      ParsedField(label: 'To', value: 'Zainab M. (0301-4478821)', confidence: 0.97, evidence: 'to 0301-4478821 (ZAINAB M)'),
      ParsedField(label: 'Classified as', value: 'Committee month 9 of 20', confidence: 0.62, evidence: 'ZAINAB M'),
    ],
    proposal: 'Record month 9 of the Model Town committee. Paid in rises to PKR 4,50,000.',
    warning: 'A committee payment and an ordinary transfer look identical on the wire. '
        'This is a guess from eight prior transfers of the same amount to the same number.',
    ruleTrace: [
      'JazzCash P2P template matched',
      'Recipient 0301-4478821 seen 8× at exactly PKR 50,000, monthly',
      'Matched against committee bc-modeltown (organiser "Zainab M.", Rs 50,000/mo)',
      'No structural evidence a committee exists — Pakistan has no committee registry',
      'Held for confirmation: classifying this as an expense would understate net worth',
    ],
  ),
  Signal(
    id: 'sig-dividend',
    channel: SignalChannel.email,
    sender: 'registrar@cdcpakistan.com',
    receivedAt: DateTime(2026, 9, 2, 10, 15),
    kind: SignalKind.income,
    title: 'FFC interim dividend — PKR 35,700 net',
    amount: 35700,
    confidence: 0.95,
    targetAssetClass: AssetClass.equity,
    targetHoldingId: 'eq-ffc',
    rawText: 'CDC Share Registrar Services\n'
        'FAUJI FERTILIZER COMPANY LIMITED — Interim Dividend 2026\n'
        'Holding: 700 shares @ Rs 60.00/share\n'
        'Gross PKR 42,000.00\n'
        'Less: tax deducted u/s 150 @ 15% — PKR 6,300.00\n'
        'Net credited to A/c ***4471 on 02-Sep-2026: PKR 35,700.00',
    fields: [
      ParsedField(label: 'Company', value: 'FFC', confidence: 0.99, evidence: 'FAUJI FERTILIZER COMPANY LIMITED'),
      ParsedField(label: 'Gross', value: 'PKR 42,000', confidence: 0.99, evidence: 'Gross PKR 42,000.00'),
      ParsedField(label: 'Tax withheld', value: 'PKR 6,300 (15%)', confidence: 0.99, evidence: 'tax deducted u/s 150 @ 15%'),
      ParsedField(label: 'Net', value: 'PKR 35,700', confidence: 0.99, evidence: 'PKR 35,700.00'),
    ],
    proposal: 'Book PKR 35,700 dividend income and PKR 6,300 of tax already paid.',
    taxNote: 'Withholding at 15% confirms you are on the Active Taxpayer List. '
        'Off the ATL this would have been 30% — PKR 6,300 more, on this dividend alone.',
    ruleTrace: [
      'CDC registrar template matched (12 anchors)',
      'FFC mapped to holding eq-ffc — 700 shares reconciles exactly',
      'Withholding rate 15% read from the message, not assumed',
      'Filer status inferred from the applied rate and written to your tax profile',
    ],
  ),
  Signal(
    id: 'sig-wise',
    channel: SignalChannel.email,
    sender: 'noreply@wise.com',
    receivedAt: DateTime(2026, 9, 6, 20, 3),
    kind: SignalKind.income,
    title: 'USD 1,240 received from a client',
    amount: 361064,
    confidence: 0.91,
    targetAssetClass: AssetClass.foreign,
    targetHoldingId: 'fx-wise',
    rawText: 'Wise: You received 1,240.00 USD from NORTHWIND STUDIO LLC.\n'
        'Reference: INV-2026-31\n'
        'Your USD balance is now 4,200.00 USD.\n'
        '06 September 2026, 20:03',
    fields: [
      ParsedField(label: 'Amount', value: 'USD 1,240.00', confidence: 0.99, evidence: 'received 1,240.00 USD'),
      ParsedField(label: 'Payer', value: 'Northwind Studio LLC', confidence: 0.97, evidence: 'from NORTHWIND STUDIO LLC'),
      ParsedField(label: 'In PKR', value: 'PKR 3,61,336 @ 291.40', confidence: 0.74, evidence: 'Your USD balance is now 4,200.00 USD'),
      ParsedField(label: 'Invoice', value: 'INV-2026-31', confidence: 0.93, evidence: 'Reference: INV-2026-31'),
    ],
    proposal: 'Increase your Wise balance to USD 4,200 and book PKR 3,61,336 of export income.',
    warning: 'The rupee figure is our mark at 291.40. It only becomes real at the rate '
        'your bank uses when the proceeds are realised.',
    taxNote: 'IT and ITeS export proceeds brought in through a bank fall under the 0.25% '
        'final tax regime — conditional on a current PSEB registration.',
    ruleTrace: [
      'Wise credit template matched',
      'USD amount and payer extracted verbatim',
      'PKR conversion computed at the interbank close, flagged as a mark not a settlement',
      'Payer NORTHWIND STUDIO LLC matched to the "IT export client" tag you set in June',
    ],
  ),
  Signal(
    id: 'sig-salary',
    channel: SignalChannel.sms,
    sender: 'Alfalah',
    receivedAt: DateTime(2026, 9, 1, 9, 2),
    kind: SignalKind.income,
    title: 'Salary credited — PKR 6,85,000',
    amount: 685000,
    confidence: 0.99,
    targetAssetClass: AssetClass.cash,
    targetHoldingId: 'cash-alfalah',
    rawText: 'Alfalah: Your salary of PKR 685,000 has been credited to A/c ***2109 '
        'on 01-SEP-26. Avl Bal PKR 1,003,600.',
    fields: [
      ParsedField(label: 'Amount', value: 'PKR 6,85,000', confidence: 0.99, evidence: 'salary of PKR 685,000'),
      ParsedField(label: 'Account', value: '••••2109', confidence: 0.99, evidence: 'A/c ***2109'),
      ParsedField(label: 'New balance', value: 'PKR 10,03,600', confidence: 0.99, evidence: 'Avl Bal PKR 1,003,600'),
    ],
    proposal: 'Set Bank Alfalah — Salary to PKR 10,03,600 and book September salary.',
    ruleTrace: [
      'Alfalah salary-credit template matched',
      'Balance assertion in the message used directly — no arithmetic needed',
      'Recurs on day 1 ± 1 for 14 consecutive months → auto-confirm eligible',
    ],
  ),
  Signal(
    id: 'sig-ric',
    channel: SignalChannel.sms,
    sender: 'CDNS',
    receivedAt: DateTime(2026, 9, 1, 11, 40),
    kind: SignalKind.income,
    title: 'National Savings profit — PKR 8,160 net',
    amount: 8160,
    confidence: 0.93,
    targetAssetClass: AssetClass.savings,
    targetHoldingId: 'nss-ric',
    rawText: 'CDNS: Monthly profit Rs.9,600 on Regular Income Certificate '
        '#RIC-0088142 credited to your linked account on 01-Sep-26. '
        'WHT Rs.1,440 deducted.',
    fields: [
      ParsedField(label: 'Gross profit', value: 'PKR 9,600', confidence: 0.98, evidence: 'Monthly profit Rs.9,600'),
      ParsedField(label: 'Withholding', value: 'PKR 1,440 (15%)', confidence: 0.96, evidence: 'WHT Rs.1,440 deducted'),
      ParsedField(label: 'Certificate', value: 'RIC-0088142', confidence: 0.99, evidence: '#RIC-0088142'),
    ],
    proposal: 'Book PKR 8,160 net profit against your Regular Income Certificate.',
    taxNote: 'Profit on NSS debt instruments is taxed separately from your salary slab.',
    ruleTrace: [
      'CDNS profit-credit template matched',
      'Certificate RIC-0088142 mapped to holding nss-ric',
      'Gross, withholding and net reconcile',
    ],
  ),
  Signal(
    id: 'sig-gold',
    channel: SignalChannel.email,
    sender: 'receipts@vaultedgold.pk',
    receivedAt: DateTime(2026, 9, 6, 13, 22),
    kind: SignalKind.buy,
    title: 'Bought 0.50 tola of digital gold',
    amount: 231950,
    confidence: 0.94,
    targetAssetClass: AssetClass.gold,
    targetHoldingId: 'gold-digital',
    rawText: 'Purchase confirmed — 0.50 tola (5.83 g) 24K\n'
        'Rate PKR 463,900 per tola\n'
        'Amount PKR 231,950\n'
        'Vault reference AGV-99182 · Karachi\n'
        '06-Sep-2026',
    fields: [
      ParsedField(label: 'Quantity', value: '0.50 tola (5.83 g)', confidence: 0.98, evidence: '0.50 tola (5.83 g) 24K'),
      ParsedField(label: 'Rate', value: 'PKR 4,63,900/tola', confidence: 0.98, evidence: 'Rate PKR 463,900 per tola'),
      ParsedField(label: 'Amount', value: 'PKR 2,31,950', confidence: 0.99, evidence: 'Amount PKR 231,950'),
    ],
    proposal: 'Add 0.50 tola to your digital gold holding, bringing it to 2.00 tola.',
    taxNote: 'Gold is zakatable in full at market value on your zakat date.',
    ruleTrace: [
      'Vault receipt template matched',
      'Tola figure preferred over grams — matched your display unit',
      'Purchase rate 463,900 is 0.38% above today\'s quote; recorded at cost',
    ],
  ),
  Signal(
    id: 'sig-sngpl',
    channel: SignalChannel.sms,
    sender: 'SNGPL',
    receivedAt: DateTime(2026, 9, 4, 18, 30),
    kind: SignalKind.expense,
    title: 'Gas bill — no portfolio impact',
    amount: 4860,
    confidence: 0.88,
    rawText: 'SNGPL: Your bill for Aug-2026 is Rs.4,860. Due date 18-Sep-26. '
        'Consumer 3411-0087-4412',
    fields: [
      ParsedField(label: 'Amount', value: 'PKR 4,860', confidence: 0.97, evidence: 'bill for Aug-2026 is Rs.4,860'),
      ParsedField(label: 'Due', value: '18 Sep 2026', confidence: 0.96, evidence: 'Due date 18-Sep-26'),
    ],
    proposal: 'Nothing to add. Utility bills do not change what you own — '
        'we surface it only so you can see the parser is not silently dropping things.',
    ruleTrace: [
      'Utility-biller template matched (SNGPL)',
      'Classified as expense → excluded from portfolio effects',
      'Kept visible: silent drops are how auto-capture loses trust',
    ],
  ),
];

// ---------------------------------------------------------------------------
// Dashboard insights
// ---------------------------------------------------------------------------
enum InsightTone { critical, warning, opportunity, neutral }

class Insight {
  const Insight({
    required this.id,
    required this.tone,
    required this.title,
    required this.body,
    required this.action,
    this.metric,
  });

  final String id;
  final InsightTone tone;
  final String title;
  final String body;
  final String action;
  final String? metric;
}

const List<Insight> demoInsights = [
  Insight(
    id: 'ins-concentration',
    tone: InsightTone.critical,
    title: 'Two-thirds of your net worth is in property you cannot sell quickly',
    body: 'PKR 4.25 Cr of a PKR 6.29 Cr net worth sits in a plot file and an apartment. '
        'Median time on market for comparable DHA Phase 9 plots is 74 days, and that is '
        'before the transfer formalities. If you needed 20 lakh next week, none of it could help.',
    action: 'Model a 15% reallocation',
    metric: '67.6% in property',
  ),
  Insight(
    id: 'ins-stale',
    tone: InsightTone.warning,
    title: 'Your apartment has not been revalued in 7 months',
    body: 'Gulberg III asking prices moved roughly 5% over that window. Everything '
        'downstream — net worth, zakat base, goal progress — inherits that error.',
    action: 'Revalue now',
    metric: '210 days stale',
  ),
  Insight(
    id: 'ins-zakat',
    tone: InsightTone.warning,
    title: 'Zakat falls due in 42 days',
    body: 'On today\'s balances your zakatable base is PKR 1.82 Cr against a silver nisab '
        'of PKR 2.75 lakh. Estimated zakat: PKR 4,55,900. Gold and the plot file carry most of it.',
    action: 'Open the zakat worksheet',
    metric: 'PKR 4.56 lakh',
  ),
  Insight(
    id: 'ins-idle',
    tone: InsightTone.opportunity,
    title: 'PKR 11.5 lakh is sitting in a 9.25% savings account',
    body: 'Meezan Rozana Amdani has returned about 11.4% over the last twelve months and '
        'settles same-day, so the liquidity is unchanged. The gap is roughly PKR 24,700 a year '
        'on this balance.',
    action: 'Compare side by side',
    metric: '+2.15% p.a.',
  ),
  Insight(
    id: 'ins-shariah',
    tone: InsightTone.warning,
    title: 'Two holdings fail your Shariah screen',
    body: 'UBL fails the business-activity screen outright. HUBC sits just under the '
        'interest-income ratio and needs a look each quarter. You set the portfolio to '
        '"Islamic only" in March.',
    action: 'Review the screen',
    metric: '4.6% of assets',
  ),
  Insight(
    id: 'ins-committee',
    tone: InsightTone.neutral,
    title: 'Your committee slot is costing you about 3% a year',
    body: 'Month 14 of 20 puts you past the midpoint, so you are lending to the group more '
        'than borrowing from it. That is a fine trade for the discipline and the social tie — '
        'it is just worth naming, because a committee never shows you a rate.',
    action: 'See the schedule',
    metric: 'Slot 14 of 20',
  ),
];

/// "Load PSX demo stocks" (plan F1, D21): the demo portfolio's seven PSX
/// equities. Every one is in the debate service's universe
/// (trader/backend/app/data/universe.json in the backend repo, checked
/// 2026-12-09). Their quantities are fixed; their demo unit prices are used
/// only when the debate service has no dated close for them, and are then
/// labelled as demo.
const List<String> psxDemoTickers = ['OGDC', 'HUBC', 'LUCK', 'FFC', 'MEBL', 'SYS', 'UBL'];

List<Holding> get psxDemoHoldings => [
      for (final t in psxDemoTickers)
        demoHoldings.firstWhere((h) => h.assetClass == AssetClass.equity && h.name == t),
    ];
