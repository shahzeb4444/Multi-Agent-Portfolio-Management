import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/agents.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/agent_network.dart';
import '../widgets/common_widgets.dart';
import 'dashboard_page.dart' show VerdictBadge;

/// ---------------------------------------------------------------------------
/// Agents
///
/// Two audiences, one page. Most people want the answer and the reasons.
/// Auditors, regulators and the technically curious want to know whether those
/// reasons are the *real* ones — which is a different question, and the only
/// one the literature on multi-agent debate systems has not been asking.
///
/// The global Answer / Show working switch in the top bar sets which view opens
/// first; the tabs here let anyone go deeper without changing that preference.
/// ---------------------------------------------------------------------------

enum _View { answer, transcript, evidence, faithfulness }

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

  _View? _view;

  _View get view =>
      _view ??
      (context.app.explanationMode == ExplanationMode.answer
          ? _View.answer
          : _View.transcript);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        _SessionPicker(
          current: _session,
          onSelect: (s) => setState(() {
            _session = s;
            _view = null;
          }),
        ),
        const SizedBox(height: Insets.md),
        _Verdict(session: _session),
        const SizedBox(height: Insets.md),
        _ViewTabs(value: view, onChanged: (v) => setState(() => _view = v), session: _session),
        const SizedBox(height: Insets.md),
        AnimatedSwitcher(
          duration: context.motion(Motion.quick),
          child: KeyedSubtree(
            key: ValueKey('${_session.id}-$view'),
            child: switch (view) {
              _View.answer => _AnswerView(
                  session: _session,
                  onAudit: () => setState(() => _view = _View.faithfulness),
                ),
              _View.transcript => _TranscriptView(session: _session),
              _View.evidence => _EvidenceView(session: _session),
              _View.faithfulness => FaithfulnessLab(session: _session),
            },
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _SessionPicker extends StatelessWidget {
  const _SessionPicker({required this.current, required this.onSelect});

  final DebateSession current;
  final ValueChanged<DebateSession> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: SectionHeading(
                title: 'Ask the team',
                eyebrow: 'Sessions',
                subtitle: 'Three questions this portfolio raised, each run through the '
                    'full analyst → debate → risk pipeline.',
                size: 19,
              ),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth > 1000 ? 3 : (box.maxWidth > 620 ? 2 : 1);
            const gap = Insets.sm;
            final w = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final s in demoSessions)
                  SizedBox(
                    width: w,
                    child: HoverCard(
                      onTap: () => onSelect(s),
                      accent: s.id == current.id ? c.jade : null,
                      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                      semanticLabel: s.question,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.subject,
                                  style: AppType.body(c.inkFaint, size: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _ScorePip(score: s.faithfulness.score),
                            ],
                          ),
                          const SizedBox(height: 9),
                          Text(
                            s.question,
                            style: AppType.body(
                              s.id == current.id ? c.ink : c.inkMuted,
                              size: 13,
                              weight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: Insets.sm),
        const _AskStub(),
      ],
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

class _AskStub extends StatelessWidget {
  const _AskStub();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_outlined, size: 15, color: c.inkFaint),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'Ask about any holding — "is my gold allocation too big before Ramadan?"',
              style: AppType.body(c.inkFaint, size: 12.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          AppButton(
            label: 'Run a session',
            tone: ButtonTone.secondary,
            dense: true,
            onPressed: () {},
            tooltip: 'Live sessions are out of scope for this proof of concept — '
                'the three above are pre-run with their full transcripts.',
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

class _ViewTabs extends StatelessWidget {
  const _ViewTabs({required this.value, required this.onChanged, required this.session});

  final _View value;
  final ValueChanged<_View> onChanged;
  final DebateSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Segmented<_View>(
              value: value,
              options: _View.values,
              labels: (v) => switch (v) {
                _View.answer => 'Answer',
                _View.transcript => 'Transcript',
                _View.evidence => 'Evidence',
                _View.faithfulness => 'Faithfulness lab',
              },
              icons: (v) => switch (v) {
                _View.answer => Icons.bolt_outlined,
                _View.transcript => Icons.forum_outlined,
                _View.evidence => Icons.inventory_2_outlined,
                _View.faithfulness => Icons.science_outlined,
              },
              tooltips: (v) => switch (v) {
                _View.answer => 'The decision and its reasons, nothing else',
                _View.transcript => 'Every agent turn, in order, with the evidence it cited',
                _View.evidence => 'The facts the agents were given, and which ones the '
                    'final explanation names',
                _View.faithfulness => 'Change an input, re-run, and see whether the '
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
                  Text(
                    'Want to check the working?',
                    style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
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
                _TurnBlock(
                  turn: s.turns[i],
                  session: s,
                  isLast: i == s.turns.length - 1,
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
                    Text(
                      r.expectedChange ? 'Yes — load-bearing' : 'No — cosmetic change',
                      style: AppType.body(c.inkMuted, size: 12.5),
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
                    Text(
                      r.explanationChanged
                          ? 'Explanation was rewritten'
                          : 'Explanation was identical',
                      style: AppType.body(c.inkMuted, size: 12.5),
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
