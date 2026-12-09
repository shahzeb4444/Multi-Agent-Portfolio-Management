import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/sector_groups.dart';
import '../data/psx_sectors.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';

/// ---------------------------------------------------------------------------
/// The starter-portfolio preview (plan F1, D19, D20).
///
/// Shows what the debate service suggested, exactly as it said it: every
/// price with its date and source, lots and the lot size (and whether that
/// size is assumed), fees, the cash left and why, the risk band, the range of
/// simulated outcomes and the chance of a loss, why each pick is there, what
/// was not scored, swaps, and who wrote the explanation. The AI warning is at
/// the top and on the plan itself. The first answer is from code; Accept is
/// only offered once the job has finished, because the debates can still
/// swap picks out.
/// ---------------------------------------------------------------------------

class StarterPreview extends StatefulWidget {
  const StarterPreview({super.key, required this.onAccepted, required this.onNotNow});

  /// Called after the plan was written to the account.
  final VoidCallback onAccepted;

  /// "Not now": nothing is kept.
  final VoidCallback onNotNow;

  @override
  State<StarterPreview> createState() => _StarterPreviewState();
}

class _StarterPreviewState extends State<StarterPreview> {
  String _variant = 'main';
  bool _accepting = false;

  StarterPlan? _shown(StarterPlan main) => switch (_variant) {
        'safer' => main.safer,
        'riskier' => main.riskier,
        _ => main,
      };

  Future<void> _accept(StarterPlan plan) async {
    final app = AppScope.read(context);
    setState(() => _accepting = true);
    final ok = await app.acceptStarterPlan(plan, variant: _variant);
    if (!mounted) return;
    setState(() => _accepting = false);
    if (ok) widget.onAccepted();
  }

  void _changeRisk(RiskProfile risk) {
    final app = AppScope.read(context);
    final request = app.starterRequest;
    if (request == null || request.risk == risk) return;
    setState(() => _variant = 'main');
    app.clearStarter();
    app.requestStarter(request.withRisk(risk));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.palette;
    final reply = app.starterReply;
    final advice = app.starterAdvice;
    final request = app.starterRequest;
    final main = advice?.plan;
    final plan = main == null ? null : (_shown(main) ?? main);

    return Column(
      key: const ValueKey('starter-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Eyebrow('Suggested starter portfolio'),
              const SizedBox(height: 8),
              Text('A first plan for your amount', style: AppType.title(c.ink, size: 22)),
              const SizedBox(height: 6),
              Text(
                'Suggested by the debate service from dated PSX prices. Nothing is bought, and nothing is added to '
                'your account unless you press Accept.',
                style: AppType.body(c.inkFaint, size: 12.5, height: 1.5),
              ),
              const SizedBox(height: Insets.md),
              // The AI warning, always first (CLAUDE.md content rules).
              Callout(
                key: const ValueKey('starter-warning'),
                tone: CalloutTone.warn,
                title: 'AI suggestion, not financial advice',
                text: reply?.warning ??
                    'This is AI-generated and can be wrong. It is not financial advice. Some picks will lose money.',
              ),
              if (request != null) ...[
                const SizedBox(height: Insets.md),
                _RiskForPreview(request: request, onChanged: _changeRisk, busy: app.isStarterRunning),
              ],
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        _JobStatus(onRetry: request == null ? null : () => app.requestStarter(request)),
        if (plan != null && advice != null) ...[
          const SizedBox(height: Insets.md),
          if (main != null && (main.safer != null || main.riskier != null))
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: _VariantSwitch(
                value: _variant,
                hasSafer: main.safer != null,
                hasRiskier: main.riskier != null,
                onChanged: (v) => setState(() => _variant = v),
                notes: main.variantNotes,
              ),
            ),
          _PlanSummary(plan: plan, variant: _variant),
          const SizedBox(height: Insets.md),
          _PicksPanel(plan: plan, advice: advice),
          const SizedBox(height: Insets.md),
          _ChecksPanel(advice: advice, plan: plan, variant: _variant),
          const SizedBox(height: Insets.md),
          _AcceptBar(
            plan: plan,
            accepting: _accepting,
            onAccept: () => _accept(plan),
            onNotNow: widget.onNotNow,
          ),
        ] else if (!app.isStarterRunning) ...[
          const SizedBox(height: Insets.md),
          Row(
            children: [
              const Spacer(),
              AppButton(
                key: const ValueKey('starter-not-now'),
                label: 'Back',
                tone: ButtonTone.ghost,
                icon: Icons.arrow_back_rounded,
                onPressed: widget.onNotNow,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RiskForPreview extends StatelessWidget {
  const _RiskForPreview({required this.request, required this.onChanged, required this.busy});

  final StarterRequest request;
  final ValueChanged<RiskProfile> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Risk for this preview only', style: AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Segmented<RiskProfile>(
          key: const ValueKey('starter-risk'),
          value: request.risk,
          options: RiskProfile.values,
          labels: (r) => r.label,
          dense: true,
          onChanged: onChanged,
        ),
        const SizedBox(height: 6),
        Text(
          'Asks again at another risk level. Your saved risk profile does not change.'
          '${busy ? ' Changing it now stops the current request.' : ''}',
          style: AppType.body(c.inkFaint, size: 11.5, height: 1.4),
        ),
      ],
    );
  }
}

/// Running, stopped, failed or finished, with what to do next.
class _JobStatus extends StatelessWidget {
  const _JobStatus({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.palette;
    final job = app.starterJob;
    final advice = app.starterAdvice;
    final failure = app.starterFailure;
    final updated = app.starterUpdatedAt;

    if (app.isStarterRunning) {
      final fraction = job == null || job.total == 0 ? 0.0 : (job.step / job.total).clamp(0.0, 1.0);
      return Panel(
        key: const ValueKey('starter-running'),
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
                    advice == null ? 'Building the plan from prices…' : 'Checking the picks with debates…',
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
                style: AppType.body(c.inkMuted, size: 12, height: 1.4),
              ),
            ],
            if (advice != null) ...[
              const SizedBox(height: 8),
              Text(
                'Shown below: the plan from code. It is not final: a pick whose debate comes back down or contested is '
                'swapped out. Accept is offered when the checks finish.',
                style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                key: const ValueKey('starter-stop'),
                label: 'Stop waiting',
                tone: ButtonTone.ghost,
                dense: true,
                onPressed: app.stopStarter,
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
        key: const ValueKey('starter-failure'),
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
                if (advice != null) 'The plan below is the one from code, not final.',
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
                    key: const ValueKey('starter-check-again'),
                    label: 'Check again',
                    icon: Icons.refresh_rounded,
                    dense: true,
                    onPressed: app.resumeStarter,
                  )
                else if (onRetry != null && failure.kind != MizanFailureKind.notConfigured)
                  AppButton(
                    key: const ValueKey('starter-try-again'),
                    label: 'Try again',
                    icon: Icons.refresh_rounded,
                    dense: true,
                    onPressed: onRetry,
                  ),
              ],
            ),
          ],
        ),
      );
    }

