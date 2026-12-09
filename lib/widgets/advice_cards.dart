import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/sector_groups.dart';
import '../data/psx_sectors.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';
import 'entry_form.dart';

/// ---------------------------------------------------------------------------
/// The pieces Q2 (advice on one stock) and Q3 (portfolio review) share (plan
/// F2, D23-D28): the per-question controls, the job status, the option or
/// candidate card and the explanation.
///
/// Every number on a card is the backend's, with its date and source; the
/// band, range and chance of a loss say how they were computed; every stock
/// the option involves shows its debate (or "not debated") and how deep its
/// evidence is. Nothing here talks to the network.
/// ---------------------------------------------------------------------------

String fractionPct(double f) => '${(f * 100).toStringAsFixed(1)}%';

/// What the backend's option and candidate kinds mean, in words.
String adviceKindLabel(String kind) => switch (kind) {
      'exit_split' => 'Sell all, split into the best candidates',
      'sell_half_move' => 'Sell half, move it to the best candidate',
      'keep_stop' => 'Keep, with a stop',
      'keep' => 'Keep as it is',
      'trim_to_cap' => 'Trim to the weight cap',
      'move_to_candidate' => 'Move a part to a candidate',
      'add_to_cap' => 'Add up to the weight cap',
      'exit_breach' => 'Sell all (rule breach)',
      'minimal' => 'Minimal change',
      'balanced' => 'Balanced',
      'goal_focused' => 'Goal-focused',
      _ => kind,
    };

/// What each rule an option cites did, in the backend's words: the plan's
/// trace lines for that rule first (joined when a rule ran more than once),
/// then the rule's general description.
Map<String, String> ruleDescriptions(List<TraceStep> trace, Map<String, String> ruleTexts) {
  final out = <String, List<String>>{};
  for (final t in trace) {
    if (t.text.isNotEmpty) (out[t.rule] ??= []).add(t.text);
  }
  return {...ruleTexts, for (final e in out.entries) e.key: e.value.join(' ')};
}

String _goalLabel(String id) => InvestGoal.fromId(id)?.label ?? (id == 'balanced' ? 'Balanced' : id);

/// "Risk for this question", goal chips, horizon and new cash (D23).
class AdvisorQuestionControls extends StatelessWidget {
  const AdvisorQuestionControls({
    super.key,
    required this.prefix,
    required this.risk,
    required this.onRisk,
    required this.goal,
    required this.onGoal,
    required this.horizon,
    required this.onHorizon,
    required this.newCash,
    this.goalHelp,
    this.horizonHelp,
  });

  /// Key prefix: `stock` or `review`.
  final String prefix;
  final RiskProfile risk;
  final ValueChanged<RiskProfile> onRisk;
  final InvestGoal? goal;
  final ValueChanged<InvestGoal> onGoal;
  final InvestHorizon? horizon;
  final ValueChanged<InvestHorizon> onHorizon;
  final TextEditingController newCash;
  final String? goalHelp, horizonHelp;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final saved = app.riskProfile;
    TextStyle label() => AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700);
    TextStyle help() => AppType.body(c.inkFaint, size: 11.5, height: 1.4);

    Widget chips<T>(String key, List<T> values, T? value, String Function(T) name, ValueChanged<T> onTap) => Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final v in values)
              AppButton(
                key: ValueKey('$prefix-$key-${name(v)}'),
                label: name(v),
                dense: true,
                tone: v == value ? ButtonTone.primary : ButtonTone.secondary,
                icon: v == value ? Icons.check_rounded : null,
                onPressed: () => onTap(v),
              ),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Risk for this question', style: label()),
        const SizedBox(height: 6),
        Segmented<RiskProfile>(
          key: ValueKey('$prefix-risk'),
          value: risk,
          options: RiskProfile.values,
          labels: (r) => r.label,
          dense: true,
          onChanged: onRisk,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              saved == null ? 'You have no default yet.' : 'Your default: ${saved.label}. This applies to this question only.',
              key: ValueKey('$prefix-risk-default'),
              style: help(),
            ),
            if (saved != risk)
              AppButton(
                key: ValueKey('$prefix-make-default'),
                label: 'Make this my default',
                tone: ButtonTone.ghost,
                dense: true,
                onPressed: () => app.setDefaultRisk(risk),
              ),
          ],
        ),
        const SizedBox(height: Insets.sm),
        Text('Goal', style: label()),
        const SizedBox(height: 6),
        chips<InvestGoal>('goal', InvestGoal.values, goal, (g) => g.label, onGoal),
        if (goalHelp != null) ...[const SizedBox(height: 4), Text(goalHelp!, style: help())],
        const SizedBox(height: Insets.sm),
        Text('Horizon', style: label()),
        const SizedBox(height: 6),
        chips<InvestHorizon>('horizon', InvestHorizon.values, horizon, (h) => h.label, onHorizon),
        if (horizonHelp != null) ...[const SizedBox(height: 4), Text(horizonHelp!, style: help())],
        const SizedBox(height: Insets.sm),
        EntryField(
          key: ValueKey('$prefix-new-cash'),
          controller: newCash,
          label: 'New cash, PKR (optional)',
          hint: 'e.g. 100000',
          number: true,
          help: 'Money you would add for this question. Your cash holdings are not counted.',
          validator: (v) => validateAmount(v, required: false),
        ),
      ],
    );
  }
}

