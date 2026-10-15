import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'nav_bar.dart' show Wordmark;

/// One line of footer. Anything more on a page this short would be filler.
class LandingFooter extends StatelessWidget {
  const LandingFooter({super.key, this.accounts = false});

  /// True when the app runs with sign-in and saved data (Supabase mode):
  /// the copy then says what is true there, not what the demo shows.
  final bool accounts;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Hairline(),
        const SizedBox(height: Insets.lg),
        Wrap(
          spacing: Insets.lg,
          runSpacing: Insets.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            const Wordmark(size: 17),
            Text(
              'Final year project · FAST NUCES Islamabad · faithfulness of explanations in '
              'multi-agent financial debate systems',
              style: AppType.body(c.inkFaint, size: 11.5, height: 1.5),
            ),
            Text(
              accounts
                  ? 'Your entries are yours; rates and agent debates are samples. '
                      'Not financial advice.'
                  : 'Demo data throughout. Not financial advice.',
              style: AppType.body(c.inkFaint, size: 11.5),
            ),
          ],
        ),
      ],
    );
  }
}
