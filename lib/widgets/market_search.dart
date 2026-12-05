import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';
import 'entry_form.dart';

/// ---------------------------------------------------------------------------
/// Market data search (D16): the cheap bar. Prices, announcements and results
/// come from the debate service's dated snapshot, laid out by its code with
/// an evidence id on every row; a model (the one picked under AI models)
/// only writes a short answer over them, and its own background knowledge is
/// shown apart, labelled as not from our data.
///
/// A question that asks what to do ("should I sell OGDC?") is not answered
/// here: the debate service says it is an analysis and this section offers
/// to send it to the debate below, which runs the faithfulness checks.
/// Everything goes through `AppState`; nothing here talks to the network.
/// ---------------------------------------------------------------------------

class MarketSearchSection extends StatefulWidget {
  const MarketSearchSection({super.key});

  @override
  State<MarketSearchSection> createState() => _MarketSearchSectionState();
}

class _MarketSearchSectionState extends State<MarketSearchSection> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  final _asOf = TextEditingController();
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final last = AppScope.read(context).lookupRequest;
    _text.text = last?.text ?? '';
    _asOf.text = last?.asOf == null ? '' : formatDay(last!.asOf!);
  }

  @override
  void dispose() {
    _text.dispose();
    _asOf.dispose();
    super.dispose();
  }

  void _submit() {
    final app = AppScope.read(context);
    if (app.isLookingUp) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    app.runLookup(LookupRequest(text: _text.text, asOf: _asOf.text.trim().isEmpty ? null : parseDay(_asOf.text)));
  }

  String? _validateAsOf(String? v) {
    if ((v ?? '').trim().isEmpty) return null;
    final base = validateDay(v);
    if (base != null) return base;
    if (parseDay(v)!.isAfter(AppScope.read(context).agentToday)) return 'Pick today or an earlier date.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final compact = Breakpoints.isCompact(context);
    final running = app.isLookingUp;

    return Column(
      key: const ValueKey('market-search'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Eyebrow('Agents · market data')),
                const SizedBox(height: 10),
                Text(
                  'Look up prices and filings',
                  textAlign: TextAlign.center,
                  style: AppType.title(c.ink, size: compact ? 20 : 24),
                ),
                const SizedBox(height: 8),
                Text(
                  'Quick answers from the dated data: closing prices, highs and lows, announcements '
                  'and results. For "should I buy, sell or hold" use the analysis below; questions '
                  'like that typed here are sent there.',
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
                        FieldPair(
                          first: EntryField(
                            key: const ValueKey('lookup-text'),
                            controller: _text,
                            label: 'Market data question',
                            hint: 'e.g. OGDC closing price last 5 days',
                            validator: (v) {
                              final t = (v ?? '').trim();
                              if (t.isEmpty) return 'Type a question that names a stock.';
                              if (t.length > 500) return 'Keep it under 500 characters.';
                              return null;
                            },
                          ),
                          second: EntryField(
                            key: const ValueKey('lookup-as-of'),
                            controller: _asOf,
                            label: 'As of (optional)',
                            hint: 'YYYY-MM-DD',
                            help: 'Empty: the newest date in the data.',
                            validator: _validateAsOf,
                          ),
                        ),
                        const SizedBox(height: Insets.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const ValueKey('lookup-submit'),
                              label: running ? 'Looking up…' : 'Look up',
                              tone: ButtonTone.primary,
                              icon: Icons.search_rounded,
                              onPressed: running ? null : _submit,
                            ),
                            Text(
                              'One short ${app.modelBackend.label} model call, or none. Prices and dates '
                              'come from the data, not the model.',
                              key: const ValueKey('lookup-backend-note'),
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
        const SizedBox(height: Insets.md),
        AnimatedSwitcher(
          duration: context.motion(Motion.quick),
          child: KeyedSubtree(
            key: ValueKey('lookup-state-${app.lookupStatus.name}-${app.lookupStartedAt}'),
            child: switch (app.lookupStatus) {
              SearchStatus.idle => const SizedBox.shrink(),
              SearchStatus.running => _LookupRunning(request: app.lookupRequest!),
              SearchStatus.redirected => _Redirect(result: app.lookupResult!, request: app.lookupRequest!),
              SearchStatus.failed => _LookupFailed(failure: app.lookupFailure!, request: app.lookupRequest),
              SearchStatus.done => LookupView(result: app.lookupResult!, notice: app.lookupNotice),
            },
          ),
        ),
      ],
    );
  }
}

class _LookupRunning extends StatelessWidget {
  const _LookupRunning({required this.request});

