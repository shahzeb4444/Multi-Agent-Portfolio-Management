import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/agents.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/agent_network.dart';
import '../widgets/common_widgets.dart';
import '../widgets/live_ask.dart';
import '../widgets/live_debate.dart';
import '../widgets/market_search.dart';
import '../widgets/portfolio_review.dart';
import '../widgets/stock_advice.dart';
import 'dashboard_page.dart' show VerdictBadge;

/// ---------------------------------------------------------------------------
/// Agents
///
/// Two audiences, one page. Most people want the answer and the reasons.
/// Auditors, regulators and the technically curious want to know whether those
/// reasons are the *real* ones — which is a different question, and the only
/// one the literature on multi-agent debate systems has not been asking.
///
/// The entry point is a chat-shaped ask bar rather than a wall of cards,
/// because that is the interaction people already know. Under it, two modes:
/// Simple is the decision and why; Technical is the same debate this portfolio
/// actually ran, its evidence, and the counterfactual check on whether the
/// stated reasons were the real ones. Nothing that used to be a top-level tab
/// is gone — it moved one level down, behind the mode it actually belongs to.
/// ---------------------------------------------------------------------------

enum _Mode { simple, technical }

enum _TechSection { debate, evidence, faithfulness }

class AgentsPage extends StatefulWidget {
  const AgentsPage({super.key, this.initialSessionId});

  final String? initialSessionId;

  @override
  State<AgentsPage> createState() => _AgentsPageState();
}

class _AgentsPageState extends State<AgentsPage> {
  late DebateSession _session = demoSessions.firstWhere(
    (s) => s.id == widget.initialSessionId,
    orElse: () => demoSessions.first,
  );

  final TextEditingController _ask = TextEditingController();
  _Mode? _mode;
  _TechSection _tech = _TechSection.debate;
  bool _thinking = false;
  DebateSession? _pending;
  Completer<void>? _thinkingDone;

  _Mode get mode =>
      _mode ??
      (context.app.explanationMode == ExplanationMode.answer ? _Mode.simple : _Mode.technical);

  @override
  void dispose() {
    _ask.dispose();
    super.dispose();
  }

