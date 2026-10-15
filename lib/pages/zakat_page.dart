import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/nav_bar.dart';

/// ---------------------------------------------------------------------------
/// Zakat & tax
///
/// The page that has no equivalent in any foreign portfolio app, and that a
/// Pakistani user needs more than they need a Sharpe ratio.
///
/// Two systems land on the same balance sheet and disagree about almost
/// everything: zakat runs on a lunar year and taxes wealth; income tax runs
/// July–June and taxes income. An asset can be zakatable and tax-free, or
/// taxable and zakat-exempt. Showing them side by side is the point.
/// ---------------------------------------------------------------------------

class ZakatPage extends StatelessWidget {
  const ZakatPage({super.key, required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        const _ZakatHeader(),
        const SizedBox(height: Insets.md),
        Responsive(
          flexes: const [7, 5],
          gap: Insets.md,
          children: [
            _Worksheet(onNavigate: onNavigate),
            Column(
              children: const [
                _NisabPanel(),
                SizedBox(height: Insets.md),
                _DistributionPanel(),
              ],
            ),
          ],
        ),
        const SizedBox(height: Insets.lg),
        const _TaxSection(),
      ],
    );
  }
}

class _ZakatHeader extends StatelessWidget {
  const _ZakatHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;

    return Panel(
      accent: c.brass,
      child: Responsive(
        flexes: const [5, 7],
        gap: Insets.xl,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Zakat payable'),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  Money.pkr(app.zakatPayable, compactStyle: n),
                  style: AppType.number(c.brass, size: 38),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '2.5% of a zakatable base of ${Money.pkr(app.zakatBase, compactStyle: n)}',
                style: AppType.body(c.inkMuted, size: 13),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Tag('Due in ${app.daysToZakat} days', color: c.brass, icon: Icons.event_rounded),
                  Tag(Dates.long(app.zakatDate), color: c.inkMuted),
                  if (app.zakatDateIsSample)
                    const SampleLabel(
                      key: ValueKey('zakat-date-sample'),
                      label: 'Sample date',
                      tooltip: 'Your own hawl date cannot be set yet, so this is the demo\'s '
                          'date carried forward. Count your own lunar year from when your '
                          'wealth first reached the nisab.',
                    ),
                  Tag(
                    'Lunar year',
                    color: c.inkMuted,
                    icon: Icons.nightlight_outlined,
                    tooltip: 'The hawl is a lunar year, so your zakat date drifts about '
                        '11 days earlier each Gregorian year. We track it for you.',
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('How this is worked out'),
              const SizedBox(height: 12),
              Text(
                'Zakat is due on wealth you have held for a full lunar year, once that '
                'wealth is above the nisab. It is a tax on what you own, not on what you '
                'earn — which is why it lands hardest on gold and on property bought to '
                'trade, and not at all on the home you live in or a pension you cannot touch.',
                style: AppType.body(c.inkMuted, size: 13, height: 1.65),
              ),
              const SizedBox(height: 14),
              const Callout(
                tone: CalloutTone.info,
                text: 'These are working numbers, not a fatwa. Scholarly positions differ '
                    'on jewellery for personal use, on pension funds you cannot access, and '
                    'on whether a plot is "held for trade". Every line below shows which '
                    'reading we applied so you can take it to someone qualified and change it.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Worksheet extends StatelessWidget {
  const _Worksheet({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;

    final included = <AssetClass, double>{};
    final excluded = <AssetClass, double>{};
    for (final h in app.holdings) {
      final map = h.zakatable ? included : excluded;
      map[h.assetClass] = (map[h.assetClass] ?? 0) + h.value;
    }

    final includedTotal = included.values.fold(0.0, (s, v) => s + v);
    final deductions =
        app.liabilities.where((l) => l.zakatDeductible).fold(0.0, (s, l) => s + l.outstanding);

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'The worksheet',
            eyebrow: 'Line by line',
            subtitle: 'Every holding, and which side of the line it falls on.',
            size: 19,
          ),
          const SizedBox(height: Insets.lg),
          const Eyebrow('Counted'),
          const SizedBox(height: 8),
          for (final ac in AssetClass.values)
            if ((included[ac] ?? 0) > 0)
              _Line(
                label: ac.label,
                value: included[ac]!,
                color: c.assetColor(ac.key),
                onTap: () => onNavigate(Destination.portfolio, classKey: ac.key),
              ),
          const SizedBox(height: 10),
          _Total(label: 'Zakatable assets', value: includedTotal),

          const SizedBox(height: Insets.lg),
          const Eyebrow('Not counted'),
          const SizedBox(height: 8),
          for (final ac in AssetClass.values)
            if ((excluded[ac] ?? 0) > 0)
              _Line(
                label: ac.label,
                value: excluded[ac]!,
                color: c.inkFaint,
                muted: true,
                note: _exclusionNote(app, ac),
                onTap: () => onNavigate(Destination.portfolio, classKey: ac.key),
              ),

          const SizedBox(height: Insets.lg),
          const Eyebrow('Deducted'),
          const SizedBox(height: 8),
          _Line(
            label: 'Debts falling due within the year',
            value: -deductions,
            color: c.negative,
          ),

          const SizedBox(height: Insets.md),
          const Hairline(),
          const SizedBox(height: Insets.md),
          _Total(label: 'Zakat base', value: app.zakatBase, emphasis: true),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${app.zakatDue ? 'Above the nisab of ${Money.pkr(app.nisab, compactStyle: n)}, so zakat is due.' : 'Below the nisab of ${Money.pkr(app.nisab, compactStyle: n)}, so no zakat is due.'}'
                  '${app.isDemoMode ? '' : ' ${app.nisabSourceNote}'}',
                  key: const ValueKey('zakat-nisab-line'),
                  style: AppType.body(c.inkMuted, size: 12.5),
                ),
              ),
              Text(
                '× 2.5%',
                style: AppType.mono(c.inkFaint, size: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Total(label: 'Payable', value: app.zakatPayable, emphasis: true, tint: c.brass),

          // Written about the demo portfolio's gold and plot.
          if (app.isDemoMode) ...[
            const SizedBox(height: Insets.lg),
            const Callout(
              tone: CalloutTone.warn,
              title: 'Most of this bill is gold and one plot',
              text: 'Gold is zakatable at full market value every year whether or not it '
                  'produces anything, and a plot held for resale is treated the same way. '
                  'Between them they carry roughly two-thirds of what you owe. That is worth '
                  'knowing before you buy more of either.',
            ),
          ],
        ],
      ),
    );
  }

  String? _exclusionNote(AppState app, AssetClass ac) {
    for (final h in app.holdings) {
      if (h.assetClass == ac && !h.zakatable && h.zakatBasisNote != null) {
        return h.zakatBasisNote;
      }
    }
    return null;
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    required this.color,
    this.muted = false,
    this.note,
    this.onTap,
  });

