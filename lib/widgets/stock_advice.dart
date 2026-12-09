import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'advice_cards.dart';
import 'common_widgets.dart';
import 'entry_form.dart';

/// ---------------------------------------------------------------------------
/// Q2, advice on one stock (plan F2, D23-D25): hold, sell, split or add, each
/// option built by code from dated prices, then checked by debates.
///
/// Shown on the Agents page under the Analysis bar, live mode only. The code
/// answer comes at once; while the debates run it says "full check running";
/// the final answer replaces it. Every option shows its trades, fees, new
/// weights, band, range, chance of a loss, the faithfulness of each stock
/// involved, the trace and the AI warning. Nothing here talks to the network.
/// ---------------------------------------------------------------------------

class StockAdviceSection extends StatefulWidget {
  const StockAdviceSection({super.key});

  @override
  State<StockAdviceSection> createState() => _StockAdviceSectionState();
}

class _StockAdviceSectionState extends State<StockAdviceSection> {
  final _form = GlobalKey<FormState>();
  final _ticker = TextEditingController();
  final _cash = TextEditingController();
  RiskProfile _risk = RiskProfile.balanced;
  InvestGoal? _goal;
  InvestHorizon _horizon = InvestHorizon.oneToThree;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final app = AppScope.read(context);
    final last = app.stockAdviceRequest;
    _risk = last?.risk ?? app.riskProfile ?? RiskProfile.balanced;
    _goal = last == null ? app.investor.goal : InvestGoal.fromId(last.goal);
    _horizon = last?.horizon ?? app.investor.horizon ?? InvestHorizon.oneToThree;
    _ticker.text = last?.ticker ?? '';
    if (last != null && last.newCashPkr > 0) _cash.text = Money.group(last.newCashPkr);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cash.dispose();
    super.dispose();
  }

  StockAdviceRequest _request(AppState app) => StockAdviceRequest(
        ticker: _ticker.text.trim().toUpperCase(),
        risk: _risk,
        goal: _goal?.id ?? '',
        horizon: _horizon,
        holdings: app.advisorHoldings.request,
        newCashPkr: parseAmount(_cash.text) ?? 0,
        backend: app.modelBackend.id,
      );

  void _submit() {
    final app = AppScope.read(context);
    if (app.isStockAdviceRunning) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    app.requestStockAdvice(_request(app));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compact = Breakpoints.isCompact(context);
    final mine = [for (final (_, s) in app.advisorHoldings.sent) s.ticker];
    final others = [for (final t in app.agentTickers) if (!mine.contains(t.symbol)) t.symbol];
    final reply = app.stockAdviceReply;
    final advice = app.stockAdvice;
    final running = app.isStockAdviceRunning;

    return Column(
      key: const ValueKey('stock-advice'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Eyebrow('Advisor · one stock')),
                const SizedBox(height: 10),
                Text('Advice on one stock', textAlign: TextAlign.center, style: AppType.title(c.ink, size: compact ? 20 : 24)),
                const SizedBox(height: 8),
                Text(
                  'Keep, trim, sell or add: every option is built by code from dated prices, with fees, and checked '
                  'by debates. All options are shown, with the one the rules recommend marked.',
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
                        EntryField(
                          key: const ValueKey('stock-ticker'),
                          controller: _ticker,
                          label: 'Stock (PSX ticker)',
                          hint: mine.isEmpty ? 'e.g. OGDC' : 'e.g. ${mine.first}',
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Pick or type a ticker.' : validateTicker(v),
                          suffix: PopupMenuButton<String>(
                            key: const ValueKey('stock-ticker-menu'),
                            tooltip: 'Pick a ticker',
                            enabled: mine.isNotEmpty || others.isNotEmpty,
                            icon: Icon(Icons.arrow_drop_down_rounded, size: 20, color: c.inkFaint),
                            color: c.surfaceRaised,
                            onSelected: (t) => _ticker.text = t,
                            itemBuilder: (_) => [
                              for (final t in mine)
                                PopupMenuItem(value: t, child: Text('$t (yours)', style: AppType.body(c.ink, size: 12.5))),
                              for (final t in others)
                                PopupMenuItem(value: t, child: Text(t, style: AppType.body(c.ink, size: 12.5))),
                            ],
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        AdvisorQuestionControls(
                          prefix: 'stock',
                          risk: _risk,
                          onRisk: (r) => setState(() => _risk = r),
                          goal: _goal,
                          onGoal: (g) => setState(() => _goal = g),
                          goalHelp: _goal == null ? 'Pick one: the options are ranked by how well they fit it.' : null,
                          horizon: _horizon,
                          onHorizon: (h) => setState(() => _horizon = h),
                          newCash: _cash,
                        ),
                        const SizedBox(height: Insets.sm),
                        AdvisorHoldingsNote(holdings: app.advisorHoldings, prefix: 'stock'),
                        const SizedBox(height: Insets.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const ValueKey('stock-submit'),
                              label: running ? 'Working…' : 'Get advice',
                              tone: ButtonTone.primary,
                              icon: Icons.tips_and_updates_outlined,
                              onPressed: running ? null : _submit,
                            ),
                            if (reply != null || app.stockAdviceFailure != null)
                              AppButton(
                                key: const ValueKey('stock-clear'),
                                label: 'Clear',
                                tone: ButtonTone.ghost,
                                dense: true,
                                onPressed: running ? null : app.clearStockAdvice,
                              ),
                            Text(
                              'New debates run on ${app.modelBackend.label} models. The first answer takes seconds; '
                              'the full check can take minutes.',
                              style: AppType.body(c.inkFaint, size: 11.5),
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
        if (app.stockAdviceStatus != AdviceStatus.idle) ...[
          const SizedBox(height: Insets.md),
          if (reply != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: Callout(
                key: const ValueKey('stock-warning'),
                tone: CalloutTone.warn,
                title: 'AI suggestion, not financial advice',
                text: reply.warning,
              ),
            ),
          AdviceJobStatus(
            prefix: 'stock',
            running: running,
            job: app.stockAdviceJob,
            failure: app.stockAdviceFailure,
            hasAdvice: advice != null,
            isFinal: advice?.isFinal ?? false,
            onStop: app.stopStockAdvice,
            onResume: app.resumeStockAdvice,
            onRetry: app.stockAdviceRequest == null ? null : () => app.requestStockAdvice(app.stockAdviceRequest!),
            adviceId: advice?.adviceId,
            asOf: advice?.plan.asOf,
            updatedAt: app.stockAdviceUpdatedAt,
            modelNote: advice?.modelNote,
          ),
          if (advice != null) ...[
            const SizedBox(height: Insets.md),
            StockAdviceView(advice: advice),
          ],
        ],
      ],
    );
  }
}

/// The answer: the position, the recommendation (or why none), every option,
/// the explanation and how it was worked out.
class StockAdviceView extends StatelessWidget {
  const StockAdviceView({super.key, required this.advice});

  final StockAdvice advice;

  StockFaith? _faith(String ticker) {
    final fromJob = StockFaith.of(advice.debateFor(ticker));
    if (fromJob != null) return fromJob;
    final plan = advice.plan;
    if (ticker == plan.ticker) return StockFaith.ofView(plan.debate);
    for (final c in plan.candidates) {
      if (c.ticker == ticker) return StockFaith.ofView(c.debate);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final plan = advice.plan;
    final p = plan.position;
    final small = AppType.body(c.inkFaint, size: 11.5, height: 1.45);
    return Column(
      key: const ValueKey('stock-advice-view'),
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
                  Text(plan.ticker, style: AppType.title(c.ink, size: 20)),
                  if (p != null && p.name.isNotEmpty) Text(p.name, style: AppType.body(c.inkMuted, size: 12.5)),
                  Tag(advice.isFinal ? 'Final' : 'From code, not final', key: const ValueKey('stock-stage'),
                      color: advice.isFinal ? c.positive : c.caution),
                  Tag('As of ${plan.asOf}', color: c.lapis, icon: Icons.event_rounded),
                  Tag('${riskLevelLabel(plan.riskLevel)} risk', color: c.inkMuted),
                ],
              ),
              const SizedBox(height: 10),
              if (p != null) ...[
                if (!p.held)
                  Text('You do not hold ${p.ticker}.', key: const ValueKey('stock-not-held'), style: AppType.body(c.ink, size: 12.5))
                else ...[
                  if (p.valuePkr != null)
                    DetailRow(
                      label: 'Your position',
                      value: '${p.lots ?? '?'} shares, PKR ${Money.exact(p.valuePkr!)}'
                          '${p.weight == null ? '' : ' (${fractionPct(p.weight!)} of the portfolio)'}',
                    ),
                  if (p.cap != null)
                    DetailRow(
                      label: 'Weight cap at this risk',
                      value: '${fractionPct(p.cap!)}${p.overCap == true ? ', over the cap' : ''}',
                      valueColor: p.overCap == true ? c.negative : null,
                    ),
                  if (p.unrealisedPct != null)
                    DetailRow(label: 'Gain or loss vs your average cost', value: Money.pct(p.unrealisedPct!)),
                ],
                if (p.pricePkr != null)
                  Text('Price PKR ${Money.exact(p.pricePkr!)}, the close of ${p.priceDate}, ${p.priceSource}.', style: small),
                for (final b in p.breaches) Text(b, style: AppType.body(c.negative, size: 12, height: 1.4)),
              ],
              if (plan.debateRowText.isNotEmpty || plan.debateReason.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'The debate: ${plan.debateRowText.isEmpty ? plan.debateRow : plan.debateRowText}'
                  '${plan.debateReason.isEmpty ? '' : ' (${plan.debateReason})'}.',
                  key: const ValueKey('stock-debate-row'),
                  style: AppType.body(c.inkMuted, size: 12, height: 1.45),
                ),
              ],
              if (plan.equityPkr != null)
                Text(
                  'Portfolio counted: PKR ${Money.exact(plan.equityPkr!)} (new cash PKR ${Money.exact(plan.newCashPkr ?? 0)}).',
                  style: small,
                ),
              const SizedBox(height: 8),
              Text(advice.aiWarning, style: AppType.body(c.caution, size: 12, height: 1.45, weight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        AdviceRecommendation(
          prefix: 'stock',
          recommended: plan.recommended,
          reason: plan.recommendationReason,
          counterfactual: plan.counterfactual,
        ),
        if (advice.recommendationChanged == true && advice.codeRecommended != null) ...[
          const SizedBox(height: Insets.sm),
          Text(
            'The answer from code recommended "${adviceKindLabel(advice.codeRecommended!)}"; the checks changed it.',
            key: const ValueKey('stock-changed'),
            style: AppType.body(c.inkMuted, size: 12, height: 1.45),
          ),
        ],
        for (final o in plan.options) ...[
          const SizedBox(height: Insets.md),
          AdviceChoiceCard(
            choice: o,
            faith: _faith,
            ruleTexts: ruleDescriptions(plan.trace, plan.ruleTexts),
            blocked: o.available ? null : (o.notAvailableReason ?? 'Not available.'),
            notes: [
              if (o.isWaiting)
                Callout(
                  key: ValueKey('choice-${o.id}-waiting'),
                  tone: CalloutTone.info,
                  dense: true,
                  title: 'Waiting for the full check',
                  text: 'Needs the debate of ${o.waitingFor.join(', ')}; not recommended until it passes.',
                ),
              if (o.leavesCapBreach == true)
                Text('Leaves ${plan.ticker} above its weight cap.', style: AppType.body(c.caution, size: 12)),
            ],
          ),
        ],
        if (advice.leftCandidates.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          Callout(
            tone: CalloutTone.info,
            dense: true,
            title: 'Candidates the checks dropped',
            text: advice.leftCandidates.map((l) => '${l.ticker}: ${l.reason}').join('; '),
          ),
        ],
        const SizedBox(height: Insets.md),
        AdviceExplanation(
          prefix: 'stock',
          text: advice.explanation,
          source: advice.explanationSource,
          detail: advice.explanationDetail,
        ),
        const SizedBox(height: Insets.md),
        AdviceFootnotes(
          debateNote: advice.debateNote,
          notScored: plan.notScored,
          assumptions: plan.assumptions,
          notes: plan.notes,
          somePicksWillLose: advice.somePicksWillLose,
          riskLevel: plan.riskLevel,
          goal: plan.goal,
        ),
      ],
    );
  }
}
