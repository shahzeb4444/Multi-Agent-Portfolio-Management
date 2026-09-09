import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// Three steps, one row. The demo does the rest.
class HowItWorksBand extends StatelessWidget {
  const HowItWorksBand({super.key});

  static const _steps = [
    (
      '01',
      Icons.hub_outlined,
      'Connect what already talks to you',
      'Bank and wallet SMS, plus a read-only, sender-filtered view of your email for '
          'contract notes and fund statements. Or connect nothing at all — manual entry is '
          'a first-class path, not a fallback.'
    ),
    (
      '02',
      Icons.rule_rounded,
      'Confirm what we found',
      'Every proposal shows the message it came from, the exact words each field was read '
          'out of, and a confidence score. Below 85% we hold it for you. Nothing is ever '
          'written to your portfolio silently.'
    ),
    (
      '03',
      Icons.insights_outlined,
      'Ask, and audit the answer',
      'Ten agents debate the position and return a decision with its reasons. Then the '
          'counterfactual harness tests whether those reasons are the ones that actually '
          'produced it — and shows you the score.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          eyebrow: 'How it works',
          title: 'Three steps, and you can stop after the second.',
          size: 30,
        ),
        const SizedBox(height: Insets.xl),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth > 900 ? 3 : 1;
            const gap = Insets.md;
            final w = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final s in _steps)
                  SizedBox(
                    width: w,
                    child: Panel(
                      padding: const EdgeInsets.all(Insets.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(s.$1, style: AppType.number(c.inkFaint, size: 15)),
                              const SizedBox(width: 12),
                              Icon(s.$2, size: 17, color: c.jade),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(s.$3, style: AppType.title(c.ink, size: 17)),
                          const SizedBox(height: 10),
                          Text(s.$4, style: AppType.body(c.inkMuted, size: 13, height: 1.65)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
