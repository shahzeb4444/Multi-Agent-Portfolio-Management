import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/agents.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/charts.dart';
import '../widgets/common_widgets.dart';
import '../widgets/holding_form.dart';
import '../widgets/nav_bar.dart';

/// The overview. Ordered by what a person actually needs to know, in order:
/// what am I worth, what needs me, where is it, and what did the agents say.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

enum _Range { m6, y1, y2 }

class _DashboardPageState extends State<DashboardPage> {
  _Range _range = _Range.y2;
  bool _showAllInsights = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowAutoLogPrompts());
  }

  void _maybeShowAutoLogPrompts() {
    if (!mounted) return;
    final app = AppScope.read(context);
    if (!app.consumeAutoLogPrompt()) return;
    final queue = ([...app.pendingSignals]..sort((a, b) => b.confidence.compareTo(a.confidence)))
        .where((s) => s.kind != SignalKind.expense)
        .take(2)
        .toList();
    if (queue.isEmpty) return;
    _showAutoLogQueue(queue, 0);
  }

  void _showAutoLogQueue(List<Signal> queue, int index) {
    if (index >= queue.length || !mounted) return;
    final app = AppScope.read(context);
    final s = queue[index];
    showDialog<void>(
      context: context,
      barrierColor: context.palette.overlay,
      builder: (_) => _AutoLogDialog(
        signal: s,
        onAccept: () {
          app.confirmSignal(s.id);
          _feedback(
            'Added to ${s.targetAssetClass?.label ?? 'your portfolio'}. '
            'Undo anytime from the Inbox.',
          );
        },
        onDecline: () {
          app.logAsMiscellaneous(s.id);
          _feedback('Filed under Miscellaneous — find it in Inbox anytime.');
        },
      ),
    ).then((_) => _showAutoLogQueue(queue, index + 1));
  }

  void _feedback(String message) {
    if (!mounted) return;
    final c = context.palette;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 460,
          backgroundColor: c.surfaceRaised,
          content: Text(message, style: AppType.body(c.ink, size: 13)),
        ),
      );
  }

  List<double> get _series {
    final all = demoNetWorthHistory;
    return switch (_range) {
      _Range.m6 => all.sublist(all.length - 6),
      _Range.y1 => all.sublist(all.length - 12),
      _Range.y2 => all,
    };
  }

  List<String> get _labels {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final n = _series.length;
    // The series ends at Sep 2026 (index 8) and runs backwards.
    return List.generate(n, (i) {
      final monthsBack = n - 1 - i;
      final m = (8 - monthsBack) % 12;
      final year = 2026 - ((monthsBack - 8 + 11) ~/ 12);
      return '${months[m < 0 ? m + 12 : m]} $year';
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final compact = Breakpoints.isCompact(context);
    final simple = app.viewDensity == ViewDensity.simple;

    // Totals of nothing would read as a real net worth of zero; say what is
    // missing and what to do instead.
    if (app.holdings.isEmpty) return const _EmptyOverview();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Segmented<ViewDensity>(
            value: app.viewDensity,
            options: ViewDensity.values,
            dense: true,
            labels: (d) => d.label,
            tooltips: (d) => d.blurb,
            onChanged: app.setViewDensity,
          ),
        ),
        const SizedBox(height: Insets.sm),
        FadeIn(child: _NetWorthBlock(
          series: _series,
          labels: _labels,
          range: _range,
          onRange: (r) => setState(() => _range = r),
          onNavigate: widget.onNavigate,
        )),
        if (!simple) ...[
          const SizedBox(height: Insets.md),
          if (!app.isDemoMode) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: SampleLabel(
                key: const ValueKey('market-sample'),
                label: app.effectiveRates.allSample ? 'Sample data' : 'Sample data, except your rates',
                tooltip: app.effectiveRates.allSample
                    ? null
                    : 'Fixed reference figures that ship with the app, except the ones marked '
                        '"yours", which you entered in Settings › My rates.',
              ),
            ),
            const SizedBox(height: Insets.sm),
          ],
          FadeIn(delayMs: 40, child: const MarketRail()),
        ],
        const SizedBox(height: Insets.lg),
        FadeIn(
          delayMs: 80,
          child: _AllocationPanel(onNavigate: widget.onNavigate),
        ),
        const SizedBox(height: Insets.md),
        FadeIn(
          delayMs: 100,
          child: simple
              ? _ZakatMini(onNavigate: widget.onNavigate)
              : Responsive(
                  flexes: const [6, 6],
                  gap: Insets.md,
                  children: [
                    _ZakatMini(onNavigate: widget.onNavigate),
                    _LiquidityPanel(onNavigate: widget.onNavigate),
                  ],
                ),
        ),
        const SizedBox(height: Insets.lg),
        FadeIn(
          delayMs: 120,
          child: DetailDisclosure(
            showLabel: 'Show details',
            hideLabel: 'Hide details',
            // The insights are written about the demo portfolio, so on a real
            // account they would describe holdings it does not have.
            child: app.isDemoMode
                ? _InsightsSection(
                  onNavigate: widget.onNavigate,
                  compact: compact,
                  limit: simple && !_showAllInsights ? 2 : null,
                  onShowAll: () => setState(() => _showAllInsights = true),
                )
              : const _InsightsComingLater(),
          ),
        ),
        const SizedBox(height: Insets.lg),
        FadeIn(delayMs: 160, child: _AgentBrief(onNavigate: widget.onNavigate)),
        if (!simple && app.activity.isNotEmpty) ...[
          const SizedBox(height: Insets.lg),
          FadeIn(child: _ActivityLog(entries: app.activity, saved: !app.isDemoMode)),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _NetWorthBlock extends StatelessWidget {
  const _NetWorthBlock({
    required this.series,
    required this.labels,
    required this.range,
    required this.onRange,
    required this.onNavigate,
  });

  final List<double> series;
  final List<String> labels;
  final _Range range;
  final ValueChanged<_Range> onRange;
  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compact = Breakpoints.isCompact(context);
    final compactNums = context.prefs.compactNumbers;
    // Demo mode draws the demo series. A real account draws its own daily
    // snapshots (D11) once there are two; before that it gets a message.
    final history = app.isDemoMode;
    final snapshots = app.netWorthHistory;
    final first = series.first;
    final growth = first == 0 ? 0.0 : (app.netWorth - first) / first * 100;

    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Responsive(
        flexes: const [6, 5],
        gap: Insets.xl,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Eyebrow('Net worth'),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Assets less liabilities. Property is carried at an estimate, '
                        'so this figure is only as good as your last valuation.',
                    child: Icon(Icons.info_outline_rounded, size: 12, color: c.inkFaint),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // The one number on the page that gets the display serif.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  Money.pkr(app.netWorth, compactStyle: compactNums),
                  style: AppType.number(c.ink, size: 42, weight: FontWeight.w600),
                ),
              ),
              if (history) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DeltaLabel(
                      delta: growth,
                      label: switch (range) {
                        _Range.m6 => 'over 6 months',
                        _Range.y1 => 'over 12 months',
                        _Range.y2 => 'over 24 months',
                      },
                      size: 13,
                    ),
                    Tag(
                      'Real return ${Money.pct(growth / (range == _Range.y2 ? 2 : 1) - Rates.cpiYoY)}',
                      color: c.lapis,
                      icon: Icons.trending_up_rounded,
                      tooltip: 'After ${Rates.cpiYoY}% inflation. In Pakistan a nominal '
                          'return means very little on its own.',
                    ),
                  ],
                ),
              ],
              const SizedBox(height: Insets.md),
              const Hairline(),
              const SizedBox(height: Insets.md),
              Wrap(
                spacing: Insets.xl,
                runSpacing: Insets.md,
                children: [
                  StatBlock(
                    label: 'Assets',
                    value: Money.bare(app.totalAssets, compactStyle: compactNums),
                    size: 18,
                    deltaLabel: '${app.holdings.length} holdings',
                  ),
                  StatBlock(
                    label: 'Liabilities',
                    value: Money.bare(app.totalLiabilities, compactStyle: compactNums),
                    size: 18,
                    deltaLabel: '${app.liabilities.length} accounts',
                    valueColor: c.negative,
                  ),
                  StatBlock(
                    label: 'Monthly income',
                    value: Money.bare(app.monthlyIncome, compactStyle: compactNums),
                    size: 18,
                    deltaLabel: 'rent, profit, dividends',
                    help: 'Recurring income the portfolio itself throws off — '
                        'excludes salary and freelance work.',
                  ),
                  StatBlock(
                    label: 'Unrealised gain',
                    value: Money.bare(app.totalGain, compactStyle: compactNums),
                    size: 18,
                    delta: app.totalInvested == 0 ? null : app.totalGain / app.totalInvested * 100,
                    valueColor: app.totalGain >= 0 ? c.positive : c.negative,
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!history)
                _SavedHistory(snapshots: snapshots, error: app.netWorthHistoryError)
              else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Segmented<_Range>(
                      value: range,
                      options: _Range.values,
                      dense: true,
                      labels: (r) => switch (r) {
                        _Range.m6 => '6M',
                        _Range.y1 => '1Y',
                        _Range.y2 => '2Y',
                      },
                      onChanged: onRange,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TrendChart(
                  values: series,
                  labels: labels,
                  height: compact ? 180 : 220,
                  compactNumbers: compactNums,
                ),
                const SizedBox(height: 6),
                Text(
                  'The step in Nov 2025 is a plot revaluation, not a trade — about a '
                  'third of this line is an estimate.',
                  style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
                ),
              ],
              const SizedBox(height: Insets.md),
              _AttentionStrip(onNavigate: onNavigate),
            ],
          ),
        ],
      ),
    );
  }
}