/// Which holdings are sent, and which are not analysed and why (D24).
class AdvisorHoldingsNote extends StatelessWidget {
  const AdvisorHoldingsNote({super.key, required this.holdings, required this.prefix});

  final AdvisorHoldings holdings;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final style = AppType.body(c.inkFaint, size: 11.5, height: 1.45);
    return Column(
      key: ValueKey('$prefix-holdings-note'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          holdings.sent.isEmpty
              ? 'None of your stocks is sent: none has a PSX ticker and a whole number of shares.'
              : 'Sent to the service: ${[for (final (h, s) in holdings.sent) '${s.ticker} ${s.lots} shares (average cost '
                  'PKR ${Money.exact(s.avgCostPkr)}${h.invested > 0 ? '' : ', from the price'})'].join('; ')}.',
          style: style,
        ),
        for (final (h, why) in holdings.notAnalysed)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('${h.name}: $why', key: ValueKey('$prefix-not-analysed-${h.id}'), style: style),
          ),
        if (holdings.notAnalysed.any((x) => x.$2.contains('no ticker')))
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('Add the PSX ticker with Edit on the holding to include it.', style: style),
          ),
        if (holdings.otherCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${holdings.otherCount} other holding${holdings.otherCount == 1 ? ' is' : 's are'} not shares and '
              '${holdings.otherCount == 1 ? 'is' : 'are'} not analysed.',
              style: style,
            ),
          ),
      ],
    );
  }
}

/// Running (with progress and Stop), stopped or failed (with Check again or
/// Try again), or finished.
class AdviceJobStatus extends StatelessWidget {
  const AdviceJobStatus({
    super.key,
    required this.prefix,
    required this.running,
    required this.job,
    required this.failure,
    required this.hasAdvice,
    required this.isFinal,
    required this.onStop,
    required this.onResume,
    this.onRetry,
    this.adviceId,
    this.asOf,
    this.updatedAt,
    this.modelNote,
    this.extra,
  });

  final String prefix;
  final bool running;
  final AdviceJob? job;
  final MizanApiFailure? failure;
  final bool hasAdvice, isFinal;
  final VoidCallback onStop, onResume;
  final VoidCallback? onRetry;
  final String? adviceId, asOf;
  final DateTime? updatedAt;
  final String? modelNote;

  /// Shown under a finished status (for example "Check these too").
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final job = this.job;
    final failure = this.failure;

