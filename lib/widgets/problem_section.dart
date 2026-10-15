import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// "Why Pakistan" — four tiles, no essay.
///
/// Each one is a concrete thing a foreign portfolio app gets wrong here, paired
/// with what this product does instead. Short on purpose: the demo is one click
/// away and does the arguing better than a landing page can.
class BuiltForPakistanBand extends StatelessWidget {
  const BuiltForPakistanBand({super.key, this.accounts = false});

  /// True when the app runs with sign-in and saved data (Supabase mode):
  /// the copy then says what is true there, not what the demo shows.
  final bool accounts;

  static const _tiles = [
    (
      Icons.link_off_rounded,
      'No Plaid, no open banking',
      'The State Bank has no open-banking framework, so no aggregator can hand an app '
          'your accounts. Every financial event still leaves a trace though — a bank SMS, '
          'an AMC email, a broker\'s contract note. We read those instead.',
      'SMS + email capture, parsed on device'
    ),
    (
      Icons.groups_2_outlined,
      'The assets nobody models',
      'Around 41% of Pakistani savers use a committee. Gold is bought by the tola. '
          'National Savings pays a rate the policy rate never touches. A plot file is a '
          'real asset with no registry, no price feed and no ticker.',
      'All eight of them, first class'
    ),
    (
      Icons.balance_rounded,
      'Two systems, one balance sheet',
      'Zakat runs on a lunar year and taxes what you own. FBR runs July to June and '
          'taxes what you earned. An asset can be zakatable and untaxed, or taxed and '
          'zakat-exempt. Both are worked out here, line by line.',
      'Zakat worksheet + CGT and filer status'
    ),
    (
      Icons.trending_down_rounded,
      'Numbers that go stale',
      'A plot valued nine months ago quietly corrupts your net worth, your zakat and '
          'every goal you are tracking. We date every valuation, say who produced it, '
          'and carry a range where a single number would be false precision.',
      'Staleness and confidence, everywhere'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          eyebrow: 'Why this is a different product here',
          title: 'A foreign portfolio app is wrong in Pakistan\nbefore you enter anything.',
          size: 30,
        ),
        const SizedBox(height: Insets.xl),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth > 1080 ? 4 : (box.maxWidth > 640 ? 2 : 1);
            const gap = Insets.md;
            final w = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final t in _tiles)
                  SizedBox(
                    width: w,
                    child: _Tile(
                      // The capture is not built yet when there are accounts.
                      tile: accounts && identical(t, _tiles.first)
                          ? (t.$1, t.$2, t.$3, 'SMS + email capture: coming later')
                          : t,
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

class _Tile extends StatelessWidget {
  const _Tile({required this.tile});

  final (IconData, String, String, String) tile;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return HoverCard(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(tile.$1, size: 19, color: c.jade),
          const SizedBox(height: 15),
          Text(tile.$2, style: AppType.title(c.ink, size: 16)),
          const SizedBox(height: 10),
          Text(tile.$3, style: AppType.body(c.inkMuted, size: 12.5, height: 1.6)),
          const SizedBox(height: 15),
          const Hairline(),
          const SizedBox(height: 11),
          Row(
            children: [
              Icon(Icons.check_rounded, size: 12, color: c.jade),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  tile.$4,
                  style: AppType.body(c.jade, size: 11.5, weight: FontWeight.w600, height: 1.4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