/// The bridge from "here is your money" to "here is what the app found".
class _AttentionStrip extends StatelessWidget {
  const _AttentionStrip({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final n = app.pendingCount;

    // Detected messages exist only in the demo (D2).
    if (!app.isDemoMode) return const AutoCaptureComingLater(dense: true);

    if (n == 0) {
      return Callout(
        tone: CalloutTone.good,
        title: 'Inbox clear',
        text: 'Every detected transaction has been reviewed. '
            'New bank and broker messages will appear here as they arrive.',
        dense: false,
      );
    }

    return HoverCard(
      accent: c.brass,
      onTap: () => onNavigate(Destination.inbox),
      semanticLabel: '$n transactions waiting for review. Open the inbox.',
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: c.brass, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$n found, waiting for you',
                        style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  'Worth ${Money.pkr(app.portfolioAffectingPending, compactStyle: context.prefs.compactNumbers)} '
                  'across SMS and email. Nothing changes until you say so.',
                  style: AppType.body(c.inkMuted, size: 12, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(Icons.arrow_forward_rounded, size: 16, color: c.inkFaint),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _AllocationPanel extends StatelessWidget {
  const _AllocationPanel({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compactNums = context.prefs.compactNumbers;
    final map = app.byAssetClass;

    // Canonical order, never sorted by value — an asset class keeps its colour.
    final segments = [
      for (final ac in AssetClass.values)
        if ((map[ac] ?? 0) > 0)
          AllocSegment(
            key: ac.key,
            label: ac.label,
            value: map[ac]!,
            color: c.assetColor(ac.key),
          ),
    ];

    final ranked = [
      for (final s in segments)
        RankedRow(key: s.key, label: s.label, value: s.value, color: s.color),
    ]..sort((a, b) => b.value.compareTo(a.value));

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Where it all sits',
            eyebrow: 'Allocation',
            subtitle: 'Ranked by size. Colour is fixed per asset class, so it never '
                'moves when the numbers do.',
            trailing: AppButton(
              label: 'Open portfolio',
              tone: ButtonTone.ghost,
              dense: true,
              icon: Icons.north_east_rounded,
              onPressed: () => onNavigate(Destination.portfolio),
            ),
          ),
          const SizedBox(height: Insets.md),
          AllocationRail(
            segments: segments,
            compactNumbers: compactNums,
            onTap: (s) => onNavigate(Destination.portfolio, classKey: s.key),
          ),
          const SizedBox(height: Insets.lg),
          RankedBars(
            rows: ranked,
            compactNumbers: compactNums,
            onTap: (r) => onNavigate(Destination.portfolio, classKey: r.key),
          ),
        ],
      ),
    );
  }
}

class _LiquidityPanel extends StatelessWidget {
  const _LiquidityPanel({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compactNums = context.prefs.compactNumbers;

    final buckets = <Liquidity, double>{};
    for (final h in app.holdings) {
      buckets[h.liquidity] = (buckets[h.liquidity] ?? 0) + h.value;
    }

    // Ordinal, not categorical: one hue getting darker as the money gets
    // harder to reach.
    final rows = [
      for (var i = 0; i < Liquidity.values.length; i++)
        RankedRow(
          key: Liquidity.values[i].name,
          label: Liquidity.values[i].label,
          value: buckets[Liquidity.values[i]] ?? 0,
          color: c.ordinalAt(i),
          note: Liquidity.values[i].blurb,
        ),
    ];

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'How fast can you reach it',
            eyebrow: 'Liquidity',
            subtitle: 'The question a net worth figure never answers.',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          RankedBars(rows: rows, compactNumbers: compactNums, showShare: true),
          const SizedBox(height: 4),
          Callout(
            tone: app.propertyShare > 50 ? CalloutTone.warn : CalloutTone.info,
            dense: true,
            text: '${Money.pkr(app.liquidWithinAWeek, compactStyle: compactNums)} is reachable '
                'inside a working week — ${(app.liquidWithinAWeek / app.totalAssets * 100).toStringAsFixed(0)}% '
                'of what you own. The rest needs a buyer, a notice period, or a balloting result.',
          ),
        ],
      ),
    );
  }
}