    if (running) {
      final fraction = job == null || job.total == 0 ? 0.0 : (job.step / job.total).clamp(0.0, 1.0);
      return Panel(
        key: ValueKey('$prefix-running'),
        padding: const EdgeInsets.all(Insets.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: c.jade)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hasAdvice ? 'Full check running: debating the stocks involved…' : 'Building the options from prices…',
                    style: AppType.body(c.ink, size: 13, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (job != null) ...[
              const SizedBox(height: 10),
              ProgressRail(fraction: fraction),
              const SizedBox(height: 6),
              Text(
                '${job.progress.isEmpty ? job.stage : job.progress}'
                '${job.total > 0 ? ' (step ${job.step} of ${job.total})' : ''}',
                key: ValueKey('$prefix-progress'),
                style: AppType.body(c.inkMuted, size: 12, height: 1.4),
              ),
            ],
            if (hasAdvice) ...[
              const SizedBox(height: 8),
              Text(
                'Shown below: the answer from code. It is not final: options waiting for a debate are not recommended '
                'yet, and the recommendation can change when the checks finish.',
                style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                key: ValueKey('$prefix-stop'),
                label: 'Stop',
                tone: ButtonTone.ghost,
                dense: true,
                onPressed: onStop,
              ),
            ),
          ],
        ),
      );
    }

    if (failure != null) {
      final canResume = job != null && !job.finished;
      final stopped = failure.kind == MizanFailureKind.cancelled;
      return Panel(
        key: ValueKey('$prefix-failure'),
        padding: const EdgeInsets.all(Insets.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Callout(
              tone: stopped || failure.kind == MizanFailureKind.badRequest ? CalloutTone.warn : CalloutTone.danger,
              title: failure.title,
              text: [
                failure.explanation,
                if (failure.detail != null) 'Backend said: ${failure.detail}',
                if (failure.statusCode != null) 'HTTP ${failure.statusCode}.',
                if (hasAdvice) 'The answer below is the one from code, not final.',
              ].join(' '),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canResume)
                  AppButton(
                    key: ValueKey('$prefix-check-again'),
                    label: 'Check again',
                    icon: Icons.refresh_rounded,
                    dense: true,
                    onPressed: onResume,
                  )
                else if (onRetry != null && failure.kind != MizanFailureKind.notConfigured)
                  AppButton(
                    key: ValueKey('$prefix-try-again'),
                    label: 'Try again',
                    icon: Icons.refresh_rounded,
                    dense: true,
                    onPressed: onRetry,
                  ),
              ],
            ),
            if (extra != null) ...[const SizedBox(height: 8), extra!],
          ],
        ),
      );
    }

    if (job == null || !hasAdvice) return const SizedBox.shrink();

    final id = adviceId ?? '';
    return Panel(
      key: ValueKey('$prefix-finished'),
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (job.isFailed)
            Callout(
              key: ValueKey('$prefix-job-failed'),
              tone: CalloutTone.warn,
              title: 'The checks stopped before the end',
              text: [
                job.error ?? 'The job failed.',
                if (job.errorKind != null) '(${job.errorKind})',
                if (job.resetsAt != null) 'The model can be used again after ${job.resetsAt}.',
                ?modelNote,
                'The answer below keeps what was checked before it stopped.',
              ].join(' '),
            )
          else
            Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 16, color: c.positive),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isFinal ? 'Final answer: the checks have finished.' : 'Answer from code (no checks ran).',
                    style: AppType.body(c.ink, size: 13, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          if (!job.isFailed && modelNote != null) ...[
            const SizedBox(height: 6),
            Text(modelNote!, style: AppType.body(c.inkMuted, size: 12, height: 1.4)),
          ],
          const SizedBox(height: 6),
          Text(
            'Advice ${id.length > 8 ? id.substring(0, 8) : id} · prices as of ${asOf ?? '?'} · received '
            '${updatedAt == null ? '' : Dates.stamp(updatedAt!)}',
            style: AppType.body(c.inkFaint, size: 11.5, height: 1.4),
          ),
          if (extra != null) ...[const SizedBox(height: 8), extra!],
        ],
      ),
    );
  }
}

/// A stock's debate as the card shows it.
class StockFaith {
  const StockFaith({this.direction, this.confidence, this.composite, this.contested, this.abstained, this.runId, this.source = '', this.level});

  final String? direction;
  final double? confidence, composite;
  final bool? contested, abstained;
  final String? runId;

  /// stored / new, when the job said.
  final String source;
  final String? level;

  bool get debated => direction != null || composite != null;

  static StockFaith? of(AdviceDebate? d) => d == null || (d.direction == null && d.composite == null)
      ? null
      : StockFaith(
          direction: d.direction,
          confidence: d.confidence,
          composite: d.composite,
          contested: d.contested,
          abstained: d.abstained,
          runId: d.runId,
          source: d.source,
          level: d.level,
        );