  final LookupRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      key: const ValueKey('lookup-running'),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.lapis),
          ),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(
              'Looking up "${request.text}"…',
              style: AppType.body(c.inkMuted, size: 13),
            ),
          ),
          AppButton(
            key: const ValueKey('lookup-cancel'),
            label: 'Cancel',
            tone: ButtonTone.ghost,
            dense: true,
            onPressed: AppScope.read(context).cancelLookup,
          ),
        ],
      ),
    );
  }
}

/// The question reads as an analysis: offer the debate (several model
/// calls, so it waits for a click) or the data anyway.
class _Redirect extends StatelessWidget {
  const _Redirect({required this.result, required this.request});

  final LookupResult result;
  final LookupRequest request;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.read(context);
    final c = context.palette;
    final stock = request.ticker ?? (result.route.tickers.isEmpty ? null : result.route.tickers.first);
    return Panel(
      key: const ValueKey('lookup-redirect'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Callout(
            tone: CalloutTone.info,
            title: 'This is an analysis question',
            text: '${result.route.reason} Nothing was looked up and no model was called.',
          ),
          const SizedBox(height: Insets.sm),
          Text(
            stock == null
                ? 'The analysis runs a debate on one stock: you will be asked which.'
                : 'The analysis runs a bull / bear / judge debate on $stock with the faithfulness '
                    'checks (several model calls).',
            style: AppType.body(c.inkFaint, size: 12),
          ),
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              AppButton(
                key: const ValueKey('lookup-send-analysis'),
                label: 'Send to analysis',
                tone: ButtonTone.primary,
                icon: Icons.gavel_rounded,
                dense: true,
                onPressed: app.isDebating ? null : app.sendLookupToAnalysis,
              ),
              AppButton(
                key: const ValueKey('lookup-force'),
                label: 'Answer from data anyway',
                tone: ButtonTone.ghost,
                dense: true,
                onPressed: app.answerLookupAnyway,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LookupFailed extends StatelessWidget {
  const _LookupFailed({required this.failure, required this.request});

  final MizanApiFailure failure;
  final LookupRequest? request;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = AppScope.read(context);
    final f = failure;
    final r = request;
    final cancelled = f.kind == MizanFailureKind.cancelled;
    return Panel(
      key: const ValueKey('lookup-error'),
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
            RawTextBlock(key: const ValueKey('lookup-error-detail'), text: f.detail!),
          ],
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (r != null && r.problem == null && f.kind != MizanFailureKind.notConfigured)
                AppButton(
                  key: const ValueKey('lookup-retry'),
                  label: 'Try again',
                  tone: ButtonTone.primary,
                  icon: Icons.refresh_rounded,
                  dense: true,
                  onPressed: () => app.runLookup(r),
                ),
              AppButton(label: 'Clear', tone: ButtonTone.ghost, dense: true, onPressed: app.clearLookup),
            ],
          ),
        ],
      ),
    );
  }
}

/// One market-data answer: warning, the code-built summary, the price table
/// (dated, sourced, with ids), the model's answer with each claim's ids
/// (unbacked ones marked), the model's own knowledge apart, and the items.
class LookupView extends StatelessWidget {
  const LookupView({super.key, required this.result, this.notice});

  final LookupResult result;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final r = result;
    final asOf = DateTime.tryParse(r.asOf);
    final head = TextStyle(color: c.inkFaint, fontSize: 11.5, fontWeight: FontWeight.w600);