    if (job == null || advice == null) return const SizedBox.shrink();

    return Panel(
      key: const ValueKey('starter-finished'),
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (job.isFailed)
            Callout(
              tone: CalloutTone.warn,
              title: 'The checks stopped before the end',
              text: [
                job.error ?? 'The job failed.',
                if (job.errorKind != null) '(${job.errorKind})',
                if (job.resetsAt != null) 'The model can be used again after ${job.resetsAt}.',
                if (advice.modelNote != null) advice.modelNote!,
                'The plan below keeps what was checked before it stopped.',
              ].join(' '),
            )
          else
            Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 16, color: c.positive),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    advice.isFinal ? 'Final plan: the checks have finished.' : 'Plan from code (no checks ran).',
                    style: AppType.body(c.ink, size: 13, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 6),
          Text(
            'Advice ${advice.adviceId.length > 8 ? advice.adviceId.substring(0, 8) : advice.adviceId} · prices as of '
            '${advice.asOf} · received ${updated == null ? '' : Dates.stamp(updated)}'
            '${app.starterReply?.reused == null ? '' : ' · reused: ${app.starterReply!.reused}'}',
            style: AppType.body(c.inkFaint, size: 11.5, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _VariantSwitch extends StatelessWidget {
  const _VariantSwitch({
    required this.value,
    required this.hasSafer,
    required this.hasRiskier,
    required this.onChanged,
    required this.notes,
  });

  final String value;
  final bool hasSafer, hasRiskier;
  final ValueChanged<String> onChanged;
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Compare', style: AppType.body(c.inkMuted, size: 12, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Segmented<String>(
            key: const ValueKey('starter-variant'),
            value: value,
            options: ['main', if (hasSafer) 'safer', if (hasRiskier) 'riskier'],
            labels: (v) => switch (v) { 'safer' => 'One step safer', 'riskier' => 'One step riskier', _ => 'Suggested' },
            dense: true,
            onChanged: onChanged,
          ),
          for (final n in notes) ...[
            const SizedBox(height: 6),
            Text(n, style: AppType.body(c.inkFaint, size: 11.5, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

String _pct(double fraction) => '${(fraction * 100).toStringAsFixed(1)}%';

class _PlanSummary extends StatelessWidget {
  const _PlanSummary({required this.plan, required this.variant});

  final StarterPlan plan;
  final String variant;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final risk = plan.risk;
    final out = plan.outcomes;
    final cash = plan.cash;
    final bandColor = switch (risk?.bandLabel) { 'fits' => c.positive, 'above' => c.negative, _ => c.caution };
    return Panel(
      key: ValueKey('starter-summary-$variant'),
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(riskLevelLabel(plan.riskLevel), style: AppType.title(c.ink, size: 18)),
              if (risk != null) Tag(risk.bandText, color: bandColor, icon: Icons.speed_rounded),
              Tag('As of ${plan.asOf}', color: c.lapis, icon: Icons.event_rounded),
            ],
          ),
          if (!plan.recommended) ...[
            const SizedBox(height: 10),
            Callout(
              tone: CalloutTone.warn,
              title: 'Not recommended',
              text: plan.notRecommendedReason ?? 'The service does not recommend this plan.',
            ),
          ],
          const SizedBox(height: 12),
          DetailRow(label: 'Amount', value: 'PKR ${Money.exact(plan.amountPkr)}'),
          DetailRow(label: 'Invested in ${plan.picks.length} stocks', value: 'PKR ${Money.exact(plan.investedPkr)}'),
          DetailRow(label: 'Estimated fees', value: 'PKR ${Money.exact(plan.totalFeesPkr)}'),
          DetailRow(label: 'Cash left', value: 'PKR ${Money.exact(plan.cashLeftPkr)}'),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              [
                'Reserve kept as cash: PKR ${Money.exact(cash.reservePkr)}',
                'left over from rounding to whole lots: PKR ${Money.exact(cash.lotRoundingPkr)}',
                if (cash.unallocatedByCapsPkr > 0)
                  'unallocated because of the per-stock caps: PKR ${Money.exact(cash.unallocatedByCapsPkr)}',
                if (cash.heldForVolatilityPkr > 0)
                  'held back to stay within your risk: PKR ${Money.exact(cash.heldForVolatilityPkr)}',
              ].join('; ') +
                  (cash.unallocatedNote == null ? '.' : '. ${cash.unallocatedNote}'),
              key: const ValueKey('starter-cash'),
              style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
            ),
          ),
          if (risk != null) ...[
            DetailRow(
              label: 'Ups and downs (yearly volatility)',
              value: risk.volatilityPct == null ? 'not computed' : '${risk.volatilityPct!.toStringAsFixed(2)}%',
            ),
            if (risk.worstDrawdownPct != null)
              DetailRow(label: 'Worst fall in the last year', value: '${risk.worstDrawdownPct!.toStringAsFixed(2)}%'),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                '${risk.bandText}: ${risk.bandReason}.'
                '${risk.volLow == null ? '' : ' Your band: volatility ${risk.volLow}–${risk.volHigh}%, '
                    'worst fall ${risk.drawdownLow}–${risk.drawdownHigh}%'
                    '${risk.bandNote.isEmpty ? '' : ' (${risk.bandNote})'}.'}'
                ' Computed ${risk.firstDate} to ${risk.lastDate} from ${risk.source}.',
                key: const ValueKey('starter-band'),
                style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
              ),
            ),
          ],
          if (out != null && out.p10Pct != null && out.p90Pct != null) ...[
            DetailRow(
              label: 'Range (8 in 10 simulated paths)',
              value: '${Money.pct(out.p10Pct!)} to ${Money.pct(out.p90Pct!)}',
            ),
            if (out.shareLoss != null)
              DetailRow(label: 'Chance of ending with a loss', value: _pct(out.shareLoss!)),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                'From past prices, not a forecast: ${out.note.isEmpty ? 'a resampling of history' : out.note}. '
                '${out.daysSimulated == null ? '' : '${out.daysSimulated} trading days simulated, '}'
                'history ${out.firstDate} to ${out.lastDate}, ${out.source}.',
                key: const ValueKey('starter-range'),
                style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
              ),
            ),
          ],
          if (plan.weightsMethod.isNotEmpty)
            DetailRow(label: 'How the weights were set', value: plan.weightsMethod),
          for (final note in [?plan.bandSwapNote, ?plan.volRetryNote, ...plan.notes]) ...[
            const SizedBox(height: 6),
            Text(note, style: AppType.body(c.inkMuted, size: 12, height: 1.45)),
          ],
          const SizedBox(height: 10),
          Text(plan.somePicksWillLose, style: AppType.body(c.caution, size: 12, height: 1.45, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _PicksPanel extends StatelessWidget {
  const _PicksPanel({required this.plan, required this.advice});

  final StarterPlan plan;
  final StarterAdvice advice;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // By sector (D29), from the plan's own values; nothing is added to the plan.
    final groups = groupBySector<StarterPick>(plan.picks, tickerOf: (p) => p.ticker, valueOf: (p) => p.valuePkr);
    final sectorNote = sectorConcentrationNote(groups, what: 'the stocks in this plan');
    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('The picks'),
          const SizedBox(height: 8),
          if (plan.picks.isEmpty)
            Text('No stocks in this plan: the whole amount stays in cash.',
                style: AppType.body(c.inkMuted, size: 12.5, height: 1.5)),
          if (sectorNote != null) ...[
            Text(sectorNote,
                key: const ValueKey('starter-sector-note'),
                style: AppType.body(c.inkMuted, size: 12, height: 1.45)),
            const SizedBox(height: 8),
          ],
          for (final (gi, g) in groups.indexed) ...[
            if (gi > 0) Divider(height: 26, color: c.hairline),
            Wrap(
              key: ValueKey('starter-sector-${g.sector}'),
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(g.sector, style: AppType.title(c.ink, size: 14)),
                Tag('PKR ${Money.exact(g.value)}', color: c.lapis, dense: true),
                Tag('${(g.share * 100).toStringAsFixed(1)}% of the picks', color: c.brass, dense: true),
              ],
            ),
            const SizedBox(height: 8),
            for (final (i, p) in g.items.indexed) ...[
              if (i > 0) Divider(height: 22, color: c.hairline),
              _PickRow(pick: p, debate: advice.debateFor(p.ticker)),
            ],
          ],
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.pick, required this.debate});

  final StarterPick pick;
  final AdviceDebate? debate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final p = pick;
    final d = p.debate;
    return Column(
      key: ValueKey('starter-pick-${p.ticker}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(p.ticker, style: AppType.title(c.ink, size: 16)),
            Text(p.name, style: AppType.body(c.inkMuted, size: 12)),
            Tag(sectorOf(p.ticker), color: c.inkMuted, dense: true),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Tag('${_pct(p.weight)} of the amount', color: c.jade, dense: true),
            if (p.lotSizeAssumed) Tag('Lot size assumed', color: c.caution, dense: true),
            if (p.debated)
              Tag(
                'Debated: ${d?.direction ?? '?'}${d?.composite == null ? '' : ', faithfulness ${d!.composite!.toStringAsFixed(2)}'}',
                color: c.lapis,
                dense: true,
              )
            else
              Tag('Not yet debated', color: c.caution, dense: true),
            Tag('Evidence: ${p.evidenceDepth.replaceAll('_', ' ')}', color: c.brass, dense: true),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${p.lots} lot${p.lots == 1 ? '' : 's'} × ${p.lotSize} share${p.lotSize == 1 ? '' : 's'} = ${p.quantity} shares '
          'at PKR ${Money.exact(p.pricePkr)}, the close of ${p.priceDate} (${p.priceSource}).',
          style: AppType.body(c.ink, size: 12.5, height: 1.45),
        ),
        const SizedBox(height: 4),
        Text(
          'Value PKR ${Money.exact(p.valuePkr)} + fees PKR ${Money.exact(p.fees.totalPkr)} = '
          'cost PKR ${Money.exact(p.costPkr)}.${p.fees.note.isEmpty ? '' : ' ${p.fees.note}'}',
          style: AppType.body(c.inkMuted, size: 11.5, height: 1.45),
        ),
        if (p.why.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('Why: ${p.why}', style: AppType.body(c.inkMuted, size: 11.5, height: 1.45)),
        ],
        if (p.scorecardId != null || debate?.runId != null) ...[
          const SizedBox(height: 4),
          Text(
            [
              if (p.scorecardId != null) 'Scorecard ${p.scorecardId}',
              if (debate?.runId != null) 'debate ${debate!.runId}',
              if (debate != null && !p.debated && debate!.reason.isNotEmpty) debate!.reason,
            ].join(' · '),
            style: AppType.mono(c.inkFaint, size: 10.5),
          ),
        ],
      ],
    );
  }
}