  static StockFaith? ofView(PickDebate? d) => d == null || (d.direction == null && d.composite == null)
      ? null
      : StockFaith(
          direction: d.direction,
          confidence: d.confidence,
          composite: d.composite,
          contested: d.contested,
          abstained: d.abstained,
          runId: d.runId,
        );

  String get text => [
        ?direction,
        if (confidence != null) 'confidence ${confidence!.toStringAsFixed(2)}',
        if (composite != null) 'faithfulness ${composite!.toStringAsFixed(2)}',
        if (contested == true) 'contested',
        if (abstained == true) 'abstained',
        ?level,
        if (source.isNotEmpty) '$source run',
        if (runId != null) 'run ${runId!.length > 8 ? runId!.substring(0, 8) : runId}',
      ].join(' · ');
}

/// One Q2 option or Q3 candidate.
class AdviceChoiceCard extends StatefulWidget {
  const AdviceChoiceCard({
    super.key,
    required this.choice,
    required this.faith,
    required this.ruleTexts,
    this.blocked,
    this.notes = const [],
    this.footer,
  });

  final AdviceChoice choice;

  /// The debate of each stock involved, or null for "not debated".
  final StockFaith? Function(String ticker) faith;
  final Map<String, String> ruleTexts;

  /// Why the option cannot be taken (not available); the rest is not shown.
  final String? blocked;

  /// Callouts under the title: waiting for a debate, pending trades,
  /// turnover, breaches left.
  final List<Widget> notes;
  final Widget? footer;

  @override
  State<AdviceChoiceCard> createState() => _AdviceChoiceCardState();
}

class _AdviceChoiceCardState extends State<AdviceChoiceCard> {
  bool _trace = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final o = widget.choice;
    final above = o.bandLabel == 'above';
    final bandColor = switch (o.bandLabel) { 'fits' => c.positive, 'above' => c.negative, _ => c.caution };
    final small = AppType.body(c.inkFaint, size: 11.5, height: 1.45);
    final risk = o.risk;
    final out = o.outcomes;
    final keys = {...o.weightsBefore.keys, ...o.weightsAfter.keys}.toList()
      ..sort((a, b) => (o.weightsAfter[b] ?? 0).compareTo(o.weightsAfter[a] ?? 0));
    // Weights by sector (D29): the backend's own weights, summed per sector; cash is not a stock.
    final stockKeys = keys.where((k) => k != 'CASH').toList();
    final sectorsAfter = groupBySector<String>(stockKeys, tickerOf: (k) => k, valueOf: (k) => o.weightsAfter[k] ?? 0);
    double beforeOf(String sector) =>
        stockKeys.where((k) => sectorOf(k) == sector).fold<double>(0, (s, k) => s + (o.weightsBefore[k] ?? 0));
    final sectorNote = sectorConcentrationNote(sectorsAfter, what: 'the stocks in this portfolio after these trades');