class _ZakatMini extends StatelessWidget {
  const _ZakatMini({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compactNums = context.prefs.compactNumbers;

    return HoverCard(
      accent: c.brass,
      onTap: () => onNavigate(Destination.zakat),
      padding: const EdgeInsets.all(Insets.lg),
      semanticLabel: 'Zakat due in ${app.daysToZakat} days. Open the zakat worksheet.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.balance_rounded, size: 15, color: c.brass),
              const SizedBox(width: 8),
              const Eyebrow('Zakat'),
              const Spacer(),
              Tag('${app.daysToZakat} days', color: c.brass, dense: true),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            Money.pkr(app.zakatPayable, compactStyle: compactNums),
            style: AppType.number(c.ink, size: 24),
          ),
          const SizedBox(height: 7),
          Text(
            'On a zakatable base of ${Money.pkr(app.zakatBase, compactStyle: compactNums)}, '
            'against a ${app.nisabBasis == NisabBasis.silver ? 'silver' : 'gold'} nisab of '
            '${Money.pkr(app.nisab, compactStyle: compactNums)}.'
            '${app.isDemoMode ? '' : ' ${app.nisabSourceNote}'}',
            key: const ValueKey('overview-nisab-line'),
            style: AppType.body(c.inkMuted, size: 12, height: 1.5),
          ),
          const SizedBox(height: 12),
          ProgressRail(
            fraction: (app.zakatBase / (app.nisab * 80)).clamp(0, 1),
            color: c.brass,
            markerFraction: 1 / 80,
            markerLabel: 'Nisab threshold',
          ),
          const SizedBox(height: 8),
          Text(
            app.zakatDateIsSample
                ? 'Sample date ${Dates.long(app.zakatDate)} · your own hawl date cannot be set yet'
                : 'Due ${Dates.long(app.zakatDate)} · ${Persona.zakatDateNote}',
            style: AppType.body(c.inkFaint, size: 11),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _InsightsSection extends StatelessWidget {
  const _InsightsSection({
    required this.onNavigate,
    required this.compact,
    this.limit,
    this.onShowAll,
  });

  final NavigateTo onNavigate;
  final bool compact;

  /// Caps how many cards render, in Simple mode. Null shows everything.
  final int? limit;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final shown = limit == null ? demoInsights : demoInsights.take(limit!).toList();
    final hiddenCount = demoInsights.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(
          title: 'What the agents noticed',
          eyebrow: 'Needs a decision',
          subtitle: 'Ranked by how much money is at stake, not by how recent it is.',
          trailing: Tag(
            '${demoInsights.length} open',
            color: c.inkMuted,
            icon: Icons.circle_outlined,
          ),
        ),
        const SizedBox(height: Insets.md),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth > 1180 ? 3 : (box.maxWidth > 760 ? 2 : 1);
            const gap = Insets.md;
            final w = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final i in shown)
                  SizedBox(width: w, child: _InsightCard(insight: i, onNavigate: onNavigate)),
              ],
            );
          },
        ),
        if (hiddenCount > 0) ...[
          const SizedBox(height: Insets.md),
          AppButton(
            label: 'Show all $hiddenCount more',
            tone: ButtonTone.ghost,
            dense: true,
            icon: Icons.expand_more_rounded,
            onPressed: onShowAll,
          ),
        ],
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight, required this.onNavigate});

  final Insight insight;
  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (tint, icon) = switch (insight.tone) {
      InsightTone.critical => (c.negative, Icons.priority_high_rounded),
      InsightTone.warning => (c.caution, Icons.error_outline_rounded),
      InsightTone.opportunity => (c.positive, Icons.trending_up_rounded),
      InsightTone.neutral => (c.lapis, Icons.info_outline_rounded),
    };

    return HoverCard(
      accent: tint,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      onTap: () => _route(insight.id),
      semanticLabel: insight.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: tint),
              const SizedBox(width: 7),
              if (insight.metric != null)
                Text(
                  insight.metric!,
                  style: AppType.mono(tint, size: 11.5, weight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            insight.title,
            style: AppType.body(c.ink, size: 14, weight: FontWeight.w600, height: 1.35),
          ),
          const SizedBox(height: 8),
          Text(insight.body, style: AppType.body(c.inkMuted, size: 12.5, height: 1.55)),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                insight.action,
                style: AppType.body(tint, size: 12, weight: FontWeight.w600),
              ),
              const SizedBox(width: 5),
              Icon(Icons.arrow_forward_rounded, size: 13, color: tint),
            ],
          ),
        ],
      ),
    );
  }

  void _route(String id) => switch (id) {
        'ins-concentration' => onNavigate(Destination.agents, sessionId: 'ses-plot'),
        'ins-stale' => onNavigate(Destination.portfolio, classKey: 'property'),
        'ins-zakat' => onNavigate(Destination.zakat),
        'ins-idle' => onNavigate(Destination.agents, sessionId: 'ses-cash'),
        'ins-shariah' => onNavigate(Destination.portfolio, classKey: 'equity'),
        'ins-committee' => onNavigate(Destination.portfolio, classKey: 'committee'),
        _ => onNavigate(Destination.portfolio),
      };
}