class _ChecksPanel extends StatelessWidget {
  const _ChecksPanel({required this.advice, required this.plan, required this.variant});

  final StarterAdvice advice;
  final StarterPlan plan;
  final String variant;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ex = advice.explanationDetail;
    final fromModel = advice.explanationSource == 'model';
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Text(t, style: AppType.body(c.ink, size: 13, weight: FontWeight.w700)),
        );
    Widget line(String t, {Key? key}) => Padding(
          key: key,
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(t, style: AppType.body(c.inkMuted, size: 12, height: 1.45)),
        );
    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('How it was checked'),
          if (advice.explanation != null) ...[
            heading('Explanation'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Tag(
                  fromModel ? 'Written by the model, checked by code' : 'Template text',
                  key: const ValueKey('starter-explanation-source'),
                  color: fromModel ? c.lapis : c.brass,
                  dense: true,
                ),
                if (ex.provider.isNotEmpty) Tag('${ex.provider} · ${ex.model}', color: c.inkFaint, dense: true),
              ],
            ),
            const SizedBox(height: 6),
            Text(advice.explanation!, style: AppType.body(c.ink, size: 12.5, height: 1.5)),
            if (ex.note.isNotEmpty) line(ex.note),
            if (!fromModel)
              for (final p in ex.modelProblems) line('Model text refused: $p'),
            if (ex.modelError != null) line('Model error: ${ex.modelError}'),
            if (variant != 'main')
              line('The explanation is about the suggested plan, not the $variant variant shown.'),
          ],
          if (advice.swaps.isNotEmpty || advice.leftPlan.isNotEmpty) heading('Changed by the debates'),
          for (final s in advice.swaps)
            line('${s.ticker} swapped${s.replacedBy == null ? ' out' : ' for ${s.replacedBy}'}: ${s.reason}',
                key: ValueKey('starter-swap-${s.ticker}')),
          for (final t in advice.leftPlan) line('${t.ticker} left the plan: ${t.reason}'),
          if (advice.notDebatedPicks.isNotEmpty) heading('Not debated yet'),
          for (final t in advice.notDebatedPicks) line('${t.ticker}: ${t.reason}'),
          if (advice.debateNote.isNotEmpty) line(advice.debateNote),
          if (plan.notScored.isNotEmpty) heading('Not scored'),
          for (final n in plan.notScored) line('${n.family}: ${n.reason}', key: ValueKey('starter-not-scored-${n.family}')),
          if (plan.scoredNotDebated.isNotEmpty)
            line('Scored but not debatable, so not picked: '
                '${plan.scoredNotDebated.map((s) => s.ticker).join(', ')}.'),
          if (plan.tranches.isNotEmpty) heading('A suggestion: buy in steps'),
          for (final t in plan.tranches)
            line('${t.label}: ${t.items} stock${t.items == 1 ? '' : 's'}'
                '${t.costPkr == null ? '' : ', PKR ${Money.exact(t.costPkr!)} with fees'}'
                '${t.note.isEmpty ? '' : '. ${t.note}'}'),
          if (plan.assumptions.isNotEmpty) heading('Assumptions'),
          for (final a in plan.assumptions) line(a),
          const SizedBox(height: 10),
          Callout(tone: CalloutTone.warn, dense: true, text: '${plan.aiWarning} ${plan.somePicksWillLose}'),
        ],
      ),
    );
  }
}