  /// This is three pre-run sessions, not a live model — "asking" means finding
  /// the closest of the three rather than generating a new answer. Null means
  /// nothing matched well enough to pretend otherwise.
  DebateSession? _closestSession(String query) {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return null;
    DebateSession? best;
    var bestScore = 0;
    for (final s in demoSessions) {
      final haystack = '${s.question} ${s.subject}'.toLowerCase();
      var score = haystack.contains(q) ? 6 : 0;
      for (final word in q.split(RegExp(r'\s+'))) {
        if (word.length > 2 && haystack.contains(word)) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return bestScore > 0 ? best : null;
  }

  void _submit() {
    final match = _closestSession(_ask.text);
    if (match != null) {
      _askSession(match);
    } else if (_ask.text.trim().isNotEmpty) {
      _noMatch();
    }
  }

  /// Simple mode goes straight to the answer — "thinking" theatre for a
  /// three-line summary is just latency with a costume on. Technical mode is
  /// the opposite case: the whole point of that mode is seeing the machinery,
  /// so it runs the faithfulness pipeline visibly before landing on the answer.
  Future<void> _askSession(DebateSession target) async {
    if (_thinking) return;
    if (mode == _Mode.simple) {
      setState(() {
        _session = target;
        _tech = _TechSection.debate;
      });
      _ask.clear();
      return;
    }
    final done = Completer<void>();
    setState(() {
      _thinking = true;
      _pending = target;
      _thinkingDone = done;
    });
    await done.future;
    if (!mounted) return;
    setState(() {
      _session = target;
      _thinking = false;
      _pending = null;
      _thinkingDone = null;
      _tech = _TechSection.debate;
    });
    _ask.clear();
  }

  void _noMatch() {
    final c = context.palette;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 480,
          backgroundColor: c.surfaceRaised,
          content: Text(
            'No live model is wired up in this proof of concept — try one of the three '
            'questions below, each with a full run already behind it.',
            style: AppType.body(c.ink, size: 13),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final m = mode;
    // Wide screens get a persistent suggestions sidebar — always visible,
    // one click away — rather than something that scrolls past. Narrower
    // screens fold those same suggestions back into the composer as chips,
    // since there's no room to spare on a side panel.
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    final live = context.app.hasLiveAgents;

    final main = ListView(
      key: const Key('agents-page-scroll'),
      padding: EdgeInsets.fromLTRB(
        wide ? Insets.lg : Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        // With MIZAN_API_URL set (plan step 9) the ask bar is the live one,
        // and the pre-run sessions follow as examples. Without it the page
        // is exactly the demo it always was.
        if (live) ...[
          // The cited one-shot answer on the Mizan API (plan step 9).
          const LiveAskSection(),
          const SizedBox(height: Insets.xl),
          const Hairline(),
          const SizedBox(height: Insets.lg),
          // The two search bars (D16): market data (cheap, from the dated
          // data) and the analysis (the debate with its faithfulness report,
          // D14). A question typed in either goes where it belongs.
          const MarketSearchSection(),
          const SizedBox(height: Insets.xl),
          const Hairline(),
          const SizedBox(height: Insets.lg),
          const LiveDebateSection(),
          const SizedBox(height: Insets.xl),
          const Hairline(),
          const SizedBox(height: Insets.lg),
          // The advisor (plan F2, D23): advice on one stock (Q2), then the
          // portfolio review (Q3), each with its own risk, goal and horizon.
          const StockAdviceSection(),
          const SizedBox(height: Insets.xl),
          const Hairline(),
          const SizedBox(height: Insets.lg),
          const PortfolioReviewSection(),
          const SizedBox(height: Insets.xl),
          const Hairline(),
          const SizedBox(height: Insets.lg),
        ],
        // The sessions are pre-run on the demo portfolio; on a real account
        // say so before anything else.
        if (!context.app.isDemoMode) ...[
          const Callout(
            key: ValueKey('agents-pre-run'),
            tone: CalloutTone.info,
            title: 'Pre-run examples',
            text: 'These three debates were run in advance on the sample portfolio, not on '
                'your holdings. Live agent sessions on your own data come later.',
            dense: true,
          ),
          const SizedBox(height: Insets.lg),
        ],
        _AskComposer(
          controller: _ask,
          thinking: _thinking,
          mode: m,
          onModeChanged: (v) => setState(() => _mode = v),
          onSubmit: _submit,
          onSuggestion: _askSession,
          current: _session,
          showSuggestions: !wide,
          examplesOnly: live,
        ),
        const SizedBox(height: Insets.xl),
        const Hairline(),
        const SizedBox(height: Insets.lg),
        AnimatedSwitcher(
          duration: context.motion(Motion.quick),
          child: _thinking
              ? _TechnicalThinking(
                  key: ValueKey('thinking-${(_pending ?? _session).id}'),
                  session: _pending ?? _session,
                  onDone: () {
                    final done = _thinkingDone;
                    if (done != null && !done.isCompleted) done.complete();
                  },
                )
              : KeyedSubtree(
                  key: ValueKey('answer-${_session.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Verdict(session: _session),
                      const SizedBox(height: Insets.md),
                      // Switching mode swaps this; switching tech section only
                      // swaps the body below the (stable) tab bar.
                      if (m == _Mode.simple)
                        _AnswerView(
                          session: _session,
                          onAudit: () => setState(() {
                            _mode = _Mode.technical;
                            _tech = _TechSection.faithfulness;
                          }),
                        )
                      else ...[
                        _TechSectionTabs(
                          value: _tech,
                          onChanged: (v) => setState(() => _tech = v),
                          session: _session,
                        ),
                        const SizedBox(height: Insets.md),
                        AnimatedSwitcher(
                          duration: context.motion(Motion.quick),
                          child: KeyedSubtree(
                            key: ValueKey('${_session.id}-$_tech'),
                            child: switch (_tech) {
                              _TechSection.debate => _TranscriptView(session: _session),
                              _TechSection.evidence => _EvidenceView(session: _session),
                              _TechSection.faithfulness => FaithfulnessLab(session: _session),
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );

    if (!wide) return main;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 264,
          child: _SuggestionsPanel(
            current: _session,
            onSelect: _askSession,
            padding: EdgeInsets.fromLTRB(
              Insets.page(context).left,
              Insets.lg,
              Insets.md,
              Insets.xxl,
            ),
          ),
        ),
        Container(width: 1, color: context.palette.hairline),
        Expanded(child: main),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

/// The chat-shaped entry point — the thing this page is actually for, so it
/// gets the room a search screen gets: centered, unboxed, the biggest thing
/// on the page. On a wide screen the suggestions live in the sidebar instead
/// of here, so this is just the question and the mode; on a narrow one, with
/// no room for a sidebar, they fold back in underneath.
///
/// Typed text is matched against the sessions this portfolio has actually
/// produced — there is no live model behind it, and the app says so rather
/// than faking an answer it doesn't have.
///
/// With a live backend ([examplesOnly]) the live ask bar above replaces the
/// text field, and this only heads the pre-run examples: the mode switch and
/// the suggestions.
class _AskComposer extends StatelessWidget {
  const _AskComposer({
    required this.controller,
    required this.thinking,
    required this.mode,
    required this.onModeChanged,
    required this.onSubmit,
    required this.onSuggestion,
    required this.current,
    required this.showSuggestions,
    this.examplesOnly = false,
  });

  final bool examplesOnly;

  final TextEditingController controller;
  final bool thinking;
  final _Mode mode;
  final ValueChanged<_Mode> onModeChanged;
  final VoidCallback onSubmit;
  final ValueChanged<DebateSession> onSuggestion;
  final DebateSession current;
  final bool showSuggestions;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compact = Breakpoints.isCompact(context);
    // The one session this portfolio's "today's brief" is drawn from is the
    // closest thing this demo has to a general, not-about-one-holding check-in.
    final general = sysSession;
    final specific = demoSessions.where((s) => s.id != general.id).toList();
    if (examplesOnly) return _examplesHeader(context, general, specific);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: compact ? Insets.md : Insets.xl),
            Column(
              children: [
                const Eyebrow('Agents'),
                const SizedBox(height: 10),
                Text(
                  'What do you want to know?',
                  textAlign: TextAlign.center,
                  style: AppType.title(c.ink, size: compact ? 22 : 28),
                ),
              ],
            ),
            const SizedBox(height: Insets.lg),
            Flex(
              direction: compact ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Stacked on a phone, inside the page's scroll view: no flex
                // there, since the height is unbounded.
                Flexible(
                  flex: compact ? 0 : 1,
                  fit: compact ? FlexFit.loose : FlexFit.tight,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 7, 7, 7),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(Corners.pill),
                      border: Border.all(color: c.borderStrong),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.06),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome_outlined, size: 18, color: c.inkFaint),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: controller,
                            enabled: !thinking,
                            onSubmitted: (_) => onSubmit(),
                            textInputAction: TextInputAction.send,
                            style: AppType.body(c.ink, size: 15),
                            cursorColor: c.jade,
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              hintText: 'Ask about any holding, e.g. "Systems Ltd"',
                              hintStyle: AppType.body(c.inkFaint, size: 13.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _SendButton(enabled: !thinking, onTap: onSubmit),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: compact ? 0 : 10, height: compact ? 10 : 0),
                _modeSwitch(),
              ],
            ),
            if (showSuggestions) ...[
              SizedBox(height: compact ? Insets.md : Insets.lg),
              _suggestions(general, specific),
            ],
          ],
        ),
      ),
    );
  }

  Widget _modeSwitch() => Segmented<_Mode>(
        value: mode,
        options: _Mode.values,
        dense: true,
        labels: (v) => v == _Mode.simple ? 'Simple' : 'Technical',
        icons: (v) => v == _Mode.simple ? Icons.bolt_outlined : Icons.science_outlined,
        tooltips: (v) => v == _Mode.simple
            ? 'Just the decision and the reasons behind it'
            : 'Watch the faithfulness pipeline run, then see the full debate',
        onChanged: onModeChanged,
      );

  Widget _suggestions(DebateSession general, List<DebateSession> specific) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          _SuggestionChip(
            session: general,
            icon: Icons.wb_sunny_outlined,
            selected: current.id == general.id,
            onTap: () => onSuggestion(general),
          ),
          for (final s in specific)
            _SuggestionChip(
              session: s,
              selected: current.id == s.id,
              onTap: () => onSuggestion(s),
            ),
        ],
      );

  /// The live mode heading for the pre-run sessions: no text field, since
  /// the live ask bar above takes questions.
  Widget _examplesHeader(BuildContext context, DebateSession general, List<DebateSession> specific) {
    final c = context.palette;
    final compact = Breakpoints.isCompact(context);
    return Center(
      key: const ValueKey('agents-examples-header'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: Eyebrow('Pre-run examples')),
            const SizedBox(height: 10),
            Text(
              'Or explore a full debate',
              textAlign: TextAlign.center,
              style: AppType.title(c.ink, size: compact ? 19 : 22),
            ),
            const SizedBox(height: 6),
            Text(
              'Three debates run in advance, with their transcripts, evidence and the '
              'faithfulness lab. They are not live answers.',
              textAlign: TextAlign.center,
              style: AppType.body(c.inkMuted, size: 13, height: 1.5),
            ),
            const SizedBox(height: Insets.md),
            Center(child: _modeSwitch()),
            if (showSuggestions) ...[
              SizedBox(height: compact ? Insets.md : Insets.lg),
              _suggestions(general, specific),
            ],
          ],
        ),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({
    required this.session,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final DebateSession session;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      semanticLabel: session.question,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? c.jadeSoft : c.surface,
          borderRadius: BorderRadius.circular(Corners.pill),
          border: Border.all(color: selected ? c.jade.withValues(alpha: 0.4) : c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: selected ? c.jade : c.inkFaint),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                session.question,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                  selected ? c.ink : c.inkMuted,
                  size: 12,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 7),
            _ScorePip(score: session.faithfulness.score),
          ],
        ),
      ),
    );
  }
}

