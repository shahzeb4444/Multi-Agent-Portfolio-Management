import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/sector_groups.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/committee_form.dart';
import '../widgets/holding_form.dart';
import '../widgets/liability_form.dart';
import '../widgets/nav_bar.dart';
import '../widgets/portfolio_section.dart';

class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key, this.initialClassKey, required this.onNavigate});

  final String? initialClassKey;
  final NavigateTo onNavigate;

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  AssetClass? _class;

  @override
  void initState() {
    super.initState();
    if (widget.initialClassKey != null) {
      for (final ac in AssetClass.values) {
        if (ac.key == widget.initialClassKey) _class = ac;
      }
    }
  }

  void _openHolding(Holding h) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => HoldingDetailPage(holding: h)),
      );

  @override
  Widget build(BuildContext context) {
    final app = context.app;

    final holdings = _class == null
        ? ([...app.holdings]..sort((a, b) => b.value.compareTo(a.value)))
        : app.ofClass(_class!);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        _Summary(onNavigate: widget.onNavigate),
        const SizedBox(height: Insets.md),
        _ClassFilter(
          selected: _class,
          onSelect: (c) => setState(() => _class = c),
        ),
        const SizedBox(height: Insets.md),
        if (_class != null) ...[
          _ClassContext(assetClass: _class!),
          const SizedBox(height: Insets.md),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: AppButton(
            key: const ValueKey('add-holding'),
            label: 'Add holding',
            tone: ButtonTone.primary,
            dense: true,
            icon: Icons.add_rounded,
            onPressed: () => showHoldingForm(context, initialClass: _class),
          ),
        ),
        const SizedBox(height: Insets.sm),
        if (holdings.isEmpty)
          _NoHoldings(assetClass: _class)
        else if (_class == AssetClass.equity)
          _EquitiesBySector(holdings: holdings)
        else
          HoldingsTable(
            holdings: holdings,
            onOpen: _openHolding,
          ),
        const SizedBox(height: Insets.lg),
        if (_class == null) ...[
          const _Liabilities(),
          const SizedBox(height: Insets.lg),
          const _CommitteePanel(),
        ],
      ],
    );
  }
}

/// The Equities class view: holdings under their PSX sector (D29), the largest
/// sector first, each heading with its subtotal and share of the equities total.
/// Sectors come from a static map by ticker; no ticker means "Other / unclassified".
class _EquitiesBySector extends StatelessWidget {
  const _EquitiesBySector({required this.holdings});

  final List<Holding> holdings;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compact = context.prefs.compactNumbers;
    final groups = groupBySector<Holding>(
      holdings,
      tickerOf: (h) => h.ticker,
      valueOf: (h) => h.value,
    );
    final note = sectorConcentrationNote(groups, what: 'your stocks');
    void open(Holding h) => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => HoldingDetailPage(holding: h)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null) ...[
          Callout(
            key: const ValueKey('sector-concentration'),
            tone: CalloutTone.info,
            dense: true,
            text: '$note This is a share of the value you entered, not advice.',
          ),
          const SizedBox(height: Insets.md),
        ],
        for (final (i, g) in groups.indexed) ...[
          Padding(
            key: ValueKey('sector-head-${g.sector}'),
            padding: const EdgeInsets.only(bottom: 8, top: 4),
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(g.sector, style: AppType.title(c.ink, size: 15)),
                Tag(Money.pkr(g.value, compactStyle: compact), color: c.lapis, dense: true),
                Tag('${(g.share * 100).toStringAsFixed(1)}% of your stocks', color: c.brass, dense: true),
              ],
            ),
          ),
          HoldingsTable(holdings: g.items, onOpen: open, showHeader: i == 0),
          const SizedBox(height: Insets.sm),
        ],
      ],
    );
  }
}

/// The holdings list when there is nothing to list: the whole portfolio, or
/// one asset class (reached from a link elsewhere, or after its last holding
/// was deleted).
class _NoHoldings extends StatelessWidget {
  const _NoHoldings({required this.assetClass});