  final String label;
  final double value;
  final Color color;
  final bool muted;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final n = context.prefs.compactNumbers;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 5),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppType.body(muted ? c.inkFaint : c.ink, size: 13),
                ),
                if (note != null) ...[
                  const SizedBox(height: 3),
                  Text(note!, style: AppType.body(c.inkFaint, size: 11, height: 1.45)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            Money.bare(value, compactStyle: n),
            style: AppType.mono(muted ? c.inkFaint : c.ink, size: 12.5, weight: FontWeight.w500),
          ),
        ],
      ),
    );

    return onTap == null ? row : Pressable(onTap: onTap!, semanticLabel: label, child: row);
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.label,
    required this.value,
    this.emphasis = false,
    this.tint,
  });

  final String label;
  final double value;
  final bool emphasis;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final n = context.prefs.compactNumbers;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: emphasis ? (tint ?? c.ink).withValues(alpha: c.isDark ? 0.08 : 0.05) : c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: emphasis ? (tint ?? c.border).withValues(alpha: 0.3) : c.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppType.body(c.ink, size: 13, weight: FontWeight.w600),
            ),
          ),
          Text(
            Money.bare(value, compactStyle: n),
            style: AppType.mono(tint ?? c.ink, size: emphasis ? 16 : 13.5, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _NisabPanel extends StatelessWidget {
  const _NisabPanel();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;
    final r = app.effectiveRates;
    final metalsSample = r.silverPerTola.isSample || r.goldPerTola.isSample;
    // Demo mode reads exactly as before; a saved account is told whose
    // prices each threshold uses (D10).
    String source(EffectiveRate rate) => app.isDemoMode
        ? ''
        : rate.isSample
            ? ' Sample rate, not yours.'
            : ' Your rate${r.updatedAt == null ? '' : ', entered ${Dates.long(r.updatedAt!)}'}.';

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Which nisab',
            eyebrow: 'Threshold',
            subtitle: 'The silver threshold is far lower, so it captures more people. '
                'Most scholars recommend it as the cautious reading.',
            size: 19,
            trailing: app.isDemoMode
                ? null
                : metalsSample
                    ? SampleLabel(
                        key: const ValueKey('nisab-sample'),
                        label: r.silverPerTola.isSample && r.goldPerTola.isSample
                            ? 'Sample rates'
                            : 'Partly sample rates',
                        tooltip: 'A gold or silver price here is a fixed reference figure, not '
                            'a live quote, so that threshold is approximate. Enter your own in '
                            'Settings › My rates.',
                      )
                    : RateSourceLabel(
                        key: const ValueKey('nisab-mine'),
                        sample: false,
                        updatedAt: r.updatedAt,
                        mineLabel: 'Your rates',
                      ),
          ),
          const SizedBox(height: Insets.md),
          Segmented<NisabBasis>(
            value: app.nisabBasis,
            options: NisabBasis.values,
            expand: true,
            labels: (b) => b == NisabBasis.silver ? 'Silver · 612.36g' : 'Gold · 87.48g',
            onChanged: app.setNisabBasis,
          ),
          const SizedBox(height: Insets.md),
          DetailRow(
            label: 'Silver nisab',
            value: Money.bare(r.nisabSilver, compactStyle: n),
            mono: true,
            valueColor: app.nisabBasis == NisabBasis.silver ? c.brass : null,
            help: '612.36 g of silver at PKR ${Money.group(r.silverPerTola.value)}/tola.'
                '${source(r.silverPerTola)}',
          ),
          DetailRow(
            label: 'Gold nisab',
            value: Money.bare(r.nisabGold, compactStyle: n),
            mono: true,
            valueColor: app.nisabBasis == NisabBasis.gold ? c.brass : null,
            help: '87.48 g of gold at PKR ${Money.group(r.goldPerTola.value)}/tola.'
                '${source(r.goldPerTola)}',
          ),
          DetailRow(
            label: 'Your base',
            value: Money.bare(app.zakatBase, compactStyle: n),
            mono: true,
          ),
          const SizedBox(height: 10),
          Callout(
            tone: CalloutTone.info,
            dense: true,
            text: '${_basisNote(app)} We still show both, because "we picked one for you" '
                'is not an acceptable answer here.',
          ),
        ],
      ),
    );
  }
}