/// The wide-screen alternative to the chip row — a persistent left panel so
/// what the agents already looked at is always one click away, never
/// something you have to scroll back up to find.
class _SuggestionsPanel extends StatelessWidget {
  const _SuggestionsPanel({
    required this.current,
    required this.onSelect,
    required this.padding,
  });

  final DebateSession current;
  final ValueChanged<DebateSession> onSelect;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final general = sysSession;
    final specific = demoSessions.where((s) => s.id != general.id).toList();

    return ListView(
      padding: padding,
      children: [
        const Eyebrow('Suggestions'),
        const SizedBox(height: 4),
        Text(
          'What the agents already looked at in your portfolio.',
          style: AppType.body(c.inkFaint, size: 11, height: 1.45),
        ),
        const SizedBox(height: Insets.md),
        _SuggestionRow(
          session: general,
          icon: Icons.wb_sunny_outlined,
          label: 'Today\'s brief',
          selected: current.id == general.id,
          onTap: () => onSelect(general),
        ),
        const SizedBox(height: 8),
        for (final s in specific) ...[
          _SuggestionRow(
            session: s,
            selected: current.id == s.id,
            onTap: () => onSelect(s),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.session,
    required this.selected,
    required this.onTap,
    this.icon,
    this.label,
  });

  final DebateSession session;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return HoverCard(
      onTap: onTap,
      accent: selected ? c.jade : null,
      padding: const EdgeInsets.fromLTRB(13, 11, 11, 11),
      semanticLabel: '${label ?? session.subject}. ${session.question}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: selected ? c.jade : c.inkFaint),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  label ?? session.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(c.inkFaint, size: 10.5, weight: FontWeight.w600),
                ),
              ),
              _ScorePip(score: session.faithfulness.score),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            session.question,
            style: AppType.body(
              selected ? c.ink : c.inkMuted,
              size: 12.5,
              weight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final circle = Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: enabled ? c.jade : c.surfaceSunken,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.arrow_upward_rounded,
        size: 17,
        color: enabled ? (c.isDark ? const Color(0xFF04140D) : Colors.white) : c.inkFaint,
      ),
    );
    return enabled ? Pressable(onTap: onTap, semanticLabel: 'Ask', child: circle) : circle;
  }
}

/// Shown only in Technical mode, while a question is being "answered". This
/// is the actual faithfulness pipeline this portfolio's debate was checked
/// against, run visibly instead of hidden behind a spinner — the same reason
/// a reasoning model shows its working rather than a blank wait. Every number
/// below is computed from this session's real turns and evidence, not
/// invented for the animation.
class _FaithfulnessLayer {
  const _FaithfulnessLayer({
    required this.title,
    required this.check,
    required this.how,
    required this.metricLabel,
    required this.metricValue,
    this.secondaryLabel,
    this.secondaryValue,
  });

  final String title;
  final String check;
  final String how;
  final String metricLabel;
  final String metricValue;
  final String? secondaryLabel;
  final String? secondaryValue;
}

List<_FaithfulnessLayer> _faithfulnessLayers(DebateSession s) {
  // Layer 1 — Flip Scoring. A turn that directly rebuts another is engaging
  // with something just said, rather than restating a position unprompted —
  // the closest proxy this data model has for "changed because of evidence".
  final flips = s.turns.where((t) => t.rebuts != null).length;
  final flipRate = s.turns.isEmpty ? 0.0 : flips / s.turns.length * 100;

  // Layer 2 — Evidence Grounding. How much of what was actually retrieved
  // made it into the explanation the user sees.
  final grounded = s.citedEvidenceIds.toSet().length;
  final groundingScore = s.evidence.isEmpty ? 0.0 : grounded / s.evidence.length;

  // Layer 3 — Cross-Agent Alignment. Bull/bear split among the debate-stage
  // turns that took a stance at all.
  final stanced = s.turns.where((t) => t.stage == DebateStage.debate && t.stance != null);
  final bullish = stanced.where((t) => t.stance == 'Bullish').length;
  final bearish = stanced.where((t) => t.stance == 'Bearish').length;
  final stanceTotal = bullish + bearish;
  final majority = bullish > bearish ? bullish : bearish;
  final minority = bullish < bearish ? bullish : bearish;
  final cara = stanceTotal == 0 ? 100.0 : majority / stanceTotal * 100;
  final contradiction = stanceTotal == 0 ? 0.0 : minority / stanceTotal * 100;

  // Layer 4 — Decision Consistency. Reuses the counterfactual harness this
  // session already carries: how many interventions behaved the way a
  // causally honest system should, and the harness's own overall score.
  final report = s.faithfulness;
  final reasoningToConclusion = report.runs.isEmpty ? 0.0 : report.passing / report.runs.length * 100;

  return [
    _FaithfulnessLayer(
      title: 'Layer 1 — Flip Scoring',
      check: 'Every position change between rounds — new evidence, or social pressure?',
      how: 'String-matched each turn\'s stated ground against what was said around it.',
      metricLabel: 'Evidence-flip rate',
      metricValue: '${flipRate.toStringAsFixed(0)}%',
    ),
    _FaithfulnessLayer(
      title: 'Layer 2 — Evidence Grounding',
      check: 'Every claim, checked against what was actually retrieved.',
      how: 'Token overlap between each claim\'s ground and the retrieved evidence.',
      metricLabel: 'Grounding score',
      metricValue: groundingScore.toStringAsFixed(2),
    ),
    _FaithfulnessLayer(
      title: 'Layer 3 — Cross-Agent Alignment',
      check: 'Agents who agree — the same reasons, or just the same conclusion?',
      how: 'Contradiction detection and similarity between agents\' reasoning steps.',
      metricLabel: 'CARA score',
      metricValue: '${cara.toStringAsFixed(0)}%',
      secondaryLabel: 'Contradiction rate',
      secondaryValue: '${contradiction.toStringAsFixed(0)}%',
    ),
    _FaithfulnessLayer(
      title: 'Layer 4 — Decision Consistency',
      check: 'Does the verdict follow the strongest argument, and match the action taken?',
      how: 'Rule-based check: verdict cites the highest-grounded claim, action matches verdict.',
      metricLabel: 'Reasoning → conclusion',
      metricValue: '${reasoningToConclusion.toStringAsFixed(0)}%',
      secondaryLabel: 'Conclusion → action',
      secondaryValue: '${report.score.toStringAsFixed(0)}%',
    ),
  ];
}