  final AssetClass? assetClass;

  @override
  Widget build(BuildContext context) {
    final ac = assetClass;
    return Panel(
      key: const ValueKey('holdings-empty'),
      child: EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: ac == null ? 'No holdings yet' : 'No ${ac.label.toLowerCase()} yet',
        body: ac == null
            ? 'Add what you own, one holding at a time. Each one is dated and says where '
                'its value came from.'
            : 'Nothing in this class has been added. ${ac.blurb}',
        action: AppButton(
          key: const ValueKey('empty-add-holding'),
          label: ac == null ? 'Add a holding' : 'Add to ${ac.label.toLowerCase()}',
          tone: ButtonTone.primary,
          icon: Icons.add_rounded,
          onPressed: () => showHoldingForm(context, initialClass: ac),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Summary extends StatelessWidget {
  const _Summary({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;
    final staleList = app.stale();

    return Panel(
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Insets.xl,
            runSpacing: Insets.md,
            children: [
              StatBlock(
                label: 'Net worth',
                value: Money.bare(app.netWorth, compactStyle: n),
                size: 22,
              ),
              StatBlock(
                label: 'Assets',
                value: Money.bare(app.totalAssets, compactStyle: n),
                size: 22,
                deltaLabel: '${app.holdings.length} holdings',
              ),
              StatBlock(
                label: 'Liabilities',
                value: Money.bare(app.totalLiabilities, compactStyle: n),
                size: 22,
                valueColor: c.negative,
              ),
              StatBlock(
                label: 'Unrealised gain',
                value: Money.bare(app.totalGain, compactStyle: n),
                size: 22,
                delta: app.totalInvested == 0 ? null : app.totalGain / app.totalInvested * 100,
                valueColor: app.totalGain >= 0 ? c.positive : c.negative,
              ),
              StatBlock(
                label: 'Reachable in a week',
                value: Money.bare(app.liquidWithinAWeek, compactStyle: n),
                size: 22,
                deltaLabel: app.totalAssets == 0
                    ? 'no assets yet'
                    : '${(app.liquidWithinAWeek / app.totalAssets * 100).toStringAsFixed(0)}% of assets',
                help: 'Instant and T+2 holdings only. Property, certificates and your '
                    'committee are excluded.',
              ),
            ],
          ),
          if (staleList.isNotEmpty) ...[
            const SizedBox(height: Insets.md),
            Callout(
              tone: CalloutTone.warn,
              dense: true,
              title: '${staleList.length} valuation${staleList.length == 1 ? '' : 's'} need refreshing',
              text: staleList
                  .map((h) => '${h.name} (${h.stalenessDays(context.app.today)} days)')
                  .join(' · '),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClassFilter extends StatelessWidget {
  const _ClassFilter({required this.selected, required this.onSelect});

  final AssetClass? selected;
  final ValueChanged<AssetClass?> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final map = app.byAssetClass;
    final n = context.prefs.compactNumbers;

    Widget chip({
      required String label,
      required String value,
      required Color tint,
      required bool active,
      required VoidCallback onTap,
      String? tooltip,
    }) {
      final w = Pressable(
        onTap: onTap,
        semanticLabel: '$label, $value',
        child: AnimatedContainer(
          duration: context.motion(Motion.quick),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: active ? tint.withValues(alpha: c.isDark ? 0.14 : 0.09) : c.surface,
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(color: active ? tint.withValues(alpha: 0.5) : c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(
                    active ? c.ink : c.inkMuted,
                    size: 12.5,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(value, style: AppType.mono(c.inkFaint, size: 11)),
            ],
          ),
        ),
      );
      return tooltip == null ? w : Tooltip(message: tooltip, child: w);
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(
          label: 'Everything',
          value: Money.bare(app.totalAssets, compactStyle: n),
          tint: c.jade,
          active: selected == null,
          onTap: () => onSelect(null),
        ),
        for (final ac in AssetClass.values)
          if ((map[ac] ?? 0) > 0)
            chip(
              label: ac.label,
              value: Money.bare(map[ac]!, compactStyle: n),
              tint: c.assetColor(ac.key),
              active: selected == ac,
              onTap: () => onSelect(ac),
              tooltip: ac.blurb,
            ),
      ],
    );
  }
}

/// The per-class panel. Each asset class gets the extra context that class
/// actually needs — a committee schedule, a gold weight, a rental yield —
/// rather than the same generic summary eight times.
class _ClassContext extends StatelessWidget {
  const _ClassContext({required this.assetClass});

  final AssetClass assetClass;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;
    final holdings = app.ofClass(assetClass);
    final total = holdings.fold(0.0, (s, h) => s + h.value);
    final invested = holdings.fold(0.0, (s, h) => s + h.invested);
    final income = holdings.fold(0.0, (s, h) => s + h.incomePerMonth);
    final tint = c.assetColor(assetClass.key);

    return Panel(
      accent: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: assetClass.label,
            eyebrow: '${holdings.length} holdings',
            subtitle: assetClass.blurb,
            size: 19,
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Money.pkr(total, compactStyle: n),
                  style: AppType.number(c.ink, size: 20),
                ),
                const SizedBox(height: 6),
                DeltaLabel(
                  delta: invested == 0 ? null : (total - invested) / invested * 100,
                  label: 'on cost',
                  size: 11.5,
                ),
              ],
            ),
          ),
          if (income > 0) ...[
            const SizedBox(height: Insets.md),
            Row(
              children: [
                Icon(Icons.payments_outlined, size: 13, color: c.positive),
                const SizedBox(width: 8),
                Text(
                  'Pays ${Money.pkr(income, compactStyle: n)} a month · '
                  '${(income * 12 / total * 100).toStringAsFixed(2)}% yield on current value',
                  style: AppType.body(c.inkMuted, size: 12),
                ),
              ],
            ),
          ],
          ..._extras(context, c),
        ],
      ),
    );
  }