// ---------------------------------------------------------------------------

/// The dashboard's one piece of agent output. In "Answer" mode it is three
/// lines and a verdict; in "Show working" mode the faithfulness score comes
/// with it, because that is the number that tells you how much to trust the
/// three lines.
class _AgentBrief extends StatelessWidget {
  const _AgentBrief({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final s = sysSession;
    final showWorking = app.explanationMode == ExplanationMode.reasoning;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: app.isDemoMode ? 'Today\'s brief' : 'Example brief',
            eyebrow: 'From the agents',
            subtitle: s.question,
            trailing: AppButton(
              label: 'Open the debate',
              tone: ButtonTone.secondary,
              dense: true,
              icon: Icons.forum_outlined,
              onPressed: () => onNavigate(Destination.agents, sessionId: s.id),
            ),
          ),
          if (!app.isDemoMode) ...[
            const SizedBox(height: 10),
            const SampleLabel(
              key: ValueKey('brief-pre-run'),
              label: 'Pre-run example',
              tooltip: 'A debate run in advance on the sample portfolio. Live agent '
                  'sessions on your own holdings come later.',
            ),
            const SizedBox(height: 6),
            Text(
              'Run on the sample portfolio, not on your holdings. Live agent sessions come later.',
              style: AppType.body(c.inkFaint, size: 11.5, height: 1.5),
            ),
          ] else if (app.riskProfile != null) ...[
            const SizedBox(height: 10),
            Tag(
              'Weighed for a ${app.riskProfile!.label} profile',
              color: c.lapis,
              icon: Icons.tune_rounded,
              dense: true,
              tooltip: app.riskProfile!.blurb,
            ),
          ],
          const SizedBox(height: Insets.lg),
          Responsive(
            flexes: const [4, 8],
            gap: Insets.lg,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VerdictBadge(verdict: s.verdict, confidence: s.confidence),
                  const SizedBox(height: 12),
                  Text(
                    s.verdictDetail,
                    style: AppType.body(c.ink, size: 13, height: 1.5, weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 12),
                  Text(s.subtitle, style: AppType.body(c.inkFaint, size: 11.5, height: 1.5)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < s.headlineReasons.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: c.jadeSoft,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            alignment: Alignment.center,
                            child: Text('${i + 1}',
                                style: AppType.mono(c.jade, size: 10, weight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              s.headlineReasons[i],
                              style: AppType.body(c.inkMuted, size: 13, height: 1.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (showWorking) ...[
                    const SizedBox(height: 6),
                    FaithfulnessStrip(
                      report: s.faithfulness,
                      onOpen: () => onNavigate(Destination.agents, sessionId: s.id),
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.visibility_outlined, size: 13, color: c.inkFaint),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Switch to "Show working" in the top bar to see the full debate, '
                            'the evidence behind each line, and how much of this explanation '
                            'actually drove the decision.',
                            style: AppType.body(c.inkFaint, size: 11.5, height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shared between the dashboard and the agents page.
class VerdictBadge extends StatelessWidget {
  const VerdictBadge({super.key, required this.verdict, this.confidence, this.large = false});

  final Verdict verdict;
  final double? confidence;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = switch (verdict) {
      Verdict.buy || Verdict.accumulate => c.positive,
      Verdict.hold => c.lapis,
      Verdict.trim => c.caution,
      Verdict.sell => c.negative,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: large ? 16 : 12, vertical: large ? 10 : 7),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: c.isDark ? 0.15 : 0.1),
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(color: tint.withValues(alpha: 0.4)),
          ),
          child: Text(
            verdict.label,
            style: AppType.mono(tint, size: large ? 18 : 14, weight: FontWeight.w700)
                .copyWith(letterSpacing: 1.4),
          ),
        ),
        if (confidence != null) ...[
          const SizedBox(height: 9),
          ConfidenceMeter(value: confidence!, width: large ? 96 : 74),
        ],
      ],
    );
  }
}

/// One-line summary of the counterfactual harness, with the finding that
/// matters most spelled out rather than buried in a score.
class FaithfulnessStrip extends StatelessWidget {
  const FaithfulnessStrip({super.key, required this.report, this.onOpen});

  final FaithfulnessReport report;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = report.score >= 80
        ? c.positive
        : (report.score >= 60 ? c.caution : c.negative);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_outlined, size: 14, color: tint),
              const SizedBox(width: 8),
              Text(
                'Faithfulness ${report.score.toStringAsFixed(0)}/100',
                style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Text(
                '${report.passing} of ${report.runs.length} interventions behaved',
                style: AppType.body(c.inkFaint, size: 11.5),
              ),
              const Spacer(),
              if (onOpen != null)
                AppButton(
                  label: 'Audit',
                  tone: ButtonTone.ghost,
                  dense: true,
                  onPressed: onOpen,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(report.summary, style: AppType.body(c.inkMuted, size: 12, height: 1.55)),
        ],
      ),
    );
  }
}

class _ActivityLog extends StatelessWidget {
  const _ActivityLog({required this.entries, this.saved = false});

