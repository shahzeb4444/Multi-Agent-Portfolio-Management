import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'live_intelligence_section.dart';

/// The hero. One screen, one claim, one demo — then straight into the product.
class LandingHero extends StatelessWidget {
  const LandingHero({
    super.key,
    required this.onEnter,
    required this.onHow,
    this.enterLabel = 'Open the demo',
    this.accounts = false,
  });

  final VoidCallback onEnter;
  final String enterLabel;
  final VoidCallback onHow;

  /// True when the app runs with sign-in and saved data (Supabase mode):
  /// the copy then says what is true there, not what the demo shows.
  final bool accounts;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compact = Breakpoints.isCompact(context);

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          constraints: const BoxConstraints(maxWidth: 360),
          decoration: BoxDecoration(
            color: c.jadeSoft,
            borderRadius: BorderRadius.circular(Corners.pill),
            border: Border.all(color: c.jade.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: c.jade, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  compact
                      ? 'Built for Pakistan'
                      : 'Built for Pakistan, where there is no Plaid',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(c.jade, size: 11.5, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Insets.lg),
        Text(
          'Your whole financial life —\nnot just the part with an API.',
          style: AppType.display(
            c.ink,
            size: compact ? 34 : 52,
            height: 1.08,
            tracking: compact ? -1.0 : -1.8,
          ),
        ),
        const SizedBox(height: Insets.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            accounts
                ? 'Plot files, committees, National Savings certificates, gold by the tola, '
                    'a PSX account and a Wise balance, entered by hand and saved to your '
                    'account. Reading the SMS and email your banks already send you is '
                    'coming later.'
                : 'Plot files, committees, National Savings certificates, gold by the tola, '
                    'a PSX account and a Wise balance. Mizan reads the SMS and email your banks '
                    'and brokers already send you, proposes the entry, and waits for you to say yes.',
            style: AppType.body(c.inkMuted, size: compact ? 14 : 15.5, height: 1.65),
          ),
        ),
        const SizedBox(height: Insets.lg),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            AppButton(
              label: enterLabel,
              tone: ButtonTone.primary,
              icon: Icons.arrow_forward_rounded,
              onPressed: onEnter,
            ),
            AppButton(
              label: 'How the capture works',
              tone: ButtonTone.secondary,
              icon: Icons.play_circle_outline_rounded,
              onPressed: onHow,
            ),
          ],
        ),
        const SizedBox(height: Insets.lg),
        Wrap(
          spacing: Insets.lg,
          runSpacing: Insets.md,
          children: const [
            _Stat(value: '8', label: 'asset classes,\nincluding committees'),
            _Stat(value: '0', label: 'banking APIs\nrequired'),
            _Stat(value: '2', label: 'answers: the short one\nand the whole working'),
          ],
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 44 : 72),
      child: Responsive(
        flexes: const [6, 5],
        gap: Insets.xxl,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [copy, HeroPreview(comingLater: accounts)],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(value, style: AppType.number(c.jade, size: 26)),
        const SizedBox(width: 11),
        Flexible(
          child: Text(label, style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
        ),
      ],
    );
  }
}
