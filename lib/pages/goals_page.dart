import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/common_widgets.dart';

/// ---------------------------------------------------------------------------
/// Goals
///
/// The one thing a Pakistani planning tool cannot fudge is inflation. A goal
/// stored as a nominal rupee figure is wrong within a year, and badly wrong
/// within five. So every target here is held as "what it costs today" plus an
/// inflation assumption, and the number you are actually chasing is derived.
/// ---------------------------------------------------------------------------

class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key});

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  bool _futureMoney = true;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final n = context.prefs.compactNumbers;
    final goals = context.app.goals;

    final totalToday = goals.fold(0.0, (s, g) => s + g.targetToday);
    final totalFuture = goals.fold(0.0, (s, g) => s + g.targetAtDate(kToday));
    final totalSaved = goals.fold(0.0, (s, g) => s + g.saved);
    final monthly = goals.fold(0.0, (s, g) => s + g.monthly);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: Insets.xl,
                runSpacing: Insets.md,
                children: [
                  StatBlock(
                    label: 'Saved toward goals',
                    value: Money.bare(totalSaved, compactStyle: n),
                    size: 22,
                  ),
                  StatBlock(
                    label: 'Needed, in today\'s rupees',
                    value: Money.bare(totalToday, compactStyle: n),
                    size: 22,
                  ),
                  StatBlock(
                    label: 'Needed, at the target dates',
                    value: Money.bare(totalFuture, compactStyle: n),
                    size: 22,
                    valueColor: c.caution,
                    help: 'The same goals repriced for inflation. This is the number '
                        'you are actually chasing.',
                  ),
                  StatBlock(
                    label: 'Setting aside monthly',
                    value: Money.bare(monthly, compactStyle: n),
                    size: 22,
                  ),
                ],
              ),
              const SizedBox(height: Insets.md),
              Callout(
                tone: CalloutTone.warn,
                title: 'Inflation adds '
                    '${Money.bare(totalFuture - totalToday, compactStyle: n)} to these goals',
                text: 'That is not a market view or a forecast — it is what happens to the '
                    'same shopping list at Pakistan\'s own inflation rate. An app that shows '
                    'you a fixed rupee target is quietly telling you that you are closer than '
                    'you are.',
              ),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        Builder(
          builder: (context) {
            final heading = SectionHeading(
              title: 'What you are saving for',
              eyebrow: '${goals.length} goals',
              size: 19,
            );
            final toggle = Segmented<bool>(
              value: _futureMoney,
              options: const [true, false],
              dense: true,
              labels: (v) => v ? 'At target date' : 'Today\'s money',
              tooltips: (v) => v
                  ? 'Targets repriced for inflation to the year you need them'
                  : 'What the same thing costs right now',
              onChanged: (v) => setState(() => _futureMoney = v),
            );
            if (Breakpoints.isCompact(context)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading,
                  const SizedBox(height: Insets.md),
                  toggle,
                ],
              );
            }
            return Row(children: [Expanded(child: heading), toggle]);
          },
        ),
        const SizedBox(height: Insets.md),
        for (final g in goals)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.sm),
            child: _GoalCard(goal: g, futureMoney: _futureMoney),
          ),
        const SizedBox(height: Insets.md),
        const _LiquidityWarning(),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.futureMoney});

  final Goal goal;
  final bool futureMoney;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final n = context.prefs.compactNumbers;
    final g = goal;

    final target = futureMoney ? g.targetAtDate(kToday) : g.targetToday;
    final pct = (g.saved / target * 100).clamp(0, 100).toDouble();
    final monthsLeft = ((g.targetDate.difference(kToday).inDays) / 30.44).round();
    final projected = g.saved + g.monthly * monthsLeft;
    final shortfall = target - projected;
    final onTrack = shortfall <= 0;

    return HoverCard(
      padding: const EdgeInsets.all(Insets.lg),
      accent: onTrack ? c.positive : c.caution,
      semanticLabel: '${g.name}, ${pct.toStringAsFixed(0)} percent funded, '
          '${onTrack ? 'on track' : 'behind'}.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(g.icon, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name, style: AppType.title(c.ink, size: 17)),
                    const SizedBox(height: 4),
                    Text(
                      '${Dates.long(g.targetDate)} · $monthsLeft months away · '
                      'assumes ${g.inflationPct}% inflation',
                      style: AppType.body(c.inkFaint, size: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Insets.md),
              Tag(
                onTrack ? 'On track' : 'Short by ${Money.bare(shortfall, compactStyle: true)}',
                color: onTrack ? c.positive : c.caution,
                icon: onTrack ? Icons.check_rounded : Icons.trending_down_rounded,
              ),
            ],
          ),
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Text(
                Money.bare(g.saved, compactStyle: n),
                style: AppType.mono(c.ink, size: 15, weight: FontWeight.w600),
              ),
              const SizedBox(width: 7),
              Text('of', style: AppType.body(c.inkFaint, size: 12)),
              const SizedBox(width: 7),
              Text(
                Money.bare(target, compactStyle: n),
                style: AppType.mono(futureMoney ? c.caution : c.inkMuted, size: 15),
              ),
              const Spacer(),
              Text(
                '${pct.toStringAsFixed(0)}%',
                style: AppType.mono(c.inkMuted, size: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ProgressRail(
            fraction: pct / 100,
            color: onTrack ? c.positive : c.caution,
            markerFraction: (projected / target).clamp(0, 1),
            markerLabel: 'Projected at ${Money.bare(g.monthly, compactStyle: false)}/month',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  onTrack
                      ? 'Saving ${Money.bare(g.monthly, compactStyle: false)} a month gets you '
                          'there with ${Money.bare(-shortfall, compactStyle: true)} to spare.'
                      : 'At ${Money.bare(g.monthly, compactStyle: false)} a month you land '
                          '${Money.bare(shortfall, compactStyle: true)} short. Closing it needs '
                          '${Money.bare(shortfall / monthsLeft, compactStyle: false)} more each month.',
                  style: AppType.body(c.inkMuted, size: 12, height: 1.5),
                ),
              ),
            ],
          ),
          if (g.note != null) ...[
            const SizedBox(height: 10),
            Callout(tone: CalloutTone.info, dense: true, text: g.note!),
          ],
        ],
      ),
    );
  }
}

class _LiquidityWarning extends StatelessWidget {
  const _LiquidityWarning();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final n = context.prefs.compactNumbers;

    return Panel(
      sunken: true,
      child: Callout(
        tone: CalloutTone.warn,
        title: 'Your goals are funded, on paper, by things you cannot sell',
        text: 'These four goals need ${Money.pkr(app.goals.fold(0.0, (s, g) => s + g.targetAtDate(kToday)), compactStyle: n)} '
            'between now and 2038, and your net worth covers that several times over. But '
            '${app.propertyShare.toStringAsFixed(0)}% of what you own is property, and the '
            'emergency fund is the only goal that is genuinely liquid. A goal you can only '
            'meet by selling a plot in a hurry is not funded — it is hoped for.',
      ),
    );
  }
}