  final List<String> entries;

  /// True when the entries are the saved log rather than this session's.
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      sunken: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(saved ? 'Recent activity' : 'This session'),
          const SizedBox(height: 12),
          for (final e in entries.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  Icon(Icons.check_rounded, size: 12, color: c.jade),
                  const SizedBox(width: 9),
                  Expanded(child: Text(e, style: AppType.body(c.inkMuted, size: 12))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// Shown at most twice, the first time a new user reaches the dashboard. Not
/// asking to auto-capture everything forever — asking about the one or two
/// things already sitting in the inbox, so the answer means something.
class _AutoLogDialog extends StatelessWidget {
  const _AutoLogDialog({required this.signal, required this.onAccept, required this.onDecline});

  final Signal signal;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compactNums = context.prefs.compactNumbers;
    final s = signal;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(Insets.lg),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(Corners.xl),
              border: Border.all(color: c.borderStrong),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_outlined, size: 15, color: c.lapis),
                    const SizedBox(width: 8),
                    const Eyebrow('Found in your messages'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(s.title, style: AppType.title(c.ink, size: 19)),
                const SizedBox(height: 6),
                Text(
                  '${s.channel.label} · ${s.sender} · ${Money.pkr(s.amount, compactStyle: compactNums)}',
                  style: AppType.body(c.inkFaint, size: 12),
                ),
                const SizedBox(height: Insets.md),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.jadeSoft,
                    borderRadius: BorderRadius.circular(Corners.md),
                    border: Border.all(color: c.jade.withValues(alpha: 0.28)),
                  ),
                  child: Text(s.proposal, style: AppType.body(c.ink, size: 12.5, height: 1.5)),
                ),
                const SizedBox(height: Insets.md),
                Text(
                  'Log it automatically, or leave it under Miscellaneous and sort it out later — '
                  'either way nothing else changes without you.',
                  style: AppType.body(c.inkMuted, size: 11.5, height: 1.5),
                ),
                const SizedBox(height: Insets.lg),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Not now',
                        tone: ButtonTone.secondary,
                        expand: true,
                        onPressed: () {
                          Navigator.of(context).pop();
                          onDecline();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: 'Log it',
                        tone: ButtonTone.primary,
                        expand: true,
                        icon: Icons.check_rounded,
                        onPressed: () {
                          Navigator.of(context).pop();
                          onAccept();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The net worth chart on a real account, from `net_worth_snapshots` (D11):
/// a line from two days on, labelled with the real dates; one day's value
/// and "History builds daily" before that; the placeholder with none; and
/// a message when the history could not be loaded.
class _SavedHistory extends StatelessWidget {
  const _SavedHistory({required this.snapshots, required this.error});

  final List<NetWorthSnapshot> snapshots;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compactNums = context.prefs.compactNumbers;
    if (snapshots.length < 2) {
      return _HistoryBuilding(single: snapshots.isEmpty ? null : snapshots.single, error: error);
    }
    final first = snapshots.first, last = snapshots.last;
    final change = first.netWorth == 0 ? null : (last.netWorth - first.netWorth) / first.netWorth.abs() * 100;
    return Column(
      key: const ValueKey('history-chart'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Eyebrow('Net worth history'),
            DeltaLabel(delta: change, label: 'since ${Dates.long(first.date)}', size: 12.5),
          ],
        ),
        const SizedBox(height: 12),
        TrendChart(
          values: [for (final s in snapshots) s.netWorth],
          labels: [for (final s in snapshots) Dates.long(s.date)],
          height: 168,
          compactNumbers: compactNums,
        ),
        const SizedBox(height: 6),
        Text(
          '${snapshots.length} daily readings, ${Dates.long(first.date)} to ${Dates.long(last.date)}. '
          'One per day, saved from your own entries; a day with no visit has no point.',
          style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: AppType.body(c.negative, size: 11.5, height: 1.45)),
        ],
      ],
    );
  }
}

/// In place of the net worth chart on a real account until there are two
/// days of totals: nothing yet, or today's reading alone ([single]).
class _HistoryBuilding extends StatelessWidget {
  const _HistoryBuilding({this.single, this.error});