class _AcceptBar extends StatelessWidget {
  const _AcceptBar({required this.plan, required this.accepting, required this.onAccept, required this.onNotNow});

  final StarterPlan plan;
  final bool accepting;
  final VoidCallback onAccept;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.palette;
    final problem = app.starterAcceptProblem(plan);
    final saveError = app.saveError;
    return Panel(
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            problem ??
                'Accept adds ${plan.picks.length} stocks to your account at these dated prices, marked "Not bought '
                'yet". Edit each holding with your real fills once you buy.',
            key: const ValueKey('starter-accept-note'),
            style: AppType.body(problem == null ? c.inkMuted : c.caution, size: 12, height: 1.45),
          ),
          if (saveError != null) ...[
            const SizedBox(height: 8),
            Callout(key: const ValueKey('starter-save-error'), tone: CalloutTone.danger, title: 'Not saved', text: saveError),
          ],
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                key: const ValueKey('starter-not-now'),
                label: 'Not now',
                tone: ButtonTone.ghost,
                onPressed: accepting ? null : onNotNow,
              ),
              AppButton(
                key: const ValueKey('starter-accept'),
                label: accepting ? 'Adding…' : 'Accept',
                tone: ButtonTone.primary,
                icon: Icons.check_rounded,
                onPressed: problem == null && !accepting ? onAccept : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