    return Panel(
      key: ValueKey('choice-${o.id}'),
      padding: const EdgeInsets.all(Insets.lg),
      child: Opacity(
        opacity: above || widget.blocked != null ? 0.75 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(adviceKindLabel(o.kind), style: AppType.title(c.ink, size: 17)),
                if (o.recommended)
                  Tag('Recommended', key: ValueKey('choice-${o.id}-recommended'), color: c.positive, icon: Icons.verified_rounded),
                if (widget.blocked != null) Tag('Not available', color: c.inkMuted, icon: Icons.block_rounded),
                if (risk != null && risk.bandText.isNotEmpty)
                  Tag(risk.bandText, color: bandColor, icon: Icons.speed_rounded)
                else if (o.bandLabel.isNotEmpty)
                  Tag(o.bandLabel, color: bandColor, icon: Icons.speed_rounded),
              ],
            ),
            const SizedBox(height: 4),
            Text(o.title, style: AppType.body(c.inkMuted, size: 12.5, height: 1.4)),
            if (widget.blocked != null) ...[
              const SizedBox(height: 8),
              Text(widget.blocked!, key: ValueKey('choice-${o.id}-blocked'), style: AppType.body(c.inkMuted, size: 12.5, height: 1.45)),
            ] else ...[
              if (above) ...[
                const SizedBox(height: 8),
                Callout(
                  tone: CalloutTone.warn,
                  dense: true,
                  text: 'Above your risk band: shown for comparison, never recommended.',
                ),
              ],
              for (final n in widget.notes) ...[const SizedBox(height: 8), n],
              if (o.why.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(o.why, style: AppType.body(c.ink, size: 12.5, height: 1.45)),
              ],
              const SizedBox(height: 10),
              Text('Trades', style: AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              if (o.trades.isEmpty)
                Text('No trade.', style: AppType.body(c.inkMuted, size: 12.5))
              else
                for (final (i, t) in o.trades.indexed)
                  Padding(
                    key: ValueKey('choice-${o.id}-trade-$i'),
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t.isBuy ? 'Buy' : 'Sell'} ${t.shares} ${t.ticker} (${t.lots} lot${t.lots == 1 ? '' : 's'}) at '
                          'PKR ${Money.exact(t.pricePkr)} = PKR ${Money.exact(t.valuePkr)}; fees PKR ${Money.exact(t.fees.totalPkr)}',
                          style: AppType.body(t.isBuy ? c.ink : c.negative, size: 12.5, weight: FontWeight.w600, height: 1.4),
                        ),
                        Text(
                          'Close of ${t.priceDate}, ${t.priceSource}.${t.reason == null ? '' : ' ${t.reason}'}'
                          '${t.check == null ? '' : ' Checked by ${t.check == 'rule' ? 'a rule' : 'a debate'}.'}',
                          style: small,
                        ),
                      ],
                    ),
                  ),
              if (o.trades.isNotEmpty && o.trades.first.fees.note.isNotEmpty)
                Text(o.trades.first.fees.note, style: small),
              if (o case StockOption(:final stop?)) ...[
                const SizedBox(height: 6),
                DetailRow(label: 'Stop price', value: 'PKR ${Money.exact(stop.stopPricePkr)}'),
                Text(
                  '${stop.distancePct == null ? '' : '${stop.distancePct!.toStringAsFixed(2)}% below the close; '}'
                  '${stop.note}${stop.source.isEmpty ? '' : ' (${stop.source}, ${stop.priceDate})'}.',
                  style: small,
                ),
              ],
              const SizedBox(height: 8),
              if (o.feesPkr != null) DetailRow(label: 'Fees', value: 'PKR ${Money.exact(o.feesPkr!)}'),
              if (o.turnoverPkr != null)
                DetailRow(
                  label: 'Turnover',
                  value: 'PKR ${Money.exact(o.turnoverPkr!)}'
                      '${o is PortfolioCandidate && o.turnoverPct != null ? ' (${o.turnoverPct!.toStringAsFixed(2)}% of '
                          'the portfolio${o.turnoverLimitPct == null ? '' : '; limit ${o.turnoverLimitPct!.toStringAsFixed(0)}%'})' : ''}',
                ),
              if (o.cashAfterPkr != null) DetailRow(label: 'Cash after', value: 'PKR ${Money.exact(o.cashAfterPkr!)}'),
              if (keys.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Weights, before → after', style: AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  [
                    for (final k in keys)
                      '${k == 'CASH' ? 'Cash' : k} ${fractionPct(o.weightsBefore[k] ?? 0)} → ${fractionPct(o.weightsAfter[k] ?? 0)}',
                  ].join(' · '),
                  key: ValueKey('choice-${o.id}-weights'),
                  style: AppType.body(c.ink, size: 12, height: 1.5),
                ),
              ],
              if (stockKeys.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Weights by sector, before → after', style: AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  [
                    for (final g in sectorsAfter)
                      '${g.sector} ${fractionPct(beforeOf(g.sector))} → ${fractionPct(g.value)}',
                  ].join(' · '),
                  key: ValueKey('choice-${o.id}-sectors'),
                  style: AppType.body(c.ink, size: 12, height: 1.5),
                ),
                if (sectorNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(sectorNote, key: ValueKey('choice-${o.id}-sector-note'), style: small),
                  ),
              ],
              if (risk != null) ...[
                const SizedBox(height: 8),
                if (risk.volatilityPct != null)
                  DetailRow(label: 'Ups and downs (yearly volatility)', value: '${risk.volatilityPct!.toStringAsFixed(2)}%'),
                if (risk.worstDrawdownPct != null)
                  DetailRow(label: 'Worst fall in the last year', value: '${risk.worstDrawdownPct!.toStringAsFixed(2)}%'),
                Text(
                  '${risk.bandText}: ${risk.bandReason}. Computed ${risk.firstDate} to ${risk.lastDate}, ${risk.source}.',
                  key: ValueKey('choice-${o.id}-band'),
                  style: small,
                ),
              ],
              for (final n in [?o.riskNote, ?o.bandRetryNote])
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(n, style: small)),
              if (out != null && out.p10Pct != null && out.p90Pct != null) ...[
                const SizedBox(height: 6),
                DetailRow(label: 'Range (8 in 10 simulated paths)', value: '${Money.pct(out.p10Pct!)} to ${Money.pct(out.p90Pct!)}'),
                if ((o.chanceOfLoss ?? out.shareLoss) != null)
                  DetailRow(label: 'Chance of ending with a loss', value: fractionPct(o.chanceOfLoss ?? out.shareLoss!)),
                Text(
                  'From past prices, not a forecast: ${out.note.isEmpty ? 'a resampling of history' : out.note}.',
                  key: ValueKey('choice-${o.id}-range'),
                  style: small,
                ),
              ],
              if (o.fitAfter != null) DetailRow(label: 'Goal fit after (a fit score, not a forecast)', value: o.fitAfter!.toStringAsFixed(2)),
              const SizedBox(height: 10),
              Text('Stocks involved', style: AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              for (final t in o.tickers) _StockLine(ticker: t, faith: widget.faith(t), depth: o.evidenceDepth[t], id: o.id),
              if (o.rules.isNotEmpty) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton(
                    key: ValueKey('choice-${o.id}-trace'),
                    label: _trace ? 'Hide the rules trace' : 'Show the rules trace (${o.rules.length})',
                    tone: ButtonTone.ghost,
                    dense: true,
                    icon: Icons.account_tree_outlined,
                    onPressed: () => setState(() => _trace = !_trace),
                  ),
                ),
                if (_trace)
                  for (final r in o.rules)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('$r: ${widget.ruleTexts[r] ?? 'no description sent'}', style: small),
                    ),
              ],
              if (o.scorecardIds.isNotEmpty || o.debateIds.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  [
                    if (o.scorecardIds.isNotEmpty) 'Scorecards: ${o.scorecardIds.join(', ')}',
                    if (o.debateIds.isNotEmpty) 'Debate runs: ${o.debateIds.join(', ')}',
                  ].join('. '),
                  style: AppType.mono(c.inkFaint, size: 10.5),
                ),
              ],
              if (widget.footer != null) ...[const SizedBox(height: Insets.md), widget.footer!],
            ],
          ],
        ),
      ),
    );
  }
}

