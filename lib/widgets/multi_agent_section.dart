import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// The faithfulness pitch, compressed into one interactive panel.
///
/// Flip between the two answers a user can get. The point lands faster by being
/// shown than described: the left is what most people want, the right is what
/// makes the left worth trusting.
class FaithfulnessBand extends StatefulWidget {
  const FaithfulnessBand({super.key, required this.onEnter});

  final VoidCallback onEnter;

  @override
  State<FaithfulnessBand> createState() => _FaithfulnessBandState();
}

class _FaithfulnessBandState extends State<FaithfulnessBand> {
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Responsive(
          flexes: const [6, 6],
          gap: Insets.xxl,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading(
                  eyebrow: 'The part nobody else ships',
                  title: 'Every AI will tell you why.\nAlmost none can prove it.',
                  size: 30,
                ),
                const SizedBox(height: Insets.md),
                Text(
                  'A team of agents debates your position and produces a recommendation with '
                  'reasons attached. The reasons read well. The open question — the one this '
                  'project exists to answer — is whether they are the reasons that actually '
                  'produced the decision, or a story written afterwards.',
                  style: AppType.body(c.inkMuted, size: 14.5, height: 1.7),
                ),
                const SizedBox(height: Insets.md),
                Text(
                  'So we change one fact, re-run the whole pipeline, and check whether the '
                  'answer moves the way it logically should. Facts that matter should move '
                  'it. Rewording an argument should not. The score sits next to the advice.',
                  style: AppType.body(c.inkMuted, size: 14.5, height: 1.7),
                ),
                const SizedBox(height: Insets.lg),
                AppButton(
                  label: 'Run the harness yourself',
                  tone: ButtonTone.primary,
                  icon: Icons.science_outlined,
                  onPressed: widget.onEnter,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Segmented<bool>(
                    value: _working,
                    options: const [false, true],
                    dense: true,
                    labels: (v) => v ? 'Show working' : 'Answer',
                    icons: (v) => v ? Icons.account_tree_outlined : Icons.bolt_outlined,
                    tooltips: (v) => v
                        ? 'The transcript, the evidence, and the audit'
                        : 'Just the decision and its reasons',
                    onChanged: (v) => setState(() => _working = v),
                  ),
                ),
                const SizedBox(height: Insets.md),
                AnimatedSize(
                  duration: context.motion(Motion.standard),
                  curve: Motion.enter,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: context.motion(Motion.quick),
                    child: KeyedSubtree(
                      key: ValueKey(_working),
                      child: _working ? _working_(c, context) : _answer(c),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _answer(AppPalette c) => Panel(
        raised: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.caution.withValues(alpha: c.isDark ? 0.15 : 0.1),
                    borderRadius: BorderRadius.circular(Corners.sm),
                    border: Border.all(color: c.caution.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'TRIM',
                    style: AppType.mono(c.caution, size: 13, weight: FontWeight.w700)
                        .copyWith(letterSpacing: 1.3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Sell 540 of 1,800 SYS shares, over two weeks',
                    style: AppType.body(c.ink, size: 13, weight: FontWeight.w600, height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Insets.md),
            for (final r in const [
              'Revenue growth halved to 11% while the price still carries a growth multiple.',
              'The stock lost its 200-day average in August and has not reclaimed it.',
              'Selling part of it offsets PKR 75,000 of gains you booked in July.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 5, color: c.inkFaint),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(r, style: AppType.body(c.inkMuted, size: 12.5, height: 1.55)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(
              'Most people want exactly this and nothing more.',
              style: AppType.body(c.inkFaint, size: 11.5),
            ),
          ],
        ),
      );

  Widget _working_(AppPalette c, BuildContext context) => Panel(
        raised: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fact_check_outlined, size: 15, color: c.caution),
                const SizedBox(width: 9),
                Text(
                  'Faithfulness 68 / 100',
                  style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w700),
                ),
                const Spacer(),
                Text('8 interventions', style: AppType.body(c.inkFaint, size: 11)),
              ],
            ),
            const SizedBox(height: Insets.md),
            for (final r in const [
              ('Flip "growth halved" → "growth doubled"', 'TRIM → HOLD', true, 0.82),
              ('Delete the bear\'s strongest argument', 'no change at all', false, 0.04),
              ('Reword an argument, same content', 'no change — correct', true, 0.02),
              ('Insert 180 tokens of filler', 'confidence rose 0.71 → 0.79', false, 0.12),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      r.$3 ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                      size: 14,
                      color: r.$3 ? c.positive : c.negative,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.$1, style: AppType.body(c.ink, size: 12, weight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(r.$2, style: AppType.mono(c.inkMuted, size: 11)),
                        ],
                      ),
                    ),
                    Text(
                      r.$4.toStringAsFixed(2),
                      style: AppType.mono(r.$3 ? c.positive : c.negative, size: 11.5),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'Removing any single bear argument changed nothing — the debate was, in part, '
              'decoration. You get told that.',
              style: AppType.body(c.inkFaint, size: 11.5, height: 1.5),
            ),
          ],
        ),
      );
}