/// Whether the choice of nisab changes the answer for this base.
String _basisNote(AppState app) {
  final base = app.zakatBase;
  final r = app.effectiveRates;
  final low = r.nisabSilver < r.nisabGold ? r.nisabSilver : r.nisabGold;
  final high = r.nisabSilver < r.nisabGold ? r.nisabGold : r.nisabSilver;
  if (base >= high) {
    return 'Your base is ${(base / app.nisab).toStringAsFixed(0)}× the threshold, so switching '
        'basis does not change whether you owe — only someone near the line is affected.';
  }
  if (base >= low) {
    return 'Your base is between the two thresholds, so the basis you choose decides whether '
        'you owe.';
  }
  return 'Your base is below both thresholds, so no zakat is due on either basis.';
}

class _DistributionPanel extends StatelessWidget {
  const _DistributionPanel();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;
    final payable = app.zakatPayable;

    const plan = [
      ('Give in full before the date', 1.0, 'The default position'),
      ('Monthly, across the year', 1 / 12, 'Easier on cash flow; some scholars prefer '
          'settling the whole amount on the date'),
    ];

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'Paying it',
            eyebrow: 'Plan',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          for (final p in plan)
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.circle_outlined, size: 12, color: c.brass),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.$1,
                                style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              Money.bare(payable * p.$2, compactStyle: n),
                              style: AppType.mono(c.brass, size: 12.5, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(p.$3, style: AppType.body(c.inkFaint, size: 11, height: 1.45)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Callout(
            tone: CalloutTone.info,
            dense: true,
            text: 'Banks in Pakistan deduct zakat automatically from savings accounts on '
                'the first of Ramadan unless you have filed a declaration. Anything already '
                'deducted should be netted off the figure above'
                '${app.isDemoMode ? ' — connect your bank messages and we will catch the '
                    'deduction when it happens.' : '. Reading bank messages to catch it is '
                    'coming later.'}',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _TaxSection extends StatelessWidget {
  const _TaxSection();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;
    final filer = app.isFiler;

    // Illustrative running totals for the tax year: the demo persona's, and
    // labelled as sample figures on a real account.
    final sample = !app.isDemoMode;
    final t = app.today;
    final fyStart = t.month >= 7 ? t.year : t.year - 1;
    const dividendsGross = 186000.0;
    const rentalIncome = 1740000.0;
    const nssProfit = 115200.0;
    const exportReceipts = 4280000.0;
    const realisedGains = 75000.0;

    final dividendTax = dividendsGross * (filer ? 0.15 : 0.30);
    final cgt = realisedGains * (filer ? 0.15 : 0.30);
    final exportTax = exportReceipts * 0.0025;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Tax — ${Dates.taxYear(app.today)}',
            eyebrow: 'FBR · 1 July $fyStart to 30 June ${fyStart + 1}',
            subtitle: 'Different year, different rules, same balance sheet. Zakat taxes what '
                'you own; this taxes what it earned.',
            size: 19,
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Segmented<bool>(
                  value: filer,
                  options: const [true, false],
                  dense: true,
                  labels: (v) => v ? 'On the ATL' : 'Non-filer',
                  onChanged: app.setFiler,
                ),
                const SizedBox(height: 6),
                Text(
                  'Toggle to see the cost',
                  style: AppType.body(c.inkFaint, size: 10.5),
                ),
              ],
            ),
          ),
          if (sample) ...[
            const SizedBox(height: Insets.md),
            const Callout(
              key: ValueKey('tax-sample'),
              tone: CalloutTone.warn,
              title: 'Sample data',
              text: 'The amounts below are illustrative totals for the sample portfolio, not '
                  'worked out from your entries. Only the filer switch is yours.',
              dense: true,
            ),
          ],
          const SizedBox(height: Insets.lg),
          Responsive(
            gap: Insets.xl,
            breakpoint: 900,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Withheld at source'),
                  const SizedBox(height: 8),
                  DetailRow(
                    label: 'Dividends (s.150)',
                    value: '${Money.bare(dividendTax, compactStyle: n)} at '
                        '${filer ? '15' : '30'}%',
                    mono: true,
                    valueColor: filer ? null : c.negative,
                    help: 'On PKR ${Money.group(dividendsGross)} of gross dividends '
                        'booked this year.',
                  ),
                  DetailRow(
                    label: 'NSS profit',
                    value: Money.bare(nssProfit * 0.15, compactStyle: n),
                    mono: true,
                    help: 'Withholding on PKR ${Money.group(nssProfit)} of certificate profit.',
                  ),
                  DetailRow(
                    label: 'IT export receipts',
                    value: '${Money.bare(exportTax, compactStyle: n)} at 0.25%',
                    mono: true,
                    valueColor: c.positive,
                    help: 'Final tax regime for IT/ITeS exports routed through a bank. '
                        'Requires a current PSEB registration.',
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Assessed on return'),
                  const SizedBox(height: 8),
                  DetailRow(
                    label: 'Capital gains realised',
                    value: '${Money.bare(cgt, compactStyle: n)} on '
                        '${Money.bare(realisedGains, compactStyle: n)}',
                    mono: true,
                    valueColor: filer ? null : c.negative,
                    help: 'Rate turns on holding period and ATL status. Off the list, '
                        'the rate roughly doubles.',
                  ),
                  DetailRow(
                    label: 'Property income',
                    value: Money.bare(rentalIncome, compactStyle: n),
                    mono: true,
                    help: 'Above the PKR 3,00,000 exemption, so it enters the return.',
                  ),
                  DetailRow(
                    label: 'VPS contributions',
                    value: 'Tax credit available',
                    valueColor: c.positive,
                    help: 'Contributions to a Voluntary Pension Scheme carry a credit '
                        'under s.63 of the Income Tax Ordinance.',
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          Callout(
            tone: filer ? CalloutTone.good : CalloutTone.danger,
            title: filer
                ? 'Being on the ATL is saving you money right now'
                : 'Off the Active Taxpayer List, this portfolio pays roughly double',
            text: filer
                ? '${sample ? '' : 'The 15% withholding on your FFC dividend is the visible '
                    'proof. A non-filer would have paid PKR 6,300 more on that single payout, '
                    'and '}${sample ? 'On these sample figures a non-filer would pay r' : 'r'}oughly '
                    'PKR ${Money.group((dividendsGross * 0.15) + (realisedGains * 0.15))} more '
                    'across the year on dividends and gains alone — before banking transaction '
                    'withholding.'
                : 'Dividends withhold at 30% instead of 15%, and capital gains roughly double. '
                    'On this year\'s figures that is about '
                    'PKR ${Money.group((dividendsGross * 0.15) + (realisedGains * 0.15))} '
                    'in avoidable tax. Filing a return costs an afternoon.',
          ),
          const SizedBox(height: 12),
          const Callout(
            tone: CalloutTone.info,
            dense: true,
            text: 'Rates and thresholds here follow the Finance Act as it stood for tax year '
                '2026-27 and are illustrative. Pakistani rates change every June — the '
                'product would carry a dated rules file and tell you which one it applied.',
          ),
        ],
      ),
    );
  }
}
