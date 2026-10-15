import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'security_section.dart';

/// Closing band: the trust strip, then one CTA. No newsletter, no logo wall.
class FinalCtaBand extends StatelessWidget {
  const FinalCtaBand({super.key, required this.onEnter, this.enterLabel = 'Open the demo'});

  final VoidCallback onEnter;
  final String enterLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compact = Breakpoints.isCompact(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TrustRow(),
        const SizedBox(height: Insets.xl),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? Insets.lg : Insets.xxl,
            vertical: compact ? Insets.xl : 44,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Corners.xl),
            border: Border.all(color: c.border),
          ),
          child: Responsive(
            flexes: const [7, 4],
            gap: Insets.xl,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'The demo is the whole product.',
                    style: AppType.display(c.ink, size: compact ? 26 : 34, tracking: -1.1),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'A full Pakistani balance sheet, ten messages waiting in the inbox, three '
                    'agent debates and a counterfactual harness you can run yourself. No '
                    'sign-up, nothing connected to a real bank.',
                    style: AppType.body(c.inkMuted, size: 14, height: 1.65),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    label: enterLabel,
                    tone: ButtonTone.primary,
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    onPressed: onEnter,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Proof of concept · front end only',
                    textAlign: TextAlign.center,
                    style: AppType.body(c.inkFaint, size: 11.5),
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