  List<Widget> _extras(BuildContext context, AppPalette c) {
    final app = context.app;
    final n = context.prefs.compactNumbers;
    // The rates are fixed reference figures; on a real account say so.
    final sample = app.isDemoMode ? null : const SampleLabel(key: ValueKey('rates-sample'));
    // Gold, USD/PKR and the policy rate can be the user's own (D10); each
    // says which it is. Demo mode reads exactly as before.
    final rates = app.effectiveRates;
    // A sample rate is labelled "Sample rate" unless the panel's "Sample
    // data" label already covers it.
    Widget? source(EffectiveRate r, String key, {bool coveredBySample = false}) {
      if (app.isDemoMode || (r.isSample && coveredBySample)) return null;
      return RateSourceLabel(
        key: ValueKey(r.isSample ? 'rates-sample' : key),
        sample: r.isSample,
        updatedAt: rates.updatedAt,
      );
    }

    switch (assetClass) {
      case AssetClass.committee:
        return [const SizedBox(height: Insets.md), const CommitteeSchedule()];

      case AssetClass.gold:
        final tola = app
            .ofClass(AssetClass.gold)
            .fold(0.0, (s, h) => s + (h.quantity ?? 0));
        return [
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              Tag('${tola.toStringAsFixed(2)} tola held', color: c.assetColor('gold'), icon: Icons.scale_outlined),
              Tag(
                rates.goldPerTola.isSample
                    ? 'PKR ${Money.group(rates.goldPerTola.value)}/tola today'
                    : 'PKR ${Money.group(rates.goldPerTola.value)}/tola',
                color: c.inkMuted,
              ),
              ?source(rates.goldPerTola, 'gold-rate-source'),
              Tag('Zakatable in full', color: c.brass, icon: Icons.balance_rounded,
                  tooltip: 'Including jewellery held for personal use, on the Hanafi position.'),
            ],
          ),
          const SizedBox(height: 12),
          Callout(
            tone: CalloutTone.info,
            dense: true,
            text: 'Gold is quoted per tola at the Karachi Saraafa rate, which is where a '
                'Pakistani buyer actually transacts. A sale typically realises 3–6% below '
                'the quote once making charges and purity deductions are applied.',
          ),
        ];