  final NetWorthSnapshot? single;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compactNums = context.prefs.compactNumbers;
    final one = single;
    return Container(
      key: const ValueKey('history-building'),
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.timeline_rounded, size: 15, color: c.inkFaint),
              const SizedBox(width: 8),
              const Eyebrow('Net worth history'),
            ],
          ),
          const SizedBox(height: 10),
          if (error != null) ...[
            Text(
              'Your history could not be loaded',
              key: const ValueKey('history-error'),
              style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              '$error Your portfolio itself loaded; reload to try the history again.',
              style: AppType.body(c.inkMuted, size: 12, height: 1.5),
            ),
          ] else if (one != null) ...[
            Text(
              Money.pkr(one.netWorth, compactStyle: compactNums),
              key: const ValueKey('history-one-point'),
              style: AppType.number(c.ink, size: 20),
            ),
            const SizedBox(height: 4),
            Text(
              'Net worth on ${Dates.long(one.date)} · History builds daily',
              style: AppType.body(c.ink, size: 13, weight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Mizan does not invent past figures. Each day you open the app or change a '
              'holding or liability, that day\'s total is saved; the chart appears from the '
              'second day.',
              style: AppType.body(c.inkMuted, size: 12, height: 1.5),
            ),
          ] else ...[
            Text(
              'Your history builds as you add data',
              style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Mizan does not invent past figures. The total on the left is today\'s, from '
              'what you have entered; a chart appears once there is more than one point in '
              'time to draw.',
              style: AppType.body(c.inkMuted, size: 12, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }
}

/// In place of the agents' insights on a real account.
class _InsightsComingLater extends StatelessWidget {
  const _InsightsComingLater();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(title: 'What the agents noticed', eyebrow: 'Insights'),
        SizedBox(height: Insets.md),
        Callout(
          key: ValueKey('insights-coming-later'),
          tone: CalloutTone.info,
          title: 'Insights on your holdings: coming later',
          text: 'Insights come from live agent sessions, which are not connected yet. The '
              'demo\'s insights were written for the sample portfolio, so they are not shown '
              'on your data.',
        ),
      ],
    );
  }
}