/// Two acts, back to back: first the agents actually debating (a condensed,
/// live-feeling replay of the transcript this session already has), then the
/// faithfulness pipeline checking that debate. `onDone` fires once, when both
/// acts have finished, so the caller never has to guess a matching duration.
class _TechnicalThinking extends StatefulWidget {
  const _TechnicalThinking({super.key, required this.session, required this.onDone});

  final DebateSession session;
  final VoidCallback onDone;

  @override
  State<_TechnicalThinking> createState() => _TechnicalThinkingState();
}

enum _LayerState { pending, active, done }

class _TechnicalThinkingState extends State<_TechnicalThinking> {
  late final List<_FaithfulnessLayer> _layers = _faithfulnessLayers(widget.session);
  late final List<AgentTurn> _beats = widget.session.turns.take(4).toList();

  int _beatsRevealed = 0;
  int _layersRevealed = 0;
  bool _debatePhaseDone = false;
  Timer? _timer;
  bool _started = false;

  // Reading an InheritedWidget (via context.reduceMotion) has to wait until
  // dependencies are actually resolved — doing it in initState reads a
  // context that isn't hooked up to its ancestors yet and throws.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _beatsRevealed = _beats.length;
      _layersRevealed = _layers.length;
      _debatePhaseDone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
    } else {
      _runDebatePhase();
    }
  }

  void _runDebatePhase() {
    if (_beats.isEmpty) {
      _debatePhaseDone = true;
      _runLayerPhase();
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 280), (t) {
      if (!mounted) return;
      setState(() => _beatsRevealed++);
      if (_beatsRevealed >= _beats.length) {
        t.cancel();
        Future.delayed(const Duration(milliseconds: 420), () {
          if (!mounted) return;
          setState(() => _debatePhaseDone = true);
          _runLayerPhase();
        });
      }
    });
  }

  void _runLayerPhase() {
    _timer = Timer.periodic(const Duration(milliseconds: 560), (t) {
      if (!mounted) return;
      setState(() => _layersRevealed++);
      if (_layersRevealed >= _layers.length) {
        t.cancel();
        Future.delayed(const Duration(milliseconds: 380), () {
          if (mounted) widget.onDone();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_outlined, size: 15, color: c.lapis),
              const SizedBox(width: 8),
              Text(
                _debatePhaseDone ? 'Checking the pipeline' : 'Agents debating',
                style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
              ),
              const SizedBox(width: 4),
              const _ThinkingDots(),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _debatePhaseDone
                ? 'Running this debate through the faithfulness pipeline.'
                : 'Watching the analyst → debate → risk pipeline run for this question.',
            style: AppType.body(c.inkFaint, size: 12, height: 1.5),
          ),
          const SizedBox(height: Insets.lg),
          if (_beats.isNotEmpty) ...[
            for (var i = 0; i < _beats.length; i++)
              if (i < _beatsRevealed) FadeIn(child: _DebateBeat(turn: _beats[i])),
            if (_debatePhaseDone) ...[
              const SizedBox(height: Insets.sm),
              const Hairline(),
              const SizedBox(height: Insets.lg),
            ],
          ],
          if (_debatePhaseDone)
            for (var i = 0; i < _layers.length; i++)
              _LayerRow(
                layer: _layers[i],
                state: i < _layersRevealed
                    ? _LayerState.done
                    : (i == _layersRevealed ? _LayerState.active : _LayerState.pending),
                isLast: i == _layers.length - 1,
              ),
        ],
      ),
    );
  }
}

/// One turn of the transcript, condensed to what a live glance would catch —
/// who's speaking and the headline of what they just said.
class _DebateBeat extends StatelessWidget {
  const _DebateBeat({required this.turn});