      case AssetClass.property:
        final rent = app
            .ofClass(AssetClass.property)
            .fold(0.0, (s, h) => s + h.incomePerMonth);
        return [
          const SizedBox(height: Insets.md),
          Callout(
            tone: CalloutTone.warn,
            title: 'Property is ${app.propertyShare.toStringAsFixed(0)}% of what you own',
            text: 'It is also the only part with no price feed. Values here come from asking '
                'prices and your own estimates, and Pakistani listings typically close 6–10% '
                'below ask. Rent of ${Money.pkr(rent, compactStyle: n)} a month '
                '${app.isDemoMode ? 'is the only part of this we can verify from your bank messages' : 'is what you entered'}. '
                'We don\'t project how '
                'much this could appreciate — that needs rental and comparable-sale data we '
                'aren\'t sourcing yet, so the number above is only what\'s been entered or '
                'estimated today.',
          ),
        ];

      case AssetClass.savings:
        return [
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              Tag('SBP policy rate ${rates.policyRate.value}%', color: c.lapis),
              ?source(rates.policyRate, 'policy-rate-source', coveredBySample: true),
              Tag('6M KIBOR ${Rates.kibor6m}%', color: c.lapis),
              Tag('CPI ${Rates.cpiYoY}%', color: c.inkMuted),
              // KIBOR and CPI have no "My rates" field; they stay samples.
              ?sample,
            ],
          ),
          const SizedBox(height: 12),
          Callout(
            tone: CalloutTone.info,
            dense: true,
            text: 'National Savings rates are set by CDNS and reprice on their own schedule, '
                'not with the policy rate.'
                // The certificate named here is the demo's.
                '${app.isDemoMode ? ' Your Defence Savings Certificate at 10.24% is now below '
                    '6-month KIBOR — the profit was locked when rates were different.' : ''}',
          ),
        ];

      case AssetClass.equity:
        final failures = app
            .ofClass(AssetClass.equity)
            .where((h) => h.shariah != ShariahStatus.compliant)
            .toList();
        return [
          if (failures.isNotEmpty) ...[
            const SizedBox(height: Insets.md),
            Callout(
              tone: CalloutTone.warn,
              title: '${failures.length} holdings do not clear your screen',
              text: failures.map((h) => '${h.name}: ${h.notes ?? h.shariah.blurb}').join('  ·  '),
            ),
          ],
          const SizedBox(height: 12),
          Callout(
            tone: CalloutTone.info,
            dense: true,
            text: 'Capital gains are taxed on holding period and filer status. '
                '${app.isFiler ? 'You are on the Active Taxpayer List, so dividends withhold at '
                    '15% rather than 30%.' : 'You are not on the Active Taxpayer List, so '
                    'dividends withhold at 30% rather than 15%.'}',
          ),
        ];

      case AssetClass.foreign:
        return [
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              Tag('USD/PKR ${rates.usdPkr.value}', color: c.lapis,
                  icon: Icons.currency_exchange_rounded),
              ?source(rates.usdPkr, 'usd-rate-source'),
              Tag('Rupee hedge', color: c.positive),
              // The flagged holding is the demo's crypto position.
              if (app.isDemoMode)
                Tag('1 holding flagged', color: c.caution, icon: Icons.gavel_rounded,
                    tooltip: 'Crypto sits in a regulatory grey area in Pakistan.'),
            ],
          ),
        ];

      case AssetClass.cash:
      case AssetClass.funds:
        return const [];
    }
  }
}

