import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';
import 'entry_form.dart';

/// ---------------------------------------------------------------------------
/// The live agent session (plan step 9): ask the backend one question about
/// one ticker as of one date, and read a cited answer.
///
/// Shown on the Agents page only when `MIZAN_API_URL` is set. Everything goes
/// through `AppState`; nothing here talks to the network. Every number is
/// shown with the date it is as of and where it came from (the backend, or
/// this app's own clock), and every failure says what happened.
/// ---------------------------------------------------------------------------

class LiveAskSection extends StatefulWidget {
  const LiveAskSection({super.key});

  @override
  State<LiveAskSection> createState() => _LiveAskSectionState();
}

class _LiveAskSectionState extends State<LiveAskSection> {
  final _form = GlobalKey<FormState>();
  final _ticker = TextEditingController();
  final _asOf = TextEditingController();
  final _question = TextEditingController();
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final app = AppScope.read(context);
    // Coming back to the page shows the last question again.
    final last = app.askRequest;
    _ticker.text = last?.ticker ?? '';
    _asOf.text = formatDay(last?.asOf ?? app.agentToday);
    _question.text = last?.question ?? '';
    // Once per AppState: the ticker list, and whether the backend is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (app.agentTickersState == LookupState.idle) app.loadAgentTickers();
      if (app.agentHealthState == LookupState.idle) app.checkAgentBackend();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _asOf.dispose();
    _question.dispose();
    super.dispose();
  }

  void _submit() {
    final app = AppScope.read(context);
    if (app.isAsking) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    app.ask(AskRequest(
      ticker: _ticker.text,
      asOf: parseDay(_asOf.text)!,
      question: _question.text,
    ));
  }

  String? _validateTicker(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Pick or type a ticker.';
    if (!RegExp(r'^[A-Za-z0-9.\-]{1,20}$').hasMatch(t)) {
      return 'Use letters, digits, "." or "-" only.';
    }
    return null;
  }

  String? _validateAsOf(String? v) {
    final base = validateDay(v);
    if (base != null) return base;
    if (parseDay(v)!.isAfter(AppScope.read(context).agentToday)) {
      return 'Pick today or an earlier date.';
    }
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

    return Column(
      key: const ValueKey('live-ask'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: compact ? Insets.md : Insets.xl),
                const Center(child: Eyebrow('Agents · live')),
                const SizedBox(height: 10),
                Text(
                  'What do you want to know?',
                  textAlign: TextAlign.center,
                  style: AppType.title(c.ink, size: compact ? 22 : 28),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ask about one ticker as of one date. The answer comes from the agent backend '
                  'and cites the evidence it rests on.',
                  textAlign: TextAlign.center,
                  style: AppType.body(c.inkMuted, size: 13.5, height: 1.5),
                ),
                const SizedBox(height: Insets.md),
                const _BackendStatus(),
                const SizedBox(height: Insets.md),
                Panel(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FieldPair(
                          first: _TickerField(
                            controller: _ticker,
                            validator: _validateTicker,
                          ),
                          second: EntryField(
                            key: const ValueKey('ask-as-of'),
                            controller: _asOf,
                            label: 'As of',
                            hint: 'YYYY-MM-DD',
                            help: 'The date the answer is as of.',
                            validator: _validateAsOf,
                            suffix: IconButton(
                              tooltip: 'Pick the date from a calendar',
                              icon: Icon(Icons.calendar_month_outlined, size: 17, color: c.inkFaint),
                              onPressed: _pickDate,
                            ),
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        EntryField(
                          key: const ValueKey('ask-question'),
                          controller: _question,
                          label: 'Question',
                          hint: 'e.g. Is revenue growing?',
                          maxLines: 3,
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Type a question.' : null,
                        ),
                        const SizedBox(height: Insets.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const ValueKey('ask-submit'),
                              label: app.isAsking ? 'Asking…' : 'Ask',
                              tone: ButtonTone.primary,
                              icon: Icons.arrow_upward_rounded,
                              onPressed: app.isAsking ? null : _submit,
                            ),
                            Text(
                              'Usually 25 to 45 seconds; stops at 120.',
                              style: AppType.body(c.inkFaint, size: 11.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: Insets.md),
                        const Hairline(),
                        const SizedBox(height: Insets.md),
                        _FailureCases(
                          busy: app.isAsking,
                          onNoEvidenceDate: () => _asOf.text = '2026-09-01',
                          onUnknownTicker: () => _ticker.text = 'ZZZZ',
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
        // Each state gets its data as arguments, not from AppState: the
        // switcher keeps the outgoing child on screen while it fades, and it
        // must keep showing what it showed.
        AnimatedSwitcher(
          duration: context.motion(Motion.quick),
          child: KeyedSubtree(
            key: ValueKey('ask-state-${app.askStatus.name}-${app.askStartedAt}'),
            child: switch (app.askStatus) {
              AskStatus.idle => const _AskEmpty(),
              AskStatus.running => _AskRunning(request: app.askRequest!),
              AskStatus.failed => _AskFailed(
                  failure: app.askFailure!,
                  request: app.askRequest,
                  startedAt: app.askStartedAt,
                ),
              AskStatus.answered => _AskAnswer(
                  result: app.askResult!,
                  startedAt: app.askStartedAt,
                  finishedAt: app.askFinishedAt,
                ),
            },
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

/// The backend's URL and whether `GET /health` answered, dated.
class _BackendStatus extends StatelessWidget {
  const _BackendStatus();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final checked = app.agentHealthCheckedAt;
    final when = checked == null ? '' : ' · checked ${_time(checked)}';
    final error = app.agentHealthError;
    final status = app.agentHealth?.status;

    final tag = switch (app.agentHealthState) {
      LookupState.idle || LookupState.loading =>
        Tag('Checking…', dense: true, color: c.inkFaint, icon: Icons.sync_rounded),
      LookupState.ready => Tag(
          'Reachable${status == null || status == 'ok' ? '' : ' ($status)'}$when',
          dense: true,
          color: c.positive,
          icon: Icons.check_circle_outline_rounded,
          tooltip: 'GET /health answered.',
        ),
      LookupState.error => Tag(
          '${error?.title ?? 'Not reachable'}$when',
          dense: true,
          color: c.negative,
          icon: Icons.error_outline_rounded,
          tooltip: error?.message,
        ),
    };

    return Wrap(
      key: const ValueKey('backend-status'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Text(
          'Backend: ${app.agentApiUrl ?? 'not set'}',
          style: AppType.mono(c.inkFaint, size: 11),
        ),
        tag,
        AppButton(
          key: const ValueKey('backend-check'),
          label: 'Check again',
          tone: ButtonTone.ghost,
          dense: true,
          icon: Icons.refresh_rounded,
          onPressed: app.agentHealthState == LookupState.loading ? null : app.checkAgentBackend,
        ),
      ],
    );
  }
}

/// A ticker typed in, or picked from the backend's list (the demo list when
/// there is no backend). A ticker not on the list can still be sent: the
/// backend is the judge, and its "unknown ticker" reply is shown.
class _TickerField extends StatelessWidget {
  const _TickerField({required this.controller, required this.validator});

  final TextEditingController controller;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final tickers = app.agentTickers;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final typed = value.text.trim().toUpperCase();
        AgentTicker? match;
        for (final t in tickers) {
          if (t.symbol == typed) match = t;
        }
        final help = switch (app.agentTickersState) {
          LookupState.idle || LookupState.loading => 'Loading the backend\'s tickers…',
          LookupState.error => 'Ticker list not loaded (${app.agentTickersError?.title}). '
              'You can still type one.',
          LookupState.ready when tickers.isEmpty => 'The backend lists no tickers.',
          LookupState.ready when typed.isEmpty => '${tickers.length} available. Type one or pick from '
              'the list.',
          LookupState.ready when match != null => match.name ?? 'On the backend\'s list.',
          LookupState.ready => 'Not on the backend\'s list; it will say if it is unknown.',
        };
        return EntryField(
          key: const ValueKey('ask-ticker'),
          controller: controller,
          label: 'Ticker',
          hint: tickers.isEmpty ? 'e.g. SYS' : 'e.g. ${tickers.first.symbol}',
          help: help,
          validator: validator,
          suffix: PopupMenuButton<AgentTicker>(
            key: const ValueKey('ask-ticker-menu'),
            tooltip: 'Pick a ticker',
            enabled: tickers.isNotEmpty,
            icon: Icon(Icons.arrow_drop_down_rounded, size: 20, color: c.inkFaint),
            color: c.surfaceRaised,
            onSelected: (t) => controller.text = t.symbol,
            itemBuilder: (_) => [
              for (final t in tickers)
                PopupMenuItem(
                  value: t,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: t.symbol,
                        style: AppType.mono(c.ink, size: 12.5, weight: FontWeight.w700),
                      ),
                      if (t.name != null)
                        TextSpan(text: '  ${t.name}', style: AppType.body(c.inkMuted, size: 12.5)),
                    ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One-tap setups for the failure cases worth showing: a date the backend has
/// too little evidence for, a ticker it does not know, and a stopped backend.
class _FailureCases extends StatelessWidget {
  const _FailureCases({
    required this.busy,
    required this.onNoEvidenceDate,
    required this.onUnknownTicker,
  });

  final bool busy;
  final VoidCallback onNoEvidenceDate;
  final VoidCallback onUnknownTicker;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Try a failure case'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton(
              key: const ValueKey('try-no-evidence'),
              label: 'As of 01 Sep 2026',
              tone: ButtonTone.ghost,
              dense: true,
              icon: Icons.event_busy_outlined,
              tooltip: 'Sets the date to 2026-09-01, which the backend has too little '
                  'evidence for. Then press Ask.',
              onPressed: busy ? null : onNoEvidenceDate,
            ),
            AppButton(
              key: const ValueKey('try-unknown-ticker'),
              label: 'Unknown ticker',
              tone: ButtonTone.ghost,
              dense: true,
              icon: Icons.help_outline_rounded,
              tooltip: 'Sets the ticker to ZZZZ, which the backend does not have. Then press Ask.',
              onPressed: busy ? null : onUnknownTicker,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Backend stopped: stop it, then press Ask or "Check again". The model not running: '
          'stop the model only. Each failure is shown below with the backend\'s own message.',
          style: AppType.body(c.inkFaint, size: 11.5, height: 1.45),
        ),
        if (app.agentTickersState == LookupState.error) ...[
          const SizedBox(height: Insets.sm),
          Row(
            key: const ValueKey('tickers-error'),
            children: [
              Icon(Icons.error_outline_rounded, size: 14, color: c.caution),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Could not load the ticker list: ${app.agentTickersError?.title}.',
                  style: AppType.body(c.inkMuted, size: 12),
                ),
              ),
              AppButton(
                label: 'Retry',
                tone: ButtonTone.ghost,
                dense: true,
                onPressed: app.loadAgentTickers,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// The four states of the outcome area.

class _AskEmpty extends StatelessWidget {
  const _AskEmpty();

  @override
  Widget build(BuildContext context) => const Panel(
        key: ValueKey('ask-empty'),
        child: EmptyState(
          icon: Icons.forum_outlined,
          title: 'No question asked yet',
          body: 'Pick a ticker and a date and ask a question. The answer appears here with the '
              'evidence each claim cites.',
        ),
      );
}

class _AskRunning extends StatefulWidget {
  const _AskRunning({required this.request});

  final AskRequest request;

  @override
  State<_AskRunning> createState() => _AskRunningState();
}

class _AskRunningState extends State<_AskRunning> {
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
      key: const ValueKey('ask-running'),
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
                child: Text(
                  'Asking the agents',
                  style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${r.ticker} · as of ${Dates.long(r.asOf)} · "${r.question}"',
            style: AppType.body(c.inkMuted, size: 12.5, height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            '${_watch.elapsed.inSeconds} s so far. A local model usually takes 25 to 45 seconds; '
            'the app stops waiting at 120 seconds.',
            style: AppType.body(c.inkFaint, size: 12, height: 1.5),
          ),
          const SizedBox(height: Insets.md),
          AppButton(
            key: const ValueKey('ask-cancel'),
            label: 'Cancel',
            icon: Icons.close_rounded,
            dense: true,
            onPressed: AppScope.read(context).cancelAsk,
          ),
        ],
      ),
    );
  }
}

class _AskFailed extends StatelessWidget {
  const _AskFailed({required this.failure, required this.request, required this.startedAt});

  final MizanApiFailure failure;
  final AskRequest? request;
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
      key: const ValueKey('ask-error'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Callout(
            tone: cancelled ? CalloutTone.info : CalloutTone.danger,
            title: f.title,
            text: f.explanation,
          ),
          if (f.detail != null && f.detail!.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Text(
              f.statusCode == null ? 'Details' : 'Backend said (HTTP ${f.statusCode})',
              style: AppType.body(c.inkFaint, size: 11.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            RawTextBlock(key: const ValueKey('ask-error-detail'), text: f.detail!),
          ],
          if (r != null && started != null) ...[
            const SizedBox(height: Insets.sm),
            Text(
              '${r.ticker} · as of ${Dates.long(r.asOf)} · asked ${_stamp(started)}',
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
                  key: const ValueKey('ask-retry'),
                  label: 'Try again',
                  tone: ButtonTone.primary,
                  icon: Icons.refresh_rounded,
                  dense: true,
                  onPressed: () => app.ask(r),
                ),
              AppButton(
                label: 'Clear',
                tone: ButtonTone.ghost,
                dense: true,
                onPressed: app.clearAsk,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AskAnswer extends StatelessWidget {
  const _AskAnswer({required this.result, required this.startedAt, required this.finishedAt});

  final AskResult result;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final r = result;
    final asOf = _asOfLabel(r.asOf);
    final started = startedAt;
    final source = 'Answered by ${r.model.isEmpty ? 'the model' : r.model} through the agent backend'
        '${app.agentApiUrl == null ? '' : ' at ${app.agentApiUrl}'}'
        '${started == null ? '' : ', asked ${_stamp(started)}'}. Evidence as of $asOf.';

    return Column(
      key: const ValueKey('ask-answer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          accent: r.insufficientEvidence ? c.caution : c.jade,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Answer'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Tag(r.ticker, color: c.ink, icon: Icons.show_chart_rounded, dense: true),
                  Tag('As of $asOf', color: c.inkMuted, icon: Icons.event_outlined, dense: true),
                  if (r.model.isNotEmpty)
                    Tag(r.model, color: c.lapis, icon: Icons.memory_rounded, dense: true,
                        tooltip: 'The model the backend used for this answer.'),
                  Tag('${r.claims.length} claims · ${r.evidence.length} evidence',
                      color: c.inkMuted, dense: true),
                ],
              ),
              const SizedBox(height: Insets.md),
              if (r.insufficientEvidence) ...[
                Callout(
                  key: const ValueKey('ask-insufficient'),
                  tone: CalloutTone.warn,
                  title: 'Not enough evidence',
                  text: 'The backend found too little evidence for ${r.ticker} as of $asOf to '
                      'answer, and says so instead of guessing. Nothing here is a recommendation.',
                ),
                if (r.answer.trim().isNotEmpty) ...[
                  const SizedBox(height: Insets.sm),
                  Text('What the backend said',
                      style: AppType.body(c.inkFaint, size: 11.5, weight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  SelectableText(r.answer, style: AppType.body(c.inkMuted, size: 13.5, height: 1.6)),
                ],
              ] else
                SelectableText(
                  r.answer.trim().isEmpty ? '(The backend sent an empty answer.)' : r.answer,
                  key: const ValueKey('ask-answer-text'),
                  style: AppType.body(c.ink, size: 15, height: 1.6, weight: FontWeight.w500),
                ),
              const SizedBox(height: Insets.md),
              Text(source, style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
            ],
          ),
        ),
        if (r.claims.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          _Claims(result: r),
        ],
        if (r.evidence.isNotEmpty || r.citedIds.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          _EvidenceList(result: r),
        ],
        const SizedBox(height: Insets.md),
        _RunDetails(result: r, startedAt: startedAt, finishedAt: finishedAt),
      ],
    );
  }
}

class _Claims extends StatelessWidget {
  const _Claims({required this.result});

  final AskResult result;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final r = result;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Claims',
            eyebrow: '${r.claims.length} claims',
            subtitle: 'Each claim and the evidence it cites. Tap an id to read that evidence.',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          for (final (i, claim) in r.claims.indexed)
            Padding(
              key: ValueKey('ask-claim-$i'),
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 19,
                    height: 19,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(color: c.jadeSoft, borderRadius: BorderRadius.circular(5)),
                    alignment: Alignment.center,
                    child: Text('${i + 1}', style: AppType.mono(c.jade, size: 10, weight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(claim.text, style: AppType.body(c.ink, size: 13.5, height: 1.55)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (claim.evidenceIds.isEmpty)
                              Tag('No evidence cited', dense: true, color: c.caution,
                                  icon: Icons.warning_amber_rounded),
                            for (final id in claim.evidenceIds)
                              _EvidenceChip(
                                key: ValueKey('ask-ev-$i-$id'),
                                id: id,
                                item: r.evidenceById(id),
                                asOf: r.asOf,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A cited id. Tapping it opens the evidence; an id the backend cited but did
/// not return is marked as missing rather than hidden.
class _EvidenceChip extends StatelessWidget {
  const _EvidenceChip({super.key, required this.id, required this.item, required this.asOf});

  final String id;
  final EvidenceItem? item;
  final String asOf;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final e = item;
    final label = e == null ? '$id · missing' : '$id · ${e.type.isEmpty ? 'evidence' : e.type}';
    return Pressable(
      onTap: () => showEvidenceDialog(context, id: id, item: e, asOf: asOf),
      semanticLabel: e == null ? 'Evidence $id, not returned by the backend' : 'Open evidence $id',
      child: Tag(
        label,
        dense: true,
        color: e == null ? c.negative : c.lapis,
        icon: e == null ? Icons.link_off_rounded : Icons.description_outlined,
      ),
    );
  }
}

/// Shows one piece of evidence: id, type, source, date and the text.
Future<void> showEvidenceDialog(
  BuildContext context, {
  required String id,
  required EvidenceItem? item,
  required String asOf,
}) {
  final c = context.palette;
  return showDialog<void>(
    context: context,
    barrierColor: c.overlay,
    builder: (context) {
      final e = item;
      return Dialog(
        key: const ValueKey('evidence-dialog'),
        backgroundColor: c.surface,
        insetPadding: const EdgeInsets.all(Insets.md),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corners.lg),
          side: BorderSide(color: c.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Insets.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Eyebrow('Evidence $id')),
                    IconButton(
                      tooltip: 'Close',
                      icon: Icon(Icons.close_rounded, size: 18, color: c.inkFaint),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                if (e == null)
                  Callout(
                    tone: CalloutTone.danger,
                    title: 'Not in the evidence returned',
                    text: 'The answer cites $id, but the backend did not return any evidence with '
                        'that id for this question. Treat the claim as unsupported.',
                  )
                else ...[
                  DetailRow(label: 'Type', value: e.type.isEmpty ? '—' : e.type),
                  DetailRow(label: 'Source', value: e.source.isEmpty ? '—' : e.source),
                  DetailRow(
                    label: 'Date',
                    value: e.dateValue == null
                        ? (e.date.isEmpty ? '—' : e.date)
                        : Dates.long(e.dateValue!),
                  ),
                  DetailRow(label: 'Ticker', value: e.ticker.isEmpty ? '—' : e.ticker, mono: true),
                  DetailRow(label: 'Id', value: e.id, mono: true),
                  const SizedBox(height: Insets.sm),
                  RawTextBlock(text: e.text),
                  const SizedBox(height: Insets.sm),
                  Text(
                    'Retrieved by the agent backend for a question as of ${_asOfLabel(asOf)}.',
                    style: AppType.body(c.inkFaint, size: 11.5),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _EvidenceList extends StatelessWidget {
  const _EvidenceList({required this.result});

  final AskResult result;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final r = result;
    final cited = r.citedIds.toSet();
    final missing = [for (final id in r.citedIds) if (r.evidenceById(id) == null) id];

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: 'Evidence',
            eyebrow: '${r.evidence.length} items',
            subtitle: 'What the backend retrieved for this question, as of ${_asOfLabel(r.asOf)}. '
                'Marked items are cited by the answer.',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          for (final e in r.evidence)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: HoverCard(
                key: ValueKey('ask-evidence-${e.id}'),
                onTap: () => showEvidenceDialog(context, id: e.id, item: e, asOf: r.asOf),
                semanticLabel: 'Evidence ${e.id}, ${e.type}, ${e.source}, ${e.date}',
                accent: cited.contains(e.id) ? c.jade : null,
                padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(e.id, style: AppType.mono(c.inkFaint, size: 11, weight: FontWeight.w700)),
                        if (e.type.isNotEmpty) Tag(e.type, dense: true, color: c.lapis),
                        Text(
                          [
                            if (e.source.isNotEmpty) e.source,
                            if (e.date.isNotEmpty)
                              e.dateValue == null ? e.date : Dates.long(e.dateValue!),
                          ].join(' · '),
                          style: AppType.body(c.inkFaint, size: 11.5),
                        ),
                        if (cited.contains(e.id))
                          Tag('Cited', dense: true, color: c.jade)
                        else
                          Tag('Not cited', dense: true, color: c.inkFaint, filled: false),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      e.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(c.inkMuted, size: 12.5, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          if (missing.isNotEmpty)
            Callout(
              key: const ValueKey('ask-missing-evidence'),
              tone: CalloutTone.danger,
              dense: true,
              title: 'Cited but not returned',
              text: 'The answer cites ${missing.join(', ')}, which the backend did not return.',
            ),
        ],
      ),
    );
  }
}

/// The run's numbers, each saying who measured it and when.
class _RunDetails extends StatelessWidget {
  const _RunDetails({required this.result, required this.startedAt, required this.finishedAt});

  final AskResult result;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final r = result;
    final started = startedAt;
    final finished = finishedAt;
    const backend = 'Reported by the backend for this request.';
    const local = 'Measured by this app\'s clock.';
    String ms(double v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1)} s' : '${v.round()} ms';

    return Panel(
      key: const ValueKey('ask-run-details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            title: 'Run details',
            eyebrow: 'This request',
            subtitle: started == null
                ? 'From the backend\'s reply.'
                : 'Asked ${_stamp(started)}; numbers from the backend\'s reply unless marked.',
            size: 19,
          ),
          const SizedBox(height: Insets.sm),
          DetailRow(label: 'Model', value: r.model.isEmpty ? '—' : r.model, mono: true, help: backend),
          DetailRow(label: 'Ticker', value: r.ticker, mono: true, help: backend),
          DetailRow(label: 'As of', value: _asOfLabel(r.asOf), help: backend),
          if (started != null) DetailRow(label: 'Asked at', value: _stamp(started), help: local),
          if (started != null && finished != null)
            DetailRow(
              label: 'Total wait',
              value: '${(finished.difference(started).inMilliseconds / 1000).toStringAsFixed(1)} s',
              help: local,
            ),
          if (r.timings.retrievalMs != null)
            DetailRow(label: 'Retrieval time', value: ms(r.timings.retrievalMs!), mono: true, help: backend),
          if (r.timings.modelMs != null)
            DetailRow(label: 'Model time', value: ms(r.timings.modelMs!), mono: true, help: backend),
          if (r.tokensPerSecond != null)
            DetailRow(
              label: 'Speed',
              value: '${r.tokensPerSecond!.toStringAsFixed(1)} tokens/s',
              mono: true,
              help: backend,
            ),
          if (r.promptTokens != null || r.completionTokens != null)
            DetailRow(
              label: 'Tokens in / out',
              value: '${r.promptTokens ?? '—'} / ${r.completionTokens ?? '—'}',
              mono: true,
              help: backend,
            ),
          if (r.contextSummary != null)
            DetailRow(label: 'Context', value: r.contextSummary!, mono: true, help: backend),
          if (r.attempts != null)
            DetailRow(
              label: 'Attempts',
              value: '${r.attempts}',
              mono: true,
              help: 'How many model runs the backend needed for an accepted answer.',
            ),
          if (app.agentApiUrl != null)
            DetailRow(label: 'Backend', value: '${app.agentApiUrl}', mono: true),
        ],
      ),
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String _time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

/// "16 Oct 2026, 09:30".
String _stamp(DateTime d) => '${Dates.long(d)}, ${_time(d)}';

/// The backend's `as_of` as "01 Sep 2026", or as sent if it is not a date.
String _asOfLabel(String asOf) {
  final d = DateTime.tryParse(asOf);
  return d == null ? asOf : Dates.long(d);
}