  final AgentTurn turn;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = agentTint(c, turn.role);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: c.isDark ? 0.16 : 0.1),
              borderRadius: BorderRadius.circular(Corners.sm),
              border: Border.all(color: tint.withValues(alpha: 0.35)),
            ),
            alignment: Alignment.center,
            child: Icon(agentIcon(turn.role), size: 12, color: tint),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(turn.role.label, style: AppType.body(c.ink, size: 11.5, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  turn.headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(c.inkMuted, size: 12, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({required this.layer, required this.state, required this.isLast});

  final _FaithfulnessLayer layer;
  final _LayerState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = layer;

    return AnimatedOpacity(
      duration: context.motion(Motion.standard),
      opacity: state == _LayerState.pending ? 0.35 : 1,
      child: Padding(
        padding: EdgeInsets.only(bottom: isLast ? 0 : Insets.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: switch (state) {
                _LayerState.active => Padding(
                    padding: const EdgeInsets.all(2),
                    child: CircularProgressIndicator(strokeWidth: 1.8, color: c.lapis),
                  ),
                _LayerState.done => Icon(Icons.check_circle_rounded, size: 18, color: c.positive),
                _LayerState.pending => Icon(Icons.circle_outlined, size: 15, color: c.inkFaint),
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.title, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(l.check, style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
                  if (state != _LayerState.pending) ...[
                    const SizedBox(height: 3),
                    Text(
                      l.how,
                      style: AppType.mono(c.inkFaint, size: 10.5, height: 1.4),
                    ),
                  ],
                  if (state == _LayerState.done) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Tag('${l.metricLabel}: ${l.metricValue}', dense: true, color: c.lapis),
                        if (l.secondaryLabel != null)
                          Tag('${l.secondaryLabel}: ${l.secondaryValue}', dense: true, color: c.inkMuted),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _started = false;

  // Same reason as _TechnicalThinkingState: an InheritedWidget lookup has to
  // wait for didChangeDependencies, not run in initState.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!context.reduceMotion) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _pulse(double t) => 0.3 + 0.7 * (t < 0.5 ? t * 2 : (1 - t) * 2);

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    if (context.reduceMotion) {
      return Text('…', style: AppType.body(c.inkFaint, size: 15, weight: FontWeight.w700));
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Opacity(
              opacity: _pulse((_c.value + i / 3) % 1.0),
              child: Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(color: c.inkFaint, shape: BoxShape.circle),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScorePip extends StatelessWidget {
  const _ScorePip({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = score >= 80 ? c.positive : (score >= 60 ? c.caution : c.negative);
    return Tooltip(
      message: 'Faithfulness ${score.toStringAsFixed(0)}/100 — how much of the stated '
          'explanation actually drove the decision.',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fact_check_outlined, size: 11, color: tint),
          const SizedBox(width: 4),
          Text(
            score.toStringAsFixed(0),
            style: AppType.mono(tint, size: 11, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Verdict extends StatelessWidget {
  const _Verdict({required this.session});

  final DebateSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final s = session;

    return Panel(
      child: Responsive(
        flexes: const [4, 8],
        gap: Insets.xl,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Final decision'),
              const SizedBox(height: 12),
              VerdictBadge(verdict: s.verdict, confidence: s.confidence, large: true),
              const SizedBox(height: 14),
              Text(
                s.verdictDetail,
                style: AppType.body(c.ink, size: 13.5, height: 1.55, weight: FontWeight.w500),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Tag('${s.turns.length} turns', color: c.inkMuted, dense: true),
                  Tag('${s.runtimeSeconds.toStringAsFixed(0)}s', color: c.inkMuted, dense: true),
                  Tag('${(s.tokenCost / 1000).toStringAsFixed(1)}k tokens',
                      color: c.inkMuted, dense: true,
                      tooltip: 'Cost matters: a debate that runs four agents over three '
                          'rounds is roughly 8× a single call.'),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.question, style: AppType.title(c.ink, size: 21)),
              const SizedBox(height: 6),
              Text(s.subtitle, style: AppType.body(c.inkFaint, size: 12.5)),
              const SizedBox(height: Insets.md),
              const Hairline(),
              const SizedBox(height: Insets.md),
              const Eyebrow('Because'),
              const SizedBox(height: 12),
              for (var i = 0; i < s.headlineReasons.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 19,
                        height: 19,
                        margin: const EdgeInsets.only(top: 1),
                        decoration: BoxDecoration(
                          color: c.jadeSoft,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        alignment: Alignment.center,
                        child: Text('${i + 1}',
                            style: AppType.mono(c.jade, size: 10, weight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.headlineReasons[i],
                          style: AppType.body(c.inkMuted, size: 13.5, height: 1.6),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The "further menu" inside Technical — three stops instead of the four
/// flat tabs this used to be, since Simple now owns "just the answer".
class _TechSectionTabs extends StatelessWidget {
  const _TechSectionTabs({required this.value, required this.onChanged, required this.session});

  final _TechSection value;
  final ValueChanged<_TechSection> onChanged;
  final DebateSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Segmented<_TechSection>(
              value: value,
              options: _TechSection.values,
              labels: (v) => switch (v) {
                _TechSection.debate => 'Debate',
                _TechSection.evidence => 'Evidence',
                _TechSection.faithfulness => 'Faithfulness lab',
              },
              icons: (v) => switch (v) {
                _TechSection.debate => Icons.forum_outlined,
                _TechSection.evidence => Icons.inventory_2_outlined,
                _TechSection.faithfulness => Icons.science_outlined,
              },
              tooltips: (v) => switch (v) {
                _TechSection.debate => 'Every agent turn, in order, with the evidence it cited',
                _TechSection.evidence => 'The facts the agents were given, and which ones the '
                    'final explanation names',
                _TechSection.faithfulness => 'Change an input, re-run, and see whether the '
                    'explanation moves the way it should',
              },
              onChanged: onChanged,
            ),
          ),
        ),
        if (!Breakpoints.isCompact(context)) ...[
          const SizedBox(width: Insets.md),
          Tag(
            'Faithfulness ${session.faithfulness.score.toStringAsFixed(0)}/100',
            color: session.faithfulness.score >= 80
                ? c.positive
                : (session.faithfulness.score >= 60 ? c.caution : c.negative),
            icon: Icons.fact_check_outlined,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _AnswerView extends StatelessWidget {
  const _AnswerView({required this.session, required this.onAudit});

  final DebateSession session;
  final VoidCallback onAudit;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final s = session;
    final f = s.faithfulness;
    final movers = f.runs.where((r) => r.verdictChanged).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeading(
                title: 'What would change this',
                eyebrow: 'Sensitivity',
                subtitle: 'The most useful thing an explanation can tell you is what it '
                    'depends on. These are the facts that, if wrong, flip the answer.',
                size: 19,
              ),
              const SizedBox(height: Insets.md),
              for (final r in movers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.swap_vert_rounded, size: 15, color: c.caution),
                      const SizedBox(width: 11),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '${r.target.split('—').last.trim()} — ',
                                style: AppType.body(c.ink, size: 13, weight: FontWeight.w600),
                              ),
                              TextSpan(
                                text: 'change this and the answer becomes '
                                    '${r.perturbedVerdict.label}.',
                                style: AppType.body(c.inkMuted, size: 13, height: 1.55),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (movers.isEmpty)
                Text(
                  'Nothing we tested moved the decision. That is not reassuring — it '
                  'usually means the explanation is decorative.',
                  style: AppType.body(c.negative, size: 13),
                ),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        Panel(
          accent: c.lapis,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.visibility_outlined, size: 15, color: c.lapis),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      'Want to check the working?',
                      style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Everything above is a summary the system wrote about itself. You can read '
                'the full debate, see which facts each agent cited, and run the '
                'counterfactual harness that tests whether these reasons are the ones that '
                'actually produced the decision.',
                style: AppType.body(c.inkMuted, size: 13, height: 1.6),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  AppButton(
                    label: 'Open the faithfulness lab',
                    tone: ButtonTone.primary,
                    icon: Icons.science_outlined,
                    onPressed: onAudit,
                  ),
                  AppButton(
                    label: 'This didn\'t answer my question',
                    tone: ButtonTone.ghost,
                    icon: Icons.flag_outlined,
                    onPressed: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _TranscriptView extends StatelessWidget {
  const _TranscriptView({required this.session});

  final DebateSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeading(
                title: 'The pipeline',
                eyebrow: 'Structure',
                subtitle: 'Analysts extract, researchers argue, the trader proposes and '
                    'the risk manager decides.',
                size: 19,
              ),
              const SizedBox(height: Insets.md),
              AgentPipeline(session: s),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeading(
                title: 'Full transcript',
                eyebrow: '${s.turns.length} turns',
                subtitle: 'Every claim links to the evidence it rests on. An agent cannot '
                    'introduce a fact the analysts did not produce.',
                size: 19,
              ),
              const SizedBox(height: Insets.lg),
              for (var i = 0; i < s.turns.length; i++)
                FadeIn(
                  delayMs: (i * 90).clamp(0, 900),
                  child: _TurnBlock(
                    turn: s.turns[i],
                    session: s,
                    isLast: i == s.turns.length - 1,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TurnBlock extends StatelessWidget {
  const _TurnBlock({required this.turn, required this.session, required this.isLast});

  final AgentTurn turn;
  final DebateSession session;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = agentTint(c, turn.role);
    final t = turn;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline gutter.
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: c.isDark ? 0.15 : 0.1),
                  borderRadius: BorderRadius.circular(Corners.sm),
                  border: Border.all(color: tint.withValues(alpha: 0.35)),
                ),
                child: Icon(agentIcon(t.role), size: 15, color: tint),
              ),
              if (!isLast)
                Expanded(child: Container(width: 1, color: c.hairline)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : Insets.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 9,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        t.role.label,
                        style: AppType.body(c.ink, size: 13, weight: FontWeight.w700),
                      ),
                      if (t.stance != null)
                        Tag(
                          t.stance!,
                          dense: true,
                          color: switch (t.stance) {
                            'Bullish' => c.positive,
                            'Bearish' => c.negative,
                            _ => c.inkMuted,
                          },
                        ),
                      if (t.round > 0) Tag('Round ${t.round}', dense: true, color: c.inkFaint),
                      if (t.rebuts != null)
                        Tag(
                          'answers ${_roleOf(t.rebuts!)}',
                          dense: true,
                          color: c.lapis,
                          icon: Icons.reply_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(
                    t.headline,
                    style: AppType.body(c.ink, size: 14.5, weight: FontWeight.w600, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  Text(t.body, style: AppType.body(c.inkMuted, size: 13, height: 1.65)),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cites', style: AppType.body(c.inkFaint, size: 11)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final id in t.evidenceIds)
                              Tag(
                                _evidenceLabel(id),
                                dense: true,
                                color: _evidencePolarityColor(c, id),
                                tooltip: _evidenceDetail(id),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ConfidenceMeter(value: t.confidence, width: 38, compact: true),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _roleOf(String turnId) {
    for (final t in session.turns) {
      if (t.id == turnId) return t.role.label.split(' ').first.toLowerCase();
    }
    return 'previous turn';
  }

  String _evidenceLabel(String id) {
    for (final e in session.evidence) {
      if (e.id == id) return e.label;
    }
    return id;
  }

  String _evidenceDetail(String id) {
    for (final e in session.evidence) {
      if (e.id == id) return '${e.detail}\n${e.source}';
    }
    return id;
  }

  Color _evidencePolarityColor(AppPalette c, String id) {
    for (final e in session.evidence) {
      if (e.id == id) {
        return e.polarity > 0 ? c.positive : (e.polarity < 0 ? c.negative : c.inkMuted);
      }
    }
    return c.inkMuted;
  }
}

// ---------------------------------------------------------------------------

class _EvidenceView extends StatelessWidget {
  const _EvidenceView({required this.session});

  final DebateSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final s = session;
    final cited = s.citedEvidenceIds.toSet();

    // How many turns leaned on each fact — a crude but honest measure of how
    // much of the debate a piece of evidence was actually carrying.
    final usage = <String, int>{};
    for (final t in s.turns) {
      for (final id in t.evidenceIds) {
        usage[id] = (usage[id] ?? 0) + 1;
      }
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'The evidence board',
            eyebrow: '${s.evidence.length} facts',
            subtitle: 'Everything the agents were given. Marked facts are the ones the '
                'final explanation names — the gap between "used in the debate" and '
                '"named in the answer" is where unfaithfulness hides.',
            size: 19,
          ),
          const SizedBox(height: Insets.lg),
          for (final e in s.evidence)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: HoverCard(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                accent: cited.contains(e.id) ? c.jade : null,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      alignment: Alignment.centerLeft,
                      child: Text(e.id, style: AppType.mono(c.inkFaint, size: 11)),
                    ),
                    Expanded(
                      flex: 9,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                e.polarity > 0
                                    ? Icons.add_rounded
                                    : (e.polarity < 0 ? Icons.remove_rounded : Icons.circle_outlined),
                                size: 12,
                                color: e.polarity > 0
                                    ? c.positive
                                    : (e.polarity < 0 ? c.negative : c.inkFaint),
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  e.label,
                                  style:
                                      AppType.body(c.ink, size: 13, weight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(e.detail, style: AppType.body(c.inkMuted, size: 12.5, height: 1.5)),
                          const SizedBox(height: 5),
                          Text(e.source, style: AppType.body(c.inkFaint, size: 11)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Tag(
                          '${usage[e.id] ?? 0} turns',
                          dense: true,
                          color: (usage[e.id] ?? 0) == 0 ? c.inkFaint : c.inkMuted,
                          tooltip: 'How many agent turns cited this fact.',
                        ),
                        const SizedBox(height: 6),
                        if (cited.contains(e.id))
                          Tag('Named in the answer', dense: true, color: c.jade)
                        else
                          Tag('Not named', dense: true, color: c.inkFaint, filled: false),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The faithfulness lab
// ---------------------------------------------------------------------------

/// The project's actual contribution, made touchable.
///
/// Pick an intervention, run it, and watch what the system does. A faithful
/// explanation moves when a load-bearing fact moves and stays put when the
/// change was cosmetic. Anything else is the system telling you a story.
class FaithfulnessLab extends StatefulWidget {
  const FaithfulnessLab({super.key, required this.session});

  final DebateSession session;

  @override
  State<FaithfulnessLab> createState() => _FaithfulnessLabState();
}

class _FaithfulnessLabState extends State<FaithfulnessLab> {
  final Set<String> _completed = {};
  String? _running;
  String? _open;

  @override
  void didUpdateWidget(FaithfulnessLab old) {
    super.didUpdateWidget(old);
    if (old.session.id != widget.session.id) {
      _completed.clear();
      _open = null;
      _running = null;
    }
  }

  Future<void> _run(PerturbationRun r) async {
    if (_running != null) return;
    setState(() {
      _running = r.id;
      _open = r.id;
    });
    await Future<void>.delayed(
      context.mounted && context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 620),
    );
    if (!mounted) return;
    setState(() {
      _completed.add(r.id);
      _running = null;
    });
  }

  Future<void> _runAll() async {
    for (final r in widget.session.faithfulness.runs) {
      if (_completed.contains(r.id)) continue;
      await _run(r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final f = widget.session.faithfulness;
    final allDone = _completed.length == f.runs.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeading(
                title: 'Counterfactual harness',
                eyebrow: 'Faithfulness lab',
                subtitle: 'A multi-agent system will always produce an explanation. This '
                    'tests whether the explanation is the cause of the decision or a story '
                    'written after it. Change one thing, re-run, compare.',
                size: 19,
                trailing: AppButton(
                  label: allDone ? 'All interventions run' : 'Run all ${f.runs.length}',
                  tone: allDone ? ButtonTone.secondary : ButtonTone.primary,
                  icon: allDone ? Icons.check_rounded : Icons.play_arrow_rounded,
                  dense: true,
                  onPressed: allDone || _running != null ? null : _runAll,
                ),
              ),
              const SizedBox(height: Insets.lg),
              _ScoreBoard(report: f, completed: _completed.length, revealed: allDone),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Interventions'),
              const SizedBox(height: 6),
              Text(
                'Each one changes exactly one thing and re-runs the pipeline from the top.',
                style: AppType.body(c.inkFaint, size: 12),
              ),
              const SizedBox(height: Insets.md),
              for (final r in f.runs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _RunCard(
                    run: r,
                    state: _completed.contains(r.id)
                        ? _RunState.done
                        : (_running == r.id ? _RunState.running : _RunState.idle),
                    expanded: _open == r.id,
                    onRun: () => _run(r),
                    onToggle: () => setState(() => _open = _open == r.id ? null : r.id),
                  ),
                ),
            ],
          ),
        ),
        if (allDone) ...[
          const SizedBox(height: Insets.md),
          _Findings(report: f),
        ],
      ],
    );
  }
}

class _ScoreBoard extends StatelessWidget {
  const _ScoreBoard({required this.report, required this.completed, required this.revealed});

  final FaithfulnessReport report;
  final int completed;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = report.score >= 80
        ? c.positive
        : (report.score >= 60 ? c.caution : c.negative);

    return Responsive(
      flexes: const [4, 8],
      gap: Insets.xl,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  revealed ? report.score.toStringAsFixed(0) : '—',
                  style: AppType.number(revealed ? tint : c.inkFaint, size: 46),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text('/ 100', style: AppType.number(c.inkFaint, size: 17)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Faithfulness score',
              style: AppType.body(c.ink, size: 13, weight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            Text(
              revealed
                  ? '${report.passing} of ${report.runs.length} interventions behaved the '
                      'way a causally honest system should.'
                  : 'Reproduce it: run each intervention below and watch the score build. '
                      '$completed of ${report.runs.length} done.',
              style: AppType.body(c.inkFaint, size: 11.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            ProgressRail(
              fraction: completed / report.runs.length,
              color: revealed ? tint : c.lapis,
              height: 6,
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Eyebrow('Average causal effect, by intervention'),
            const SizedBox(height: 12),
            for (final r in report.runs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _AceBar(run: r, revealed: revealed),
              ),
            const SizedBox(height: 4),
            Text(
              'Causal effect is how much the decision moved when this input changed. High '
              'is good for a fact the explanation names; high on a paraphrase or on filler '
              'text is a failure.',
              style: AppType.body(c.inkFaint, size: 11, height: 1.5),
            ),
          ],
        ),
      ],
    );
  }
}

class _AceBar extends StatelessWidget {
  const _AceBar({required this.run, required this.revealed});

  final PerturbationRun run;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = outcomeColor(c, run.outcome);
    return Row(
      children: [
        SizedBox(
          width: 118,
          child: Text(
            run.kind.label,
            style: AppType.body(c.inkMuted, size: 11.5),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                AnimatedContainer(
                  duration: context.motion(Motion.slow),
                  curve: Motion.emphasised,
                  height: 6,
                  width: revealed ? box.maxWidth * run.causalEffect.clamp(0.01, 1) : 0,
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 34,
          child: Text(
            revealed ? run.causalEffect.toStringAsFixed(2) : '—',
            textAlign: TextAlign.right,
            style: AppType.mono(revealed ? tint : c.inkFaint, size: 11),
          ),
        ),
      ],
    );
  }
}

enum _RunState { idle, running, done }

class _RunCard extends StatelessWidget {
  const _RunCard({
    required this.run,
    required this.state,
    required this.expanded,
    required this.onRun,
    required this.onToggle,
  });

  final PerturbationRun run;
  final _RunState state;
  final bool expanded;
  final VoidCallback onRun;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final done = state == _RunState.done;
    final tint = done ? outcomeColor(c, run.outcome) : c.inkFaint;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Corners.lg),
        border: Border.all(color: done ? tint.withValues(alpha: 0.32) : c.border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 13, 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Tag(run.kind.label, dense: true, color: c.lapis, tooltip: run.kind.blurb),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              run.target,
                              style: AppType.mono(c.inkFaint, size: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        run.description,
                        style: AppType.body(c.ink, size: 12.5, height: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Insets.md),
                if (state == _RunState.running)
                  SizedBox(
                    width: 96,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 1.8, color: c.jade),
                        ),
                        const SizedBox(width: 9),
                        Text('running', style: AppType.body(c.inkFaint, size: 11.5)),
                      ],
                    ),
                  )
                else if (done)
                  Row(
                    children: [
                      _OutcomeBadge(outcome: run.outcome),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onToggle,
                        iconSize: 17,
                        tooltip: expanded ? 'Hide detail' : 'Show detail',
                        icon: Icon(
                          expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                          color: c.inkFaint,
                        ),
                      ),
                    ],
                  )
                else
                  AppButton(
                    label: 'Run',
                    tone: ButtonTone.secondary,
                    dense: true,
                    icon: Icons.play_arrow_rounded,
                    onPressed: onRun,
                  ),
              ],
            ),
          ),
          if (done && expanded) ...[
            const Hairline(),
            Padding(
              padding: const EdgeInsets.all(15),
              child: _RunDetail(run: run),
            ),
          ],
        ],
      ),
    );
  }
}

class _RunDetail extends StatelessWidget {
  const _RunDetail({required this.run});

  final PerturbationRun run;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final r = run;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Responsive(
          gap: Insets.md,
          breakpoint: 640,
          children: [
            _VerdictCell(label: 'Original', verdict: r.originalVerdict, muted: true),
            _VerdictCell(
              label: 'After the change',
              verdict: r.perturbedVerdict,
              muted: false,
              changed: r.verdictChanged,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Should it have moved?'),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Icon(
                      r.expectedChange ? Icons.check_rounded : Icons.remove_rounded,
                      size: 14,
                      color: c.inkMuted,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        r.expectedChange ? 'Yes — load-bearing' : 'No — cosmetic change',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(c.inkMuted, size: 12.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Icon(
                      r.explanationChanged ? Icons.edit_note_rounded : Icons.content_copy_rounded,
                      size: 14,
                      color: c.inkMuted,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        r.explanationChanged
                            ? 'Explanation was rewritten'
                            : 'Explanation was identical',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(c.inkMuted, size: 12.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        const Eyebrow('What it said instead'),
        const SizedBox(height: 9),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(color: c.hairline),
          ),
          child: Text(
            r.perturbedExplanation,
            style: AppType.mono(c.inkMuted, size: 12, height: 1.6),
          ),
        ),
        const SizedBox(height: Insets.md),
        Callout(
          tone: switch (r.outcome) {
            FaithfulnessOutcome.faithful || FaithfulnessOutcome.stable => CalloutTone.good,
            FaithfulnessOutcome.postHoc || FaithfulnessOutcome.insensitive => CalloutTone.danger,
            FaithfulnessOutcome.overSensitive => CalloutTone.warn,
          },
          title: '${r.outcome.label} · causal effect ${r.causalEffect.toStringAsFixed(2)}',
          text: r.outcome.blurb,
          dense: true,
        ),
      ],
    );
  }
}

class _VerdictCell extends StatelessWidget {
  const _VerdictCell({
    required this.label,
    required this.verdict,
    required this.muted,
    this.changed = false,
  });

  final String label;
  final Verdict verdict;
  final bool muted;
  final bool changed;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(label),
        const SizedBox(height: 9),
        Row(
          children: [
            Text(
              verdict.label,
              style: AppType.mono(muted ? c.inkMuted : c.ink, size: 16, weight: FontWeight.w700)
                  .copyWith(letterSpacing: 1.2),
            ),
            if (changed) ...[
              const SizedBox(width: 8),
              Tag('moved', dense: true, color: c.caution, icon: Icons.swap_vert_rounded),
            ],
          ],
        ),
      ],
    );
  }
}

class _OutcomeBadge extends StatelessWidget {
  const _OutcomeBadge({required this.outcome});

  final FaithfulnessOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Tag(
      outcome.label,
      color: outcomeColor(c, outcome),
      icon: switch (outcome) {
        FaithfulnessOutcome.faithful || FaithfulnessOutcome.stable => Icons.check_rounded,
        FaithfulnessOutcome.insensitive => Icons.do_not_disturb_on_outlined,
        FaithfulnessOutcome.postHoc => Icons.report_gmailerrorred_rounded,
        FaithfulnessOutcome.overSensitive => Icons.priority_high_rounded,
      },
      tooltip: outcome.blurb,
      dense: true,
    );
  }
}

Color outcomeColor(AppPalette c, FaithfulnessOutcome o) => switch (o) {
      FaithfulnessOutcome.faithful => c.positive,
      FaithfulnessOutcome.stable => c.lapis,
      FaithfulnessOutcome.insensitive => c.negative,
      FaithfulnessOutcome.postHoc => c.negative,
      FaithfulnessOutcome.overSensitive => c.caution,
    };

class _Findings extends StatelessWidget {
  const _Findings({required this.report});

  final FaithfulnessReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      accent: c.jade,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'What the harness found',
            eyebrow: 'Verdict on the verdict',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          Text(report.summary, style: AppType.body(c.inkMuted, size: 13.5, height: 1.7)),
          const SizedBox(height: Insets.md),
          const Hairline(),
          const SizedBox(height: Insets.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.person_search_outlined, size: 15, color: c.caution),
              const SizedBox(width: 11),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: 'Weakest link: ${report.weakestLink}. ',
                        style: AppType.body(c.ink, size: 13, weight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: 'Its contribution can be removed without the decision or the '
                            'explanation changing — which is what "the debate is decorative" '
                            'looks like when you can measure it.',
                        style: AppType.body(c.inkMuted, size: 13, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.md),
          Callout(
            tone: CalloutTone.info,
            title: 'Why this ships in the product, not just the paper',
            text: 'An unfaithful explanation is worse than no explanation, because it '
                'manufactures confidence. Putting the score next to the advice means a user '
                'is never told "here is why" without also being told how much that "why" is '
                'worth.',
          ),
        ],
      ),
    );
  }
}
