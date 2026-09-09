import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A thin trust strip. Asking for SMS access in Pakistan means asking for OTPs,
/// balances and salary alerts — the most sensitive stream on the phone. The
/// answer to that has to be on the landing page, not buried in a policy.
class TrustRow extends StatelessWidget {
  const TrustRow({super.key});

  static const _points = [
    (Icons.phone_android_rounded, 'SMS parsed on device', 'Message bodies never leave your phone'),
    (Icons.filter_alt_outlined, 'Allow-listed senders only', 'Bank and broker short codes; OTPs discarded'),
    (Icons.how_to_reg_outlined, 'You confirm everything', 'Auto-capture proposes, it never posts'),
    (Icons.delete_outline_rounded, 'Disconnect deletes', 'Removing a source erases what came from it'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      padding: const EdgeInsets.all(Insets.lg),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.lg),
        border: Border.all(color: c.hairline),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = box.maxWidth > 980 ? 4 : (box.maxWidth > 560 ? 2 : 1);
          const gap = Insets.lg;
          final w = (box.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: Insets.md,
            children: [
              for (final p in _points)
                SizedBox(
                  width: w,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(p.$1, size: 15, color: c.jade),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.$2,
                              style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: 3),
                            Text(p.$3, style: AppType.body(c.inkFaint, size: 11.5, height: 1.45)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