    return Panel(
      key: const ValueKey('lookup-result'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            Callout(key: const ValueKey('lookup-notice'), tone: CalloutTone.info, text: notice!, dense: true),
            const SizedBox(height: Insets.sm),
          ],
          Callout(
            key: const ValueKey('lookup-warning'),
            tone: CalloutTone.warn,
            title: 'AI, not advice',
            text: r.warning,
            dense: true,
          ),
          const SizedBox(height: Insets.md),
          Text(
            '${r.ticker}${r.company.isEmpty ? '' : ' · ${r.company}'}',
            style: AppType.title(c.ink, size: 18),
          ),
          const SizedBox(height: 4),
          Text(
            'As of ${asOf == null ? r.asOf : Dates.long(asOf)} · last ${r.windowDays} trading days in the data',
            key: const ValueKey('lookup-as-of-line'),
            style: AppType.body(c.inkFaint, size: 12),
          ),
          const SizedBox(height: Insets.md),
          Text('From the data', style: head),
          const SizedBox(height: 5),
          Text(r.summary, key: const ValueKey('lookup-summary'), style: AppType.body(c.ink, size: 13.5, height: 1.5)),
          if (r.prices.isNotEmpty) ...[
            const SizedBox(height: Insets.md),
            _PriceTable(rows: r.prices),
          ],
          const SizedBox(height: Insets.md),
          const Hairline(),
          const SizedBox(height: Insets.md),
          if (r.answer != null) ...[
            Text('Model answer', style: head),
            const SizedBox(height: 5),
            Text(r.answer!, key: const ValueKey('lookup-answer'), style: AppType.body(c.ink, size: 13.5, height: 1.5)),
            if (r.insufficientData) ...[
              const SizedBox(height: 6),
              Tag('The model said the data is not enough', dense: true, color: c.caution),
            ],
            for (final cl in r.claims) ...[
              const SizedBox(height: 6),
              _ClaimLine(claim: cl),
            ],
          ] else
            Text(
              r.modelNote.isEmpty ? 'No model answer.' : r.modelNote,
              key: const ValueKey('lookup-model-note'),
              style: AppType.body(c.inkMuted, size: 12.5, height: 1.45),
            ),
          if (r.generalKnowledge.isNotEmpty) ...[
            const SizedBox(height: Insets.md),
            Container(
              key: const ValueKey('lookup-model-knowledge'),
              padding: const EdgeInsets.all(Insets.sm),
              decoration: BoxDecoration(
                color: c.caution.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(Corners.md),
                border: Border.all(color: c.caution.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Model knowledge, not from our data', style: head.copyWith(color: c.caution)),
                  const SizedBox(height: 5),
                  for (final g in r.generalKnowledge)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('• $g', style: AppType.body(c.ink, size: 12.5, height: 1.45)),
                    ),
                  if (r.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(r.note, style: AppType.body(c.inkFaint, size: 11, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
          if (r.items.isNotEmpty) ...[
            const SizedBox(height: Insets.md),
            Text('Announcements and results in the window', style: head),
            const SizedBox(height: 5),
            for (final i in r.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${i.date} · ${i.kind} · ${i.source} [${i.id}]: ${i.text}',
                  style: AppType.body(c.inkMuted, size: 12, height: 1.45),
                ),
              ),
          ],
          const SizedBox(height: Insets.sm),
          Text(
            r.answer == null
                ? 'Facts by the debate service\'s code; no model.'
                : 'Answer by ${r.provider}${r.model.isEmpty ? '' : ' · ${r.model}'}; facts by the debate service\'s code.',
            key: const ValueKey('lookup-provider'),
            style: AppType.mono(c.inkFaint, size: 11),
          ),
        ],
      ),
    );
  }
}

class _ClaimLine extends StatelessWidget {
  const _ClaimLine({required this.claim});

  final LookupClaim claim;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('• ${claim.text}', style: AppType.body(c.inkMuted, size: 12.5, height: 1.45)),
        for (final id in claim.evidenceIds) Tag(id, dense: true, color: c.lapis),
        for (final id in claim.unverifiedIds)
          Tag('Not in the data: $id', dense: true, color: c.negative, icon: Icons.warning_amber_rounded),
        if (claim.evidenceIds.isEmpty && claim.unverifiedIds.isEmpty)
          Tag('No evidence cited', dense: true, color: c.caution, icon: Icons.warning_amber_rounded),
      ],
    );
  }
}

class _PriceTable extends StatelessWidget {
  const _PriceTable({required this.rows});

  final List<PriceRow> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    String n(double? v) => v == null ? '–' : v.toStringAsFixed(2);
    String vol(double? v) => v == null ? '–' : Money.compact(v, decimals: 1);
    final head = AppType.body(c.inkFaint, size: 11, weight: FontWeight.w600);
    final cell = AppType.mono(c.ink, size: 11.5);
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: w);
    final sources = {for (final r in rows) r.source}.join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          key: const ValueKey('lookup-prices'),
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            children: [
              TableRow(
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.hairline))),
                children: [for (final h in ['Date', 'Open', 'High', 'Low', 'Close', 'Volume', 'Id']) pad(Text(h, style: head))],
              ),
              for (final r in rows)
                TableRow(children: [
                  pad(Text(r.date, style: cell)),
                  pad(Text(n(r.open), style: cell)),
                  pad(Text(n(r.high), style: cell)),
                  pad(Text(n(r.low), style: cell)),
                  pad(Text(n(r.close), style: cell)),
                  pad(Text(vol(r.volume), style: cell)),
                  pad(Text(r.id, style: AppType.mono(c.inkFaint, size: 11))),
                ]),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text('PKR per share. Source: $sources.', style: AppType.body(c.inkFaint, size: 11)),
      ],
    );
  }
}
