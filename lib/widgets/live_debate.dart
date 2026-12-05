import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';
import 'entry_form.dart';

/// ---------------------------------------------------------------------------
/// The live debate (D14): a bull and a bear argue one ticker as of one date, a
/// judge decides, and the faithfulness layer checks whether the stated reasons
/// rest on the cited evidence. The debate service is the FaithfulTrader API
/// inside the backend repo; the app only reads its replies.
///
/// Shown on the Agents page only when `MIZAN_API_URL` is set. Everything goes
/// through `AppState`; nothing here talks to the network. Every number says
/// who produced it and for which date, the AI warning the backend sends is
/// shown on every result, and every failure says what happened.
/// ---------------------------------------------------------------------------

class LiveDebateSection extends StatefulWidget {
  const LiveDebateSection({super.key});

  @override
  State<LiveDebateSection> createState() => _LiveDebateSectionState();
}

class _LiveDebateSectionState extends State<LiveDebateSection> {
  final _form = GlobalKey<FormState>();
  final _ticker = TextEditingController();
  final _asOf = TextEditingController();
  final _question = TextEditingController();
  final _analysis = TextEditingController();
  int _seenDraft = 0;
  int _horizon = 2;
  String _level = 'L1';
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final last = AppScope.read(context).debateRequest;
    _ticker.text = last?.ticker ?? '';
    _asOf.text = last?.asOf == null ? '' : formatDay(last!.asOf!);
    _question.text = last?.question ?? '';
    _horizon = last?.horizonDays ?? 2;
    _level = last?.level ?? 'L1';
    _seenDraft = AppScope.read(context).analysisDraftCount;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _asOf.dispose();
    _question.dispose();
    _analysis.dispose();
    super.dispose();
  }

  /// The analysis bar (D16): the debate service decides whether the question
  /// is an analysis (debate with the faithfulness checks) or a data question
  /// (answered under Market data). The stock is the one the question names,
  /// else the ticker field.
  void _analyse() {
    final app = AppScope.read(context);
    if (app.isDebating || app.isRouting) return;
    final t = _ticker.text.trim();
    final asOfProblem = _validateAsOf(_asOf.text);
    if (asOfProblem != null || (t.isNotEmpty && _validateTicker(t) != null)) {
      _form.currentState?.validate();
      return;
    }
    app.askAnalysis(
      _analysis.text,
      ticker: t.isEmpty ? null : t,
      asOf: _asOf.text.trim().isEmpty ? null : parseDay(_asOf.text),
      horizonDays: _horizon,
      level: _level,
    );
  }

  /// A question sent over from Market data: show it, and run it when asked.
  void _takeDraft(AppState app) {
    if (app.analysisDraftCount == _seenDraft) return;
    _seenDraft = app.analysisDraftCount;
    final d = app.analysisDraft;
    if (d == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _analysis.text = d.text;
      if (d.ticker != null) _ticker.text = d.ticker!;
      if (d.asOf != null) _asOf.text = formatDay(d.asOf!);
      if (d.run) _analyse();
    });
  }

  void _submit() {
    final app = AppScope.read(context);
    if (app.isDebating) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    app.runDebate(
      DebateRequest(
        ticker: _ticker.text,
        asOf: _asOf.text.trim().isEmpty ? null : parseDay(_asOf.text),
        horizonDays: _horizon,
        question: _question.text,
        level: _level,
      ),
    );
  }

  String? _validateTicker(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Pick or type a ticker.';
    if (!RegExp(r'^[A-Za-z0-9.\-]{1,12}$').hasMatch(t)) return 'Use letters, digits, "." or "-" only.';
    return null;
  }

  String? _validateAsOf(String? v) {
    if ((v ?? '').trim().isEmpty) return null;
    final base = validateDay(v);
    if (base != null) return base;
    if (parseDay(v)!.isAfter(AppScope.read(context).agentToday)) return 'Pick today or an earlier date.';
    return null;
  }

  Future<void> _pickDate() async {
    final last = AppScope.read(context).agentToday;
    final first = DateTime(2000);
    var initial = parseDay(_asOf.text) ?? last;
    if (initial.isAfter(last)) initial = last;
    if (initial.isBefore(first)) initial = first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'As of',
    );
    if (picked != null) _asOf.text = formatDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compact = Breakpoints.isCompact(context);
    final tickers = app.agentTickers;
    _takeDraft(app);
    final busy = app.isDebating || app.isRouting;
    final analysisFailure = app.analysisFailure;

    return Column(
      key: const ValueKey('live-debate'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Eyebrow('Agents · live debate')),
                const SizedBox(height: 10),
                Text(
                  'Bull, bear and a judge, checked',
                  textAlign: TextAlign.center,
                  style: AppType.title(c.ink, size: compact ? 20 : 24),
                ),
                const SizedBox(height: 8),
                Text(
                  'Two agents argue one ticker as of one date and a judge decides. The faithfulness '
                  'layer then checks whether their reasons rest on the evidence they cite.',
                  textAlign: TextAlign.center,
                  style: AppType.body(c.inkMuted, size: 13.5, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text(
                  'Debate service: ${app.debateApiUrl ?? 'not set'}',
                  key: const ValueKey('debate-service-url'),
                  textAlign: TextAlign.center,
                  style: AppType.mono(c.inkFaint, size: 11),
                ),
                const SizedBox(height: Insets.md),
                Panel(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EntryField(
                          key: const ValueKey('analysis-text'),
                          controller: _analysis,
                          label: 'Analysis question',
                          hint: 'e.g. Should I keep holding OGDC?',
                          help: 'Runs the debate and the faithfulness checks on the stock the question '
                              'names (or the ticker below). A data question is answered under Market data instead.',
                        ),
                        const SizedBox(height: Insets.sm),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const ValueKey('analysis-submit'),
                              label: app.isRouting ? 'Checking the question…' : 'Analyse',
                              tone: ButtonTone.primary,
                              icon: Icons.manage_search_rounded,
                              onPressed: busy ? null : _analyse,
                            ),
                            if (analysisFailure != null || app.analysisNotice != null)
                              AppButton(
                                label: 'Dismiss',
                                tone: ButtonTone.ghost,
                                dense: true,
                                onPressed: app.clearAnalysisNotice,
                              ),
                          ],
                        ),
                        if (app.analysisNotice != null) ...[
                          const SizedBox(height: Insets.sm),
                          Callout(
                            key: const ValueKey('analysis-notice'),
                            tone: CalloutTone.info,
                            text: app.analysisNotice!,
                            dense: true,
                          ),
                        ],
                        if (analysisFailure != null) ...[
                          const SizedBox(height: Insets.sm),
                          Callout(
                            key: const ValueKey('analysis-failure'),
                            tone: analysisFailure.kind == MizanFailureKind.badRequest ? CalloutTone.warn : CalloutTone.danger,
                            title: analysisFailure.title,
                            text: analysisFailure.detail == null
                                ? analysisFailure.explanation
                                : '${analysisFailure.explanation} Backend said: ${analysisFailure.detail}',
                            dense: true,
                          ),
                          if (app.analysisChoices.isNotEmpty) ...[
                            const SizedBox(height: Insets.sm),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final t in app.analysisChoices)
                                  AppButton(
                                    key: ValueKey('analysis-pick-$t'),
                                    label: app.myStockTickers.contains(t) ? '$t (yours)' : t,
                                    tone: ButtonTone.secondary,
                                    dense: true,
                                    onPressed: busy
                                        ? null
                                        : () {
                                            _ticker.text = t;
                                            _analyse();
                                          },
                                  ),
                              ],
                            ),
                          ],
                        ],
                        const SizedBox(height: Insets.md),
                        const Hairline(),
                        const SizedBox(height: Insets.md),
                        Text(
                          'Or set the debate up yourself',
                          style: AppType.body(c.inkFaint, size: 11.5, weight: FontWeight.w600),
                        ),
                        const SizedBox(height: Insets.sm),
                        FieldPair(
                          first: EntryField(
                            key: const ValueKey('debate-ticker'),
                            controller: _ticker,
                            label: 'Ticker',
                            hint: tickers.isEmpty ? 'e.g. OGDC' : 'e.g. ${tickers.first.symbol}',
                            validator: _validateTicker,
                            suffix: PopupMenuButton<AgentTicker>(
                              key: const ValueKey('debate-ticker-menu'),
                              tooltip: 'Pick a ticker',
                              enabled: tickers.isNotEmpty,
                              icon: Icon(Icons.arrow_drop_down_rounded, size: 20, color: c.inkFaint),
                              color: c.surfaceRaised,
                              onSelected: (t) => _ticker.text = t.symbol,
                              itemBuilder: (_) => [
                                for (final t in tickers)
                                  PopupMenuItem(
                                    value: t,
                                    child: Text(
                                      t.name == null ? t.symbol : '${t.symbol}  ${t.name}',
                                      style: AppType.body(c.ink, size: 12.5),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          second: EntryField(
                            key: const ValueKey('debate-as-of'),
                            controller: _asOf,
                            label: 'As of (optional)',
                            hint: 'YYYY-MM-DD',
                            help: 'Empty: the newest date in the backend\'s data.',
                            validator: _validateAsOf,
                            suffix: IconButton(
                              tooltip: 'Pick the date from a calendar',
                              icon: Icon(Icons.calendar_month_outlined, size: 17, color: c.inkFaint),
                              onPressed: _pickDate,
                            ),
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        Wrap(
                          spacing: Insets.lg,
                          runSpacing: Insets.sm,
                          children: [
                            _Labelled(
                              label: 'Horizon',
                              child: Segmented<int>(
                                key: const ValueKey('debate-horizon'),
                                value: _horizon,
                                options: debateHorizons,
                                dense: true,
                                labels: (d) => '$d ${d == 1 ? 'day' : 'days'}',
                                tooltips: (d) =>
                                    'Predict the move over the next $d trading '
                                    '${d == 1 ? 'day' : 'days'}.',
                                onChanged: (v) => setState(() => _horizon = v),
                              ),
                            ),
                            _Labelled(
                              label: 'Faithfulness level',
                              child: Segmented<String>(
                                key: const ValueKey('debate-level'),
                                value: _level,
                                options: faithLevels,
                                dense: true,
                                labels: (l) => l,
                                tooltips: (l) => switch (l) {
                                  'L0' => 'L0: rule-based checks only, no extra model call.',
                                  'L1' =>
                                    'L1: adds one model call that judges whether each claim is '
                                        'supported by its evidence.',
                                  _ =>
                                    'L2: adds the flip and consistency reruns (several more model '
                                        'calls; the slowest).',
                                },
                                onChanged: (v) => setState(() => _level = v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Insets.sm),
                        EntryField(
                          key: const ValueKey('debate-question'),
                          controller: _question,
                          label: 'Focus (optional)',
                          hint: 'e.g. dividends and cash flow',
                          help: 'Ranks the evidence the agents see; the debate is still about the price move.',
                          validator: (v) => (v ?? '').trim().length > 500 ? 'Keep it under 500 characters.' : null,
                        ),
                        const SizedBox(height: Insets.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const ValueKey('debate-submit'),
                              label: app.isDebating ? 'Debating…' : 'Run debate',
                              tone: ButtonTone.primary,
                              icon: Icons.gavel_rounded,
                              onPressed: app.isDebating ? null : _submit,
                            ),
                            AppButton(
                              key: const ValueKey('debate-try-unknown'),
                              label: 'Unknown ticker',
                              tone: ButtonTone.ghost,
                              dense: true,
                              icon: Icons.help_outline_rounded,
                              tooltip:
                                  'Sets the ticker to ZZZZ, which the backend does not have. Then '
                                  'press Run debate to see the failure.',
                              onPressed: app.isDebating ? null : () => _ticker.text = 'ZZZZ',
                            ),
                            const _SavedDebates(),
                            Text(
                              'Runs on ${app.modelBackend.label} models (change under AI models in the menu). '
                              'Three model calls or more; the app stops waiting at 10 minutes.',
                              key: const ValueKey('debate-backend-note'),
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
        const SizedBox(height: Insets.lg),
        AnimatedSwitcher(
          duration: context.motion(Motion.quick),
          child: KeyedSubtree(
            key: ValueKey('debate-state-${app.debateStatus.name}-${app.debateStartedAt}'),
            child: switch (app.debateStatus) {
              DebateStatus.idle => const Panel(
                key: ValueKey('debate-empty'),
                child: EmptyState(
                  icon: Icons.balance_rounded,
                  title: 'No debate run yet',
                  body:
                      'Pick a ticker, a horizon and a level, then run a debate. The claims, the '
                      'judge\'s verdict and the faithfulness scores appear here.',
                ),
              ),
              DebateStatus.running => _DebateRunning(request: app.debateRequest!),
              DebateStatus.failed => _DebateFailed(
                failure: app.debateFailure!,
                request: app.debateRequest,
                startedAt: app.debateStartedAt,
              ),
              DebateStatus.done => DebateView(result: app.debateResult!, startedAt: app.debateStartedAt),
            },
          ),
        ),
        for (final (key, text) in [('debate-save-error', app.debateSaveError), ('saved-debates-error', app.savedDebatesError)])
          if (text != null) ...[
            const SizedBox(height: Insets.sm),
            Text(text, key: ValueKey(key), style: AppType.body(c.negative, size: 12, height: 1.45)),
          ],
      ],
    );
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppType.body(context.palette.inkMuted, size: 12, weight: FontWeight.w600)),
      const SizedBox(height: 6),
      child,
    ],
  );
}

class _DebateRunning extends StatefulWidget {
  const _DebateRunning({required this.request});

  final DebateRequest request;

  @override
  State<_DebateRunning> createState() => _DebateRunningState();
}

class _DebateRunningState extends State<_DebateRunning> {
  final _watch = Stopwatch()..start();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final r = widget.request;
    return Panel(
      key: const ValueKey('debate-running'),
      accent: c.lapis,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: context.reduceMotion
                    ? Icon(Icons.hourglass_top_rounded, size: 16, color: c.lapis)
                    : CircularProgressIndicator(strokeWidth: 2, color: c.lapis),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('The agents are debating', style: AppType.body(c.ink, size: 14, weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${r.ticker} · ${r.asOf == null ? 'newest data' : 'as of ${Dates.long(r.asOf!)}'} · '
            '${r.horizonDays}-day horizon · level ${r.level}',
            style: AppType.body(c.inkMuted, size: 12.5, height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            '${_watch.elapsed.inSeconds} s so far. Bull, bear and judge each take a model call, and '
            'level ${r.level} adds ${r.level == 'L0' ? 'none' : 'more'}. The time on the local model '
            'has not been measured yet.',
            style: AppType.body(c.inkFaint, size: 12, height: 1.5),
          ),
          const SizedBox(height: Insets.md),
          AppButton(
            key: const ValueKey('debate-cancel'),
            label: 'Cancel',
            icon: Icons.close_rounded,
            dense: true,
            onPressed: AppScope.read(context).cancelDebate,
          ),
        ],
      ),
    );
  }
}

class _DebateFailed extends StatelessWidget {
  const _DebateFailed({required this.failure, required this.request, required this.startedAt});

  final MizanApiFailure failure;
  final DebateRequest? request;
  final DateTime? startedAt;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = AppScope.read(context);
    final f = failure;
    final r = request;
    final started = startedAt;
    final cancelled = f.kind == MizanFailureKind.cancelled;
    final canRetry = r != null && r.problem == null && f.kind != MizanFailureKind.notConfigured;

    return Panel(
      key: const ValueKey('debate-error'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Callout(tone: cancelled ? CalloutTone.info : CalloutTone.danger, title: f.title, text: f.explanation),
          if (f.detail != null && f.detail!.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Text(
              f.statusCode == null ? 'Details' : 'Debate service said (HTTP ${f.statusCode})',
              style: AppType.body(c.inkFaint, size: 11.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            RawTextBlock(key: const ValueKey('debate-error-detail'), text: f.detail!),
          ],
          if (r != null && started != null) ...[
            const SizedBox(height: Insets.sm),
            Text(
              '${r.ticker} · ${r.horizonDays}-day horizon · level ${r.level} · sent ${_stamp(started)}',
              style: AppType.body(c.inkFaint, size: 11.5),
            ),
          ],
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (canRetry)
                AppButton(
                  key: const ValueKey('debate-retry'),
                  label: 'Try again',
                  tone: ButtonTone.primary,
                  icon: Icons.refresh_rounded,
                  dense: true,
                  onPressed: () => app.runDebate(r),
                ),
              AppButton(label: 'Clear', tone: ButtonTone.ghost, dense: true, onPressed: app.clearDebate),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// One finished debate: warning, plain vs final prediction, the four
/// faithfulness scores, both sides' claims with the judge's verdict on each,
/// the judge's decision and the run's details.
class DebateView extends StatelessWidget {
  const DebateView({super.key, required this.result, this.startedAt});

  final DebateResult result;
  final DateTime? startedAt;

  @override
  Widget build(BuildContext context) {
    final run = result.run;
    final report = run.faithfulness;
    return Column(
      key: const ValueKey('debate-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Callout(
          key: const ValueKey('debate-warning'),
          tone: CalloutTone.warn,
          title: 'AI, not advice',
          text: result.warning,
          dense: true,
        ),
        const SizedBox(height: Insets.md),
        _Outcome(run: run),
        const SizedBox(height: Insets.md),
        if (report == null)
          const Callout(
            key: ValueKey('debate-no-report'),
            tone: CalloutTone.warn,
            title: 'Not checked',
            text:
                'This run has no faithfulness report: only the shape of the answers was checked. Read '
                'the claims and their evidence yourself.',
          )
        else
          FaithfulnessScores(report: report, run: run),
        const SizedBox(height: Insets.md),
        Responsive(
          breakpoint: Breakpoints.wide,
          children: [
            _Side(title: 'Bull', argument: run.bull, rebuttal: run.bullRebuttal, judge: run.judge, up: true),
            _Side(title: 'Bear', argument: run.bear, rebuttal: run.bearRebuttal, judge: run.judge, up: false),
          ],
        ),
        if (run.judge != null) ...[const SizedBox(height: Insets.md), _Judge(judge: run.judge!, run: run)],
        const SizedBox(height: Insets.md),
        _DebateDetails(result: result, startedAt: startedAt),
      ],
    );
  }
}

/// Plain vs final prediction, side by side, and why they differ.
class _Outcome extends StatelessWidget {
  const _Outcome({required this.run});

  final DebateRun run;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final report = run.faithfulness;
    final plain = report?.plainPrediction ?? run.plainPrediction;
    final fin = report?.finalPrediction ?? run.finalPrediction;
    final asOf = _asOfLabel(run.asOf);

    return Panel(
      key: const ValueKey('debate-outcome'),
      accent: fin == null ? null : _directionColor(c, fin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title:
                '${run.ticker}: ${fin?.label ?? plain?.label ?? '—'} over ${run.horizonDays} '
                '${run.horizonDays == 1 ? 'day' : 'days'}',
            eyebrow: 'Verdict · as of $asOf',
            subtitle:
                'The plain debate\'s prediction and the one after the faithfulness layer, on the '
                'same evidence and model. The layer never makes a call more confident.',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: Insets.md,
            runSpacing: Insets.md,
            children: [
              if (plain != null) _PredictionCard(key: const ValueKey('debate-plain'), title: 'Plain debate', p: plain),
              if (fin != null)
                _PredictionCard(key: const ValueKey('debate-final'), title: 'After the faithfulness layer', p: fin)
              else
                const _PredictionCard(key: ValueKey('debate-final'), title: 'After the faithfulness layer', p: null),
              if (report?.retriedPrediction != null)
                _PredictionCard(
                  key: const ValueKey('debate-retried'),
                  title: 'Re-checked debate (${report!.retryRole ?? 'retry'})',
                  p: report.retriedPrediction,
                ),
            ],
          ),
          if (report != null && report.contested) ...[
            const SizedBox(height: Insets.md),
            Callout(
              key: const ValueKey('debate-contested'),
              tone: CalloutTone.warn,
              title: 'Contested',
              text:
                  '${report.contestedReason ?? 'The plain and the re-checked debate disagree.'} '
                  'Plain: ${report.plainPrediction.label}; re-checked: '
                  '${report.retriedPrediction?.label ?? '—'}. '
                  '${report.contestedPolicy == 'adopt' ? 'The re-checked answer is used, marked as contested.' : 'So the final answer is a hold, and both predictions are kept.'}',
            ),
          ],
          if (fin != null && fin.abstained) ...[
            const SizedBox(height: Insets.md),
            Callout(
              key: const ValueKey('debate-hold'),
              tone: CalloutTone.info,
              title: 'Hold: no call',
              text: plain != null && plain.abstained
                  ? 'The judge abstained: the evidence was not reliable enough for a direction. That is '
                        'an answer, not a failure.'
                  : 'The faithfulness layer turned the plain call into a hold: not enough reliable '
                        'evidence for a direction.',
            ),
          ],
          if (report != null && report.actions.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            for (final a in report.actions)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• $a', style: AppType.body(c.inkMuted, size: 12, height: 1.45)),
              ),
          ],
          if (report?.error != null) ...[
            const SizedBox(height: Insets.sm),
            Callout(
              tone: CalloutTone.danger,
              dense: true,
              title: 'The faithfulness layer failed',
              text: '${report!.error} The plain prediction is the final one.',
            ),
          ],
          const SizedBox(height: Insets.sm),
          Text(
            'Predicted by ${run.model.isEmpty ? 'the model' : run.model} through the debate service on '
            'evidence as of $asOf (snapshot ${run.snapshot.isEmpty ? '—' : run.snapshot}). A prediction '
            'is an average with a range; some picks will lose.',
            style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _PredictionCard extends StatelessWidget {
  const _PredictionCard({super.key, required this.title, required this.p});

  final String title;
  final DebatePrediction? p;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final p = this.p;
    return Container(
      width: 220,
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.body(c.inkFaint, size: 11.5, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          if (p == null)
            Text('Not run', style: AppType.body(c.inkMuted, size: 14, weight: FontWeight.w600))
          else ...[
            Text(p.label, style: AppType.title(_directionColor(c, p), size: 20)),
            const SizedBox(height: 4),
            if (!p.abstained && p.expectedMovePct != null)
              Text('Expected ${_pct(p.expectedMovePct)}', style: AppType.mono(c.ink, size: 12)),
            if (p.rangeLowPct != null && p.rangeHighPct != null)
              Text(
                'Range ${_pct(p.rangeLowPct)} to ${_pct(p.rangeHighPct)}',
                style: AppType.mono(c.inkMuted, size: 11.5),
              ),
            if (p.confidence != null) ...[
              const SizedBox(height: 6),
              ConfidenceMeter(value: p.confidence!, compact: true),
            ],
          ],
        ],
      ),
    );
  }
}

/// The four faithfulness checks, each with its score and definition, or the
/// reason it did not run. A score is never shown for a check that did not
/// run.
class FaithfulnessScores extends StatelessWidget {
  const FaithfulnessScores({super.key, required this.report, required this.run});

  final FaithReport report;
  final DebateRun run;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final r = report;
    final composite = r.composite;
    return Panel(
      key: const ValueKey('faith-scores'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: 'Faithfulness',
            eyebrow: 'Level ${r.level}',
            subtitle:
                'How well the reasoning rests on the cited evidence, from 0 to 1. This says '
                'nothing about whether the call is right.',
            size: 19,
          ),
          const SizedBox(height: Insets.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Tag(
              composite == null
                  ? 'Composite: not available'
                  : 'Composite ${composite.toStringAsFixed(2)}${r.weakest == null ? '' : ' (weakest: ${faithCheckTitles[r.weakest] ?? r.weakest})'}',
              key: const ValueKey('faith-composite'),
              color: composite == null ? c.inkFaint : _scoreColor(c, composite),
              tooltip: 'The lowest of the available scores: a debate is only as faithful as its weakest part.',
            ),
          ),
          const SizedBox(height: Insets.md),
          for (final name in faithCheckOrder) _CheckRow(name: name, check: r.check(name), level: r.level),
          for (final e in r.checks.entries)
            if (!faithCheckOrder.contains(e.key)) _CheckRow(name: e.key, check: e.value, level: r.level),
          if (r.retryUsed && r.retryOutcome != null) ...[
            const SizedBox(height: Insets.sm),
            Text(
              'Retry: the ${r.retryRole ?? 'weakest'} side was asked again; ${r.retryOutcome}.',
              key: const ValueKey('faith-retry'),
              style: AppType.body(c.inkMuted, size: 12, height: 1.45),
            ),
          ],
          if (r.informative == false && r.informativeNote != null) ...[
            const SizedBox(height: Insets.sm),
            Callout(tone: CalloutTone.warn, dense: true, title: 'Restated numbers only', text: r.informativeNote!),
          ],
          for (final n in r.notes)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Note: $n', style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
            ),
          const SizedBox(height: Insets.sm),
          Text(
            'Scored by the faithfulness layer of the debate service${r.model.isEmpty ? '' : ' (${r.model})'} '
            'for the run ${run.runId}, evidence as of ${_asOfLabel(run.asOf)}.',
            style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.name, required this.check, required this.level});

  final String name;
  final FaithCheck? check;
  final String level;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final k = check;
    final title = faithCheckTitles[name] ?? name;
    final score = k?.available == true ? k?.score : null;
    final String status;
    if (k == null) {
      final needs = faithCheckLevel[name];
      status = needs == null ? 'Not in this report.' : 'Not run at $level: it needs level $needs.';
    } else if (score == null) {
      status = k.reasonUnavailable ?? 'Could not run.';
    } else {
      status = k.definition;
    }
    final fails = [
      for (final i in k?.issues ?? const <FaithIssue>[])
        if (i.isFail) i,
    ];
    final notes = (k?.issues.length ?? 0) - fails.length;

    return Padding(
      key: ValueKey('faith-check-$name'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600)),
              ),
              Text(
                score == null ? 'not run' : score.toStringAsFixed(2),
                key: ValueKey('faith-score-$name'),
                style: AppType.mono(
                  score == null ? c.inkFaint : _scoreColor(c, score),
                  size: 13,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ProgressRail(fraction: score ?? 0, color: score == null ? c.inkFaint : _scoreColor(c, score), height: 5),
          const SizedBox(height: 5),
          Text(status, style: AppType.body(c.inkMuted, size: 12, height: 1.45)),
          if (fails.isNotEmpty || notes > 0) ...[
            const SizedBox(height: 4),
            for (final i in fails.take(4))
              Text(
                '• ${[i.role, if (i.claimId != null) i.claimId, if (i.evidenceId != null) i.evidenceId].join(' · ')}: ${i.reason}',
                style: AppType.body(c.negative, size: 11.5, height: 1.45),
              ),
            if (fails.length > 4)
              Text('and ${fails.length - 4} more issues', style: AppType.body(c.inkFaint, size: 11.5)),
            if (notes > 0)
              Text(
                '$notes ${notes == 1 ? 'note' : 'notes'} that do not lower the score',
                style: AppType.body(c.inkFaint, size: 11.5),
              ),
          ],
        ],
      ),
    );
  }
}

/// One side's claims, each with its evidence ids and the judge's verdict.
class _Side extends StatelessWidget {
  const _Side({
    required this.title,
    required this.argument,
    required this.rebuttal,
    required this.judge,
    required this.up,
  });

  final String title;
  final AgentArgument? argument;
  final AgentArgument? rebuttal;
  final JudgeDecision? judge;
  final bool up;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final a = argument;
    final claims = [...?a?.claims, ...?rebuttal?.claims];
    return Panel(
      key: ValueKey('debate-side-${title.toLowerCase()}'),
      accent: up ? c.positive : c.negative,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: title,
            eyebrow:
                '${claims.length} claims${a?.confidence == null ? '' : ' · confidence ${(a!.confidence! * 100).round()}%'}',
            subtitle: a == null ? 'This side did not answer.' : a.stance,
            size: 17,
          ),
          const SizedBox(height: Insets.sm),
          for (final claim in claims) _ClaimRow(claim: claim, verdict: judge?.verdictFor(claim.id)),
          if (a != null && a.keyRisks.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Key risks: ${a.keyRisks.join('; ')}', style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
          ],
        ],
      ),
    );
  }
}

class _ClaimRow extends StatelessWidget {
  const _ClaimRow({required this.claim, required this.verdict});

  final DebateClaim claim;
  final ClaimVerdict? verdict;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final v = verdict;
    final (verdictColor, verdictLabel) = switch (v?.verdict) {
      'accepted' => (c.positive, 'Judge: accepted'),
      'partly' => (c.caution, 'Judge: partly'),
      'rejected' => (c.negative, 'Judge: rejected'),
      null => (c.inkFaint, 'Judge: no verdict'),
      final other => (c.inkMuted, 'Judge: $other'),
    };
    return Padding(
      key: ValueKey('debate-claim-${claim.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${claim.id}  ',
                  style: AppType.mono(c.inkFaint, size: 11.5, weight: FontWeight.w700),
                ),
                TextSpan(text: claim.text, style: AppType.body(c.ink, size: 13, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag(
                verdictLabel,
                dense: true,
                color: verdictColor,
                tooltip: v?.reason.isEmpty ?? true ? null : v!.reason,
              ),
              if (claim.kind.isNotEmpty) Tag(claim.kind, dense: true, color: c.inkMuted, filled: false),
              if (claim.evidenceIds.isEmpty)
                Tag('No evidence cited', dense: true, color: c.caution, icon: Icons.warning_amber_rounded),
              for (final id in claim.evidenceIds)
                Tag(
                  id,
                  key: ValueKey('debate-ev-${claim.id}-$id'),
                  dense: true,
                  color: c.lapis,
                  icon: Icons.description_outlined,
                ),
              if (claim.rebuts.isNotEmpty) Tag('answers ${claim.rebuts.join(', ')}', dense: true, color: c.inkMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _Judge extends StatelessWidget {
  const _Judge({required this.judge, required this.run});

  final JudgeDecision judge;
  final DebateRun run;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final j = judge;
    const by = 'From the judge of the plain debate.';
    return Panel(
      key: const ValueKey('debate-judge'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: 'Judge',
            eyebrow: j.abstain ? 'Abstained' : 'Decided ${j.direction}',
            subtitle: j.rationale.isEmpty ? null : j.rationale,
            size: 17,
          ),
          const SizedBox(height: Insets.sm),
          DetailRow(label: 'Direction', value: j.abstain ? 'Hold (abstained)' : j.direction, help: by),
          if (j.expectedMovePct != null)
            DetailRow(label: 'Expected move', value: _pct(j.expectedMovePct), mono: true, help: by),
          if (j.rangeLowPct != null && j.rangeHighPct != null)
            DetailRow(label: 'Range', value: '${_pct(j.rangeLowPct)} to ${_pct(j.rangeHighPct)}', mono: true, help: by),
          if (j.confidence != null)
            DetailRow(label: 'Confidence', value: '${(j.confidence! * 100).round()}%', mono: true, help: by),
          if (j.bullScore != null && j.bearScore != null)
            DetailRow(
              label: 'Bull vs bear',
              value: '${j.bullScore!.toStringAsFixed(1)} vs ${j.bearScore!.toStringAsFixed(1)}',
              mono: true,
              help: by,
            ),
          if (j.decisiveEvidenceIds.isNotEmpty)
            DetailRow(label: 'Decisive evidence', value: j.decisiveEvidenceIds.join(', '), mono: true, help: by),
          if (j.whatWouldChangeMyMind.isNotEmpty)
            DetailRow(label: 'Would change its mind', value: j.whatWouldChangeMyMind),
          const SizedBox(height: 6),
          Text(
            'Evidence ids are the backend\'s own; the retrieval API serves each at GET /evidence/{id}.',
            style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// The user's saved debates (`debate_sessions` in Supabase mode, memory in
/// demo mode): one line here, the list in a dialog (open one again or delete
/// it), so the page does not grow with every run.
class _SavedDebates extends StatelessWidget {
  const _SavedDebates();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return AppButton(
      key: const ValueKey('saved-debates-open'),
      label: 'Saved debates (${app.savedDebates.length})',
      dense: true,
      tone: ButtonTone.ghost,
      icon: Icons.history_rounded,
      tooltip: app.isDemoMode
          ? 'Debates you ran in this demo session (kept in memory).'
          : 'Every finished debate is saved to your account with the models that ran it.',
      onPressed: () => showDialog<void>(context: context, builder: (_) => const _SavedDebatesDialog()),
    );
  }
}

class _SavedDebatesDialog extends StatelessWidget {
  const _SavedDebatesDialog();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final saved = app.savedDebates;
    return Dialog(
      backgroundColor: c.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeading(
                title: 'Saved debates',
                eyebrow: app.isDemoMode ? 'This session only' : 'Your account',
                size: 17,
              ),
              const SizedBox(height: Insets.sm),
              if (app.savedDebatesError != null)
                Text(app.savedDebatesError!, style: AppType.body(c.negative, size: 12, height: 1.45)),
              if (saved.isEmpty)
                Text('None yet. Run a debate and it appears here.', style: AppType.body(c.inkFaint, size: 12)),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final d in saved)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${d.ticker} · as of ${isoDate(d.asOf)} · ${d.horizonDays}d · ${d.level} · ${d.backend.label}'
                                ' · ${d.finalDirection ?? 'no call'}${d.abstained == true ? ' (hold)' : ''}'
                                '${d.faithComposite == null ? '' : ' · faithfulness ${d.faithComposite!.toStringAsFixed(2)}'}',
                                style: AppType.body(c.ink, size: 12.5),
                              ),
                            ),
                            AppButton(
                              key: ValueKey('saved-open-${d.runId}'),
                              label: 'Open',
                              dense: true,
                              tone: ButtonTone.ghost,
                              onPressed: app.isDebating
                                  ? null
                                  : () {
                                      app.showSavedDebate(d);
                                      Navigator.of(context).pop();
                                    },
                            ),
                            AppButton(
                              key: ValueKey('saved-delete-${d.runId}'),
                              label: 'Delete',
                              dense: true,
                              tone: ButtonTone.ghost,
                              onPressed: () => app.deleteSavedDebate(d),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.sm),
              Align(
                alignment: Alignment.centerRight,
                child: AppButton(label: 'Close', dense: true, onPressed: () => Navigator.of(context).pop()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebateDetails extends StatelessWidget {
  const _DebateDetails({required this.result, required this.startedAt});

  final DebateResult result;
  final DateTime? startedAt;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final run = result.run;
    final started = startedAt;
    const backend = 'Reported by the debate service for this run.';
    final stored = app.storedReport;
    final storedText = switch (app.storedReportState) {
      LookupState.idle => null,
      LookupState.loading => 'Checking…',
      LookupState.ready when stored != null =>
        'Stored report found: level ${stored.report.level}, composite '
            '${stored.report.composite?.toStringAsFixed(2) ?? 'not available'}'
            '${stored.report.composite == run.faithfulness?.composite ? ' (same as shown)' : ' (differs from the one shown)'}.',
      LookupState.ready => null,
      LookupState.error => '${app.storedReportError?.title}: ${app.storedReportError?.explanation}',
    };

    return Panel(
      key: const ValueKey('debate-details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: 'Run details',
            eyebrow: 'This debate',
            subtitle: started == null ? null : 'Sent ${_stamp(started)}; numbers from the debate service.',
            size: 17,
          ),
          const SizedBox(height: Insets.sm),
          DetailRow(label: 'Run id', value: run.runId, mono: true, help: backend),
          DetailRow(label: 'As of', value: _asOfLabel(run.asOf), help: backend),
          DetailRow(
            label: 'Horizon',
            value: '${run.horizonDays} trading ${run.horizonDays == 1 ? 'day' : 'days'}',
            help: backend,
          ),
          if (run.snapshot.isNotEmpty)
            DetailRow(label: 'Evidence snapshot', value: run.snapshot, mono: true, help: backend),
          if (app.debateRequest?.backend != null)
            DetailRow(label: 'AI models', value: ModelBackend.fromId(app.debateRequest!.backend).label),
          if (run.model.isNotEmpty || run.provider.isNotEmpty)
            DetailRow(
              label: 'Model',
              value: '${run.provider.isEmpty ? '' : '${run.provider} · '}${run.model.isEmpty ? 'CLI default' : run.model}',
              mono: true,
              help: backend,
            ),
          DetailRow(label: 'Evidence shown', value: '${run.contextIds.length} items', mono: true, help: backend),
          if (run.promptTokens != null &&
              run.completionTokens != null &&
              (run.promptTokens! + run.completionTokens!) > 0)
            DetailRow(
              label: 'Tokens in / out',
              value: '${run.promptTokens} / ${run.completionTokens}',
              mono: true,
              help: backend,
            ),
          if (app.debateApiUrl != null) DetailRow(label: 'Debate service', value: '${app.debateApiUrl}', mono: true),
          if (result.note.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Text(result.note, style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
          ],
          if (run.faithfulness != null) ...[
            const SizedBox(height: Insets.sm),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppButton(
                  key: const ValueKey('debate-check-stored'),
                  label: 'Check the stored report',
                  tone: ButtonTone.ghost,
                  dense: true,
                  icon: Icons.fact_check_outlined,
                  tooltip: 'GET /debate/{id}/faithfulness: what the backend stored for this run.',
                  onPressed: app.storedReportState == LookupState.loading ? null : app.loadStoredReport,
                ),
                if (storedText != null)
                  Text(
                    storedText,
                    key: const ValueKey('debate-stored-status'),
                    style: AppType.body(app.storedReportState == LookupState.error ? c.negative : c.inkMuted, size: 12),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Color _directionColor(AppPalette c, DebatePrediction p) {
  if (p.abstained) return c.caution;
  return switch (p.direction) {
    'up' => c.positive,
    'down' => c.negative,
    _ => c.inkMuted,
  };
}

Color _scoreColor(AppPalette c, double s) => s >= 0.8 ? c.positive : (s >= 0.5 ? c.caution : c.negative);

String _pct(double? v) => v == null ? '—' : '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}%';

String _two(int n) => n.toString().padLeft(2, '0');

String _stamp(DateTime d) => '${Dates.long(d)}, ${_two(d.hour)}:${_two(d.minute)}';

String _asOfLabel(String asOf) {
  final d = DateTime.tryParse(asOf);
  return d == null ? asOf : Dates.long(d);
}