class _StockLine extends StatelessWidget {
  const _StockLine({required this.ticker, required this.faith, required this.depth, required this.id});

  final String ticker;
  final StockFaith? faith;
  final String? depth;
  final String id;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final f = faith;
    return Padding(
      key: ValueKey('choice-$id-stock-$ticker'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(ticker, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w700)),
          Tag(sectorOf(ticker), dense: true, color: c.inkMuted),
          if (f == null)
            Tag('Not debated', dense: true, color: c.caution, icon: Icons.help_outline_rounded)
          else
            Text(f.text, style: AppType.body(c.inkMuted, size: 12, height: 1.4)),
          if (depth == 'titles_only')
            Tag('Titles only', dense: true, color: c.caution, tooltip: 'The evidence has announcement titles, not their text.')
          else if (depth == 'prices_only')
            Tag('Prices only', dense: true, color: c.caution, tooltip: 'No announcements: prices only.'),
        ],
      ),
    );
  }
}

/// The explanation, who wrote it, and how it was checked.
class AdviceExplanation extends StatelessWidget {
  const AdviceExplanation({
    super.key,
    required this.prefix,
    required this.text,
    required this.source,
    required this.detail,
  });

  final String prefix;
  final String? text;
  final String? source;
  final ExplanationDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final small = AppType.body(c.inkFaint, size: 11.5, height: 1.45);
    return Panel(
      key: ValueKey('$prefix-explanation'),
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('Explanation'),
          const SizedBox(height: 8),
          if (text == null)
            Text('Written when the checks finish.', style: AppType.body(c.inkMuted, size: 12.5))
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                Tag(
                  source == 'model' ? 'Written by the model, checked by code' : 'Template built by code',
                  key: ValueKey('$prefix-explanation-source'),
                  color: source == 'model' ? c.lapis : c.brass,
                  icon: source == 'model' ? Icons.fact_check_outlined : Icons.article_outlined,
                ),
                if (detail.checkPassed == true) Tag('Every number and id checked', dense: true, color: c.positive),
              ],
            ),
            const SizedBox(height: 8),
            Text(text!, style: AppType.body(c.ink, size: 13, height: 1.55)),
            if (detail.note.isNotEmpty) ...[const SizedBox(height: 6), Text(detail.note, style: small)],
            if (detail.modelProblems.isNotEmpty)
              Text('The model\'s text was refused: ${detail.modelProblems.join('; ')}.', key: ValueKey('$prefix-model-refused'), style: small),
            if (detail.modelError != null) Text('The model call failed: ${detail.modelError}.', style: small),
            if (detail.citedIds.isNotEmpty) Text('Cites: ${detail.citedIds.join(', ')}', style: AppType.mono(c.inkFaint, size: 10.5)),
          ],
        ],
      ),
    );
  }
}

