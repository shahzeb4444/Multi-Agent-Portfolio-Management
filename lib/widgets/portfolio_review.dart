import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'advice_cards.dart';
import 'common_widgets.dart';

/// ---------------------------------------------------------------------------
/// Q3, the portfolio review (plan F2, D23-D28): three candidate portfolios
/// (minimal change, balanced, goal-focused) built by code under a turnover
/// limit, with the trades the debates did not get to marked "not yet fully
/// checked" and left out. "Check these too" debates them; "Apply" writes the
/// recommended portfolio's trades as holding changes.
///
/// Shown on the Agents page, live mode only. Nothing here talks to the
/// network; everything goes through AppState.
/// ---------------------------------------------------------------------------

class PortfolioReviewSection extends StatefulWidget {
  const PortfolioReviewSection({super.key});

  @override
  State<PortfolioReviewSection> createState() => _PortfolioReviewSectionState();
}

class _PortfolioReviewSectionState extends State<PortfolioReviewSection> {
  final _form = GlobalKey<FormState>();
  final _cash = TextEditingController();
  RiskProfile _risk = RiskProfile.balanced;
  InvestGoal? _goal;
  InvestHorizon? _horizon;
  final Map<String, String> _answers = {};
  bool _started = false;
  bool _applying = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final app = AppScope.read(context);
    _risk = app.riskProfile ?? RiskProfile.balanced;
    _goal = app.investor.goal;
    _horizon = app.investor.horizon;
  }

  @override
  void dispose() {
    _cash.dispose();
    super.dispose();
  }

  void _submit() {
    final app = AppScope.read(context);
    if (app.isPortfolioReviewRunning) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    _answers.clear();
    app.requestPortfolioReview(PortfolioAdviceRequest(
      holdings: app.advisorHoldings.request,
      newCashPkr: parseAmount(_cash.text) ?? 0,
      riskLevel: starterRiskName(_risk),
      goal: _goal?.id,
      horizon: _horizon?.id,
      backend: app.modelBackend.id,
    ));
  }

  void _answer() {
    final app = AppScope.read(context);
    final request = app.portfolioReviewRequest;
    if (request == null) return;
    app.requestPortfolioReview(request.withAnswers(Map.of(_answers)));
  }

  Future<void> _apply(PortfolioCandidate c) async {
    setState(() => _applying = true);
    await AppScope.read(context).applyPortfolioCandidate(c);
    if (mounted) setState(() => _applying = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compact = Breakpoints.isCompact(context);
    final reply = app.portfolioReviewReply;
    final advice = app.portfolioReview;
    final running = app.isPortfolioReviewRunning;
    final intake = app.portfolioIntake;

    return Column(
      key: const ValueKey('portfolio-review'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Eyebrow('Advisor · your portfolio')),
                const SizedBox(height: 10),
                Text('Review my portfolio', textAlign: TextAlign.center, style: AppType.title(c.ink, size: compact ? 20 : 24)),
                const SizedBox(height: 8),
                Text(
                  'Three portfolios built by code from dated prices: minimal change, balanced and goal-focused. Trades '
                  'are checked by debates; a trade not yet checked is marked and left out.',
                  textAlign: TextAlign.center,
                  style: AppType.body(c.inkMuted, size: 13.5, height: 1.5),
                ),
                const SizedBox(height: Insets.md),
                Panel(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdvisorQuestionControls(
                          prefix: 'review',
                          risk: _risk,
                          onRisk: (r) => setState(() => _risk = r),
                          goal: _goal,
                          onGoal: (g) => setState(() => _goal = g),
                          goalHelp: _goal == null ? 'Not set: the service will ask.' : 'From your profile; change it for this review.',
                          horizon: _horizon,
                          onHorizon: (h) => setState(() => _horizon = h),
                          horizonHelp: _horizon == null ? 'Not set: the service will ask.' : null,
                          newCash: _cash,
                        ),
                        const SizedBox(height: Insets.sm),
                        AdvisorHoldingsNote(holdings: app.advisorHoldings, prefix: 'review'),
                        const SizedBox(height: Insets.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const ValueKey('review-submit'),
                              label: running ? 'Working…' : 'Review my portfolio',
                              tone: ButtonTone.primary,
                              icon: Icons.donut_large_rounded,
                              onPressed: running || _applying ? null : _submit,
                            ),
                            if (reply != null || app.portfolioReviewFailure != null)
                              AppButton(
                                key: const ValueKey('review-clear'),
                                label: 'Clear',
                                tone: ButtonTone.ghost,
                                dense: true,
                                onPressed: running || _applying ? null : app.clearPortfolioReview,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (app.portfolioReviewStatus != AdviceStatus.idle) ...[
          const SizedBox(height: Insets.md),
          if (reply != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: Callout(
                key: const ValueKey('review-warning'),
                tone: CalloutTone.warn,
                title: 'AI suggestion, not financial advice',
                text: reply.warning,
              ),
            ),
          if (intake != null)
            _Intake(
              questions: intake,
              answers: _answers,
              onPick: (field, v) => setState(() => _answers[field] = v),
              onContinue: intake.every((q) => _answers.containsKey(q.field)) && !running ? _answer : null,
            )
          else
            AdviceJobStatus(
              prefix: 'review',
              running: running,
              job: app.portfolioReviewJob,
              failure: app.portfolioReviewFailure,
              hasAdvice: advice != null,
              isFinal: advice?.isFinal ?? false,
              onStop: app.stopPortfolioReview,
              onResume: app.resumePortfolioReview,
              onRetry: app.portfolioReviewRequest == null
                  ? null
                  : () => app.requestPortfolioReview(app.portfolioReviewRequest!),
              adviceId: advice?.adviceId,
              asOf: advice?.plan.asOf,
              updatedAt: app.portfolioReviewUpdatedAt,
              modelNote: advice?.modelNote,
              extra: advice == null || advice.notYetChecked.isEmpty || running
                  ? null
                  : _CheckMore(advice: advice, enabled: app.canCheckMoreTrades && !_applying, onCheck: app.checkMoreTrades),
            ),
          if (advice != null && intake == null) ...[
            const SizedBox(height: Insets.md),
            PortfolioReviewView(
              advice: advice,
              newCash: app.portfolioReviewRequest?.newCashPkr ?? 0,
              applying: _applying,
              onApply: _apply,
            ),
          ],
        ],
      ],
    );
  }
}

class _Intake extends StatelessWidget {
  const _Intake({required this.questions, required this.answers, required this.onPick, required this.onContinue});

  final List<IntakeQuestion> questions;
  final Map<String, String> answers;
  final void Function(String field, String value) onPick;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      key: const ValueKey('review-intake'),
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('A few answers first'),
          const SizedBox(height: 6),
          Text('The service needs these before it can review your portfolio.',
              style: AppType.body(c.inkMuted, size: 12.5, height: 1.45)),
          for (final q in questions) ...[
            const SizedBox(height: Insets.md),
            Text(q.text, style: AppType.body(c.ink, size: 13, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in q.options)
                  AppButton(
                    key: ValueKey('intake-${q.field}-$o'),
                    label: _optionLabel(q.field, o),
                    dense: true,
                    tone: answers[q.field] == o ? ButtonTone.primary : ButtonTone.secondary,
                    icon: answers[q.field] == o ? Icons.check_rounded : null,
                    onPressed: () => onPick(q.field, o),
                  ),
              ],
            ),
            if (q.note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(q.note, style: AppType.body(c.inkFaint, size: 11.5, height: 1.4)),
            ],
          ],
          const SizedBox(height: Insets.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              key: const ValueKey('intake-continue'),
              label: 'Continue',
              tone: ButtonTone.primary,
              icon: Icons.arrow_forward_rounded,
              onPressed: onContinue,
            ),
          ),
        ],
      ),
    );
  }

  static String _optionLabel(String field, String o) => switch (field) {
        'goal' => InvestGoal.fromId(o)?.label ?? (o.isEmpty ? o : '${o[0].toUpperCase()}${o.substring(1)}'),
        'horizon' => InvestHorizon.fromId(o)?.label ?? o,
        _ => o,
      };
}