/// The Overview for an account with no holdings yet: copy in the demo
/// portfolio (`seed_demo_portfolio()` in Supabase mode), or add a holding by
/// hand.
class _EmptyOverview extends StatelessWidget {
  const _EmptyOverview();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final seeding = app.isSeeding;
    final error = app.seedError;

    return ListView(
      key: const ValueKey('empty-overview'),
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Your portfolio is empty',
                    body: 'Nothing has been added to this account yet, so there is no net worth '
                        'to show. Add your first holding by hand, or load the demo portfolio to '
                        'explore Mizan with sample holdings, liabilities, goals and a committee; it '
                        'is copied into your account and saved.',
                    action: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        AppButton(
                          key: const ValueKey('load-demo-portfolio'),
                          label: seeding ? 'Loading the demo portfolio…' : 'Load demo portfolio',
                          tone: ButtonTone.primary,
                          icon: seeding ? Icons.hourglass_top_rounded : Icons.download_rounded,
                          onPressed: seeding ? null : app.loadDemoPortfolio,
                        ),
                        AppButton(
                          key: const ValueKey('add-manually'),
                          label: 'Add manually',
                          icon: Icons.add_rounded,
                          onPressed: seeding ? null : () => showHoldingForm(context),
                        ),
                      ],
                    ),
                  ),
                  if (error != null) ...[
                    Callout(
                      key: const ValueKey('seed-error'),
                      tone: CalloutTone.danger,
                      title: 'Not loaded',
                      text: error,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