/// The committee, drawn as what it actually is: a schedule of obligations with
/// one payout in it. No Pakistani app shows the implied rate; every one should.
class CommitteeSchedule extends StatelessWidget {
  const CommitteeSchedule({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final n = context.prefs.compactNumbers;
    final committees = context.app.committees;
    if (committees.isEmpty) {
      return EmptyState(
        key: const ValueKey('committee-schedule-empty'),
        icon: Icons.groups_2_outlined,
        title: 'No committee recorded',
        body: 'Add the committee (BC) you are in to see what you have paid in, when your '
            'payout comes, and the rate it implies.',
        action: AppButton(
          key: const ValueKey('schedule-add-committee'),
          label: 'Add committee',
          tone: ButtonTone.primary,
          icon: Icons.add_rounded,
          onPressed: () => showCommitteeForm(context),
        ),
      );
    }
    final bc = committees.first;
    final tint = c.assetColor('committee');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Insets.lg,
          runSpacing: Insets.md,
          children: [
            StatBlock(
              label: 'Paid in so far',
              value: Money.bare(bc.paidIn, compactStyle: n),
              size: 18,
              deltaLabel: '${bc.currentMonth - 1} of ${bc.members} months',
            ),
            StatBlock(
              label: 'Your payout',
              value: Money.bare(bc.payout, compactStyle: n),
              size: 18,
              deltaLabel: 'month ${bc.myPayoutMonth} · in ${bc.monthsToPayout} months',
            ),
            StatBlock(
              label: 'Implied rate',
              value: '${bc.impliedAnnualEdgePct.toStringAsFixed(1)}%',
              size: 18,
              deltaLabel: 'versus banking the same amount',
              valueColor: bc.impliedAnnualEdgePct >= 0 ? c.positive : c.negative,
              help: 'A committee never quotes you a rate. An early slot is an interest-free '
                  'loan from the group; a late slot is a zero-return savings plan you are '
                  'lending into.',
            ),
          ],
        ),
        const SizedBox(height: Insets.lg),
        const Eyebrow('Schedule'),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 4.0;
            final w = ((box.maxWidth - gap * (bc.members - 1)) / bc.members).clamp(2.0, 60.0);
            return Row(
              children: [
                for (var m = 1; m <= bc.members; m++) ...[
                  if (m > 1) const SizedBox(width: gap),
                  Tooltip(
                    message: m == bc.myPayoutMonth
                        ? 'Month $m — your payout of PKR ${Money.group(bc.payout)}'
                        : (m < bc.currentMonth
                            ? 'Month $m — paid PKR ${Money.group(bc.monthlyAmount)}'
                            : 'Month $m — PKR ${Money.group(bc.monthlyAmount)} due'),
                    child: Container(
                      width: w,
                      height: m == bc.myPayoutMonth ? 30 : 22,
                      decoration: BoxDecoration(
                        color: m == bc.myPayoutMonth
                            ? tint
                            : (m < bc.currentMonth
                                ? tint.withValues(alpha: 0.45)
                                : c.surfaceSunken),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: m == bc.currentMonth ? c.ink : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _legendDot(c, tint.withValues(alpha: 0.45), 'Paid'),
            _legendDot(c, c.surfaceSunken, 'Still owed'),
            _legendDot(c, tint, 'Your payout — month ${bc.myPayoutMonth}'),
          ],
        ),
        const SizedBox(height: 14),
        Callout(
          tone: CalloutTone.info,
          dense: true,
          text: '${bc.organiser.isEmpty ? '' : 'Organised by ${bc.organiser}. '}'
              'Committees are enforced socially, not legally — '
              'there is no registry and no recourse if the circle breaks. We track yours because '
              'about 41% of Pakistani savers use one, and leaving it out of a portfolio makes '
              'the portfolio wrong.',
        ),
      ],
    );
  }

  Widget _legendDot(AppPalette c, Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: c.hairline),
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: AppType.body(c.inkMuted, size: 11.5)),
        ],
      );
}

/// The committee (BC / kameti) the user is in: add one, or edit or delete it.
/// The schedule itself is drawn under the Committees filter.
class _CommitteePanel extends StatelessWidget {
  const _CommitteePanel();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final committees = context.app.committees;
    final bc = committees.isEmpty ? null : committees.first;