class _CheckMore extends StatelessWidget {
  const _CheckMore({required this.advice, required this.enabled, required this.onCheck});

  final PortfolioAdvice advice;
  final bool enabled;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Not yet fully checked: ${advice.notYetChecked.join(', ')}. '
          '${advice.k == null ? '' : 'This review ran at most ${advice.k} new debates. '}'
          'Their trades are left out of the portfolios below until they pass.',
          key: const ValueKey('review-not-checked'),
          style: AppType.body(c.inkMuted, size: 12, height: 1.45),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton(
            key: const ValueKey('review-check-more'),
            label: 'Check these too',
            icon: Icons.fact_check_outlined,
            dense: true,
            onPressed: enabled ? onCheck : null,
          ),
        ),
      ],
    );
  }
}

/// The review: the diagnosis, the recommendation (or why none), the three
/// candidates, the explanation and how it was worked out.
class PortfolioReviewView extends StatelessWidget {
  const PortfolioReviewView({super.key, required this.advice, required this.newCash, required this.applying, required this.onApply});

  final PortfolioAdvice advice;
  final double newCash;
  final bool applying;
  final ValueChanged<PortfolioCandidate> onApply;

  StockFaith? _faith(String ticker) {
    final fromJob = StockFaith.of(advice.debateFor(ticker));
    if (fromJob != null) return fromJob;
    for (final h in advice.plan.holdings) {
      if (h.ticker == ticker) return StockFaith.ofView(h.debate);
    }
    for (final cand in advice.plan.candidates) {
      for (final d in cand.destinations) {
        if (d.ticker == ticker) return StockFaith.ofView(d.debate);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final plan = advice.plan;
    final d = plan.diagnosis;
    final small = AppType.body(c.inkFaint, size: 11.5, height: 1.45);
    return Column(
      key: const ValueKey('review-view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Your portfolio now', style: AppType.title(c.ink, size: 18)),
                  Tag(advice.isFinal ? 'Final' : 'From code, not final', key: const ValueKey('review-stage'),
                      color: advice.isFinal ? c.positive : c.caution),
                  Tag('As of ${plan.asOf}', color: c.lapis, icon: Icons.event_rounded),
                  Tag('${riskLevelLabel(plan.riskLevel)} risk', color: c.inkMuted),
                  if (d?.risk != null && d!.risk!.bandText.isNotEmpty) Tag(d.risk!.bandText, color: c.caution),
                ],
              ),
              const SizedBox(height: 10),
              if (plan.equityPkr != null)
                DetailRow(label: 'Counted (stocks + cash + new cash)', value: 'PKR ${Money.exact(plan.equityPkr!)}'),
              if (d?.risk?.volatilityPct != null)
                DetailRow(label: 'Ups and downs (yearly volatility)', value: '${d!.risk!.volatilityPct!.toStringAsFixed(2)}%'),
              if (d?.risk != null) Text('${d!.risk!.bandText}: ${d.risk!.bandReason}.', style: small),
              for (final b in d?.breaches ?? const <String>[])
                Text(b, key: const ValueKey('review-breach'), style: AppType.body(c.negative, size: 12, height: 1.4)),
              const SizedBox(height: 6),
              for (final h in plan.holdings)
                Text(
                  '${h.ticker}: ${h.shares ?? h.lots ?? '?'} shares, PKR ${Money.exact(h.valuePkr ?? 0)}'
                  '${h.weight == null ? '' : ' (${fractionPct(h.weight!)})'}, close of ${h.priceDate}'
                  '${h.stale ? ' (stale)' : ''}${h.flags.isEmpty ? '' : '; ${h.flags.join(', ')}'}'
                  '${h.needsAttention ? '; needs attention' : ''}',
                  style: AppType.body(h.needsAttention ? c.ink : c.inkMuted, size: 12, height: 1.45),
                ),
              if (plan.holdings.isNotEmpty) Text('Prices: ${plan.priceSource}.', style: small),
              if (d != null && d.proxyNote.isNotEmpty) Text('Groups are a ${d.proxyNote}.', style: small),
              const SizedBox(height: 8),
              Text(advice.aiWarning, style: AppType.body(c.caution, size: 12, height: 1.45, weight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        AdviceRecommendation(
          prefix: 'review',
          recommended: plan.recommended,
          reason: plan.recommendationReason,
          counterfactual: plan.counterfactual,
        ),
        if (app.appliedPortfolioCandidate != null) ...[
          const SizedBox(height: Insets.sm),
          const Callout(
            key: ValueKey('review-applied'),
            tone: CalloutTone.good,
            title: 'Applied to your holdings',
            text: 'Each trade changed a holding at its dated close, with an activity entry. Nothing was traded: edit the '
                'holdings with your real fills. Your cash holdings were not changed.',
          ),
        ],
        for (final cand in plan.candidates) ...[
          const SizedBox(height: Insets.md),
          AdviceChoiceCard(
            choice: cand,
            faith: _faith,
            ruleTexts: ruleDescriptions(plan.trace, plan.ruleTexts),
            notes: [
              if (cand.pendingTrades.isNotEmpty)
                Callout(
                  key: ValueKey('choice-${cand.id}-pending'),
                  tone: CalloutTone.info,
                  dense: true,
                  title: 'Not yet fully checked (left out of this portfolio)',
                  text: cand.pendingTrades
                      .map((p) => '${p.side == 'buy' ? 'Buy' : 'Sell'} ${p.shares ?? p.lots ?? '?'} ${p.ticker}'
                          '${p.valuePkr == null ? '' : ', PKR ${Money.exact(p.valuePkr!)}'}'
                          '${p.shareOfEquity == null ? '' : ' (${fractionPct(p.shareOfEquity!)} of the portfolio)'}')
                      .join('; '),
                ),
              if (newCash > 0 && cand.atTurnoverLimit)
                Callout(
                  key: ValueKey('choice-${cand.id}-topup'),
                  tone: CalloutTone.info,
                  dense: true,
                  title: 'Invested over more than one review',
                  text: 'Your new cash of PKR ${Money.exact(newCash)} is more than one review can invest: the turnover limit '
                      '(${cand.turnoverLimitPct?.toStringAsFixed(0) ?? '?'}% of the portfolio\'s value, buys and sales together) '
                      'caps this one. PKR ${Money.exact(cand.cashAfterPkr ?? 0)} stays in cash; a later review can invest more.',
                ),
              for (final b in cand.breachesLeft) Text(b, style: AppType.body(c.caution, size: 12, height: 1.4)),
              if (cand.notRecommendedReason != null)
                Text(cand.notRecommendedReason!, style: AppType.body(c.inkMuted, size: 12, height: 1.4)),
            ],
            footer: cand.recommended ? _ApplyBar(candidate: cand, applying: applying, onApply: onApply) : null,
          ),
        ],
        const SizedBox(height: Insets.md),
        AdviceExplanation(
          prefix: 'review',
          text: advice.explanation,
          source: advice.explanationSource,
          detail: advice.explanationDetail,
        ),
        const SizedBox(height: Insets.md),
        AdviceFootnotes(
          debateNote: advice.debateNote,
          notScored: plan.notScored,
          assumptions: plan.assumptions,
          notes: [...plan.notes, ...plan.warnings.where((w) => w != advice.aiWarning)],
          somePicksWillLose: advice.somePicksWillLose,
          riskLevel: plan.riskLevel,
          goal: plan.goal,
        ),
      ],
    );
  }
}

class _ApplyBar extends StatelessWidget {
  const _ApplyBar({required this.candidate, required this.applying, required this.onApply});

  final PortfolioCandidate candidate;
  final bool applying;
  final ValueChanged<PortfolioCandidate> onApply;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final problem = app.portfolioApplyProblem(candidate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Hairline(),
        const SizedBox(height: Insets.sm),
        Text(
          problem ??
              'Apply writes these ${candidate.trades.length} trade${candidate.trades.length == 1 ? '' : 's'} to your '
                  'holdings at the dated closes above, with an activity entry each. Nothing is traded, and your cash '
                  'holdings are not changed.',
          key: const ValueKey('review-apply-note'),
          style: AppType.body(problem == null ? c.inkMuted : c.caution, size: 12, height: 1.45),
        ),
        const SizedBox(height: Insets.sm),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton(
            key: const ValueKey('review-apply'),
            label: applying ? 'Applying…' : 'Apply to my holdings',
            tone: ButtonTone.primary,
            icon: Icons.playlist_add_check_rounded,
            onPressed: problem == null && !applying ? () => onApply(candidate) : null,
          ),
        ),
      ],
    );
  }
}