/// The notes every answer ends with: debates, not scored, assumptions, the
/// "some picks will lose" sentence.
class AdviceFootnotes extends StatelessWidget {
  const AdviceFootnotes({
    super.key,
    required this.debateNote,
    required this.notScored,
    required this.assumptions,
    required this.notes,
    required this.somePicksWillLose,
    this.goal,
    this.riskLevel,
  });

  final String debateNote;
  final List<NotScored> notScored;
  final List<String> assumptions, notes;
  final String somePicksWillLose;
  final String? goal, riskLevel;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final small = AppType.body(c.inkFaint, size: 11.5, height: 1.45);
    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('How this was worked out'),
          const SizedBox(height: 8),
          if (riskLevel != null || goal != null)
            Text(
              'Built for ${riskLevel == null ? '' : '${riskLevelLabel(riskLevel!)} risk'}'
              '${riskLevel != null && goal != null ? ', ' : ''}${goal == null ? '' : 'goal ${_goalLabel(goal!)}'}.',
              style: AppType.body(c.inkMuted, size: 12, height: 1.45),
            ),
          for (final n in notes) Text(n, style: AppType.body(c.inkMuted, size: 12, height: 1.45)),
          if (debateNote.isNotEmpty) ...[const SizedBox(height: 6), Text(debateNote, style: small)],
          if (notScored.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Not scored: ${notScored.map((n) => '${n.family} (${n.reason})').join('; ')}.', style: small),
          ],
          for (final a in assumptions) Padding(padding: const EdgeInsets.only(top: 4), child: Text(a, style: small)),
          const SizedBox(height: 10),
          Text(somePicksWillLose, style: AppType.body(c.caution, size: 12, height: 1.45, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// The recommendation, or plainly why there is none.
class AdviceRecommendation extends StatelessWidget {
  const AdviceRecommendation({super.key, required this.prefix, required this.recommended, required this.reason, this.counterfactual});

  final String prefix;
  final String? recommended;
  final String reason;
  final AdviceCounterfactual? counterfactual;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Callout(
            key: ValueKey('$prefix-recommendation'),
            tone: recommended == null ? CalloutTone.warn : CalloutTone.info,
            title: recommended == null ? 'Nothing is recommended' : 'Why this one is recommended',
            text: reason.isEmpty ? 'The service sent no reason.' : reason,
          ),
          if (counterfactual != null && counterfactual!.note.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Callout(
              key: ValueKey('$prefix-counterfactual'),
              tone: CalloutTone.info,
              dense: true,
              title: counterfactual!.dependsOnDebate == true
                  ? 'The AI debate changed this answer'
                  : 'The rules on prices decided this, not the AI debate',
              text: counterfactual!.note,
            ),
          ],
        ],
      );
}