    return Panel(
      accent: c.assetColor('committee'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'Your committee',
            eyebrow: 'BC / kameti',
            subtitle: 'The monthly obligation and your payout slot.',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          if (bc == null)
            EmptyState(
              key: const ValueKey('committee-empty'),
              icon: Icons.groups_2_outlined,
              title: 'No committee recorded',
              body: 'If you are in a committee (BC), add it: leaving it out makes your '
                  'portfolio wrong.',
              action: AppButton(
                key: const ValueKey('add-committee'),
                label: 'Add committee',
                tone: ButtonTone.primary,
                icon: Icons.add_rounded,
                onPressed: () => showCommitteeForm(context),
              ),
            )
          else
            HoverCard(
              onTap: () => showCommitteeForm(context, committee: bc),
              semanticLabel: 'Edit ${bc.name}',
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bc.name,
                          style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'PKR ${Money.group(bc.monthlyAmount)} a month · ${bc.members} members · '
                          'month ${bc.currentMonth} · your payout in month ${bc.myPayoutMonth}',
                          style: AppType.body(c.inkFaint, size: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.edit_outlined, size: 16, color: c.inkFaint),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Liabilities extends StatelessWidget {
  const _Liabilities();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = context.prefs.compactNumbers;
    // The debt with the highest rate, if any is still owed.
    Liability? costliest;
    for (final l in app.liabilities) {
      if (l.outstanding <= 0 || l.ratePct <= 0) continue;
      if (costliest == null || l.ratePct > costliest.ratePct) costliest = l;
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'What you owe',
            eyebrow: 'Liabilities',
            subtitle: 'Debts due inside the year reduce your zakat base.',
            size: 19,
            trailing: Text(
              Money.pkr(app.totalLiabilities, compactStyle: n),
              style: AppType.number(c.negative, size: 19),
            ),
          ),
          const SizedBox(height: Insets.md),
          if (app.liabilities.isEmpty)
            EmptyState(
              key: const ValueKey('liabilities-empty'),
              icon: Icons.credit_card_outlined,
              title: 'No liabilities recorded',
              body: 'Add a loan or card balance so net worth and zakat account for it. If you '
                  'owe nothing, there is nothing to add.',
              action: AppButton(
                key: const ValueKey('add-liability'),
                label: 'Add liability',
                tone: ButtonTone.primary,
                icon: Icons.add_rounded,
                onPressed: () => showLiabilityForm(context),
              ),
            )
          else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                key: const ValueKey('add-liability'),
                label: 'Add liability',
                dense: true,
                icon: Icons.add_rounded,
                onPressed: () => showLiabilityForm(context),
              ),
            ),
            const SizedBox(height: Insets.md),
          ],
          for (final l in app.liabilities)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HoverCard(
                onTap: () => showLiabilityForm(context, liability: l),
                semanticLabel: 'Edit ${l.name}, ${Money.bare(l.outstanding, compactStyle: false)} '
                    'rupees outstanding.',
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
                child: Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l.name,
                                  style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (l.isIslamic)
                                Tag('Islamic', color: c.positive, dense: true,
                                    tooltip: 'Ijarah structure — rent, not interest.')
                              else
                                Tag('Interest-based', color: c.negative, dense: true),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${l.institution} · ${l.ratePct}% · ends ${Dates.long(l.endsOn)}',
                            style: AppType.body(c.inkFaint, size: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Money.bare(l.outstanding, compactStyle: n),
                            style: AppType.mono(c.negative, size: 13, weight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${Money.bare(l.monthlyPayment, compactStyle: false)}/mo',
                            style: AppType.mono(c.inkFaint, size: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (costliest != null) ...[
            const SizedBox(height: 4),
            Callout(
              tone: CalloutTone.warn,
              dense: true,
              text: 'The ${costliest.name} at ${costliest.ratePct}% is the highest-return '
                  '"investment" available to you. Clearing PKR '
                  '${Money.group(costliest.outstanding)} beats anything in the portfolio, '
                  'risk-free and tax-free.',
            ),
          ],
        ],
      ),
    );
  }
}
