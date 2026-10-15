import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// The hero's product demo: a real Pakistani bank SMS turning into a portfolio
/// entry, in three beats. It is the whole product thesis in one card, which is
/// why it earns the space instead of a screenshot carousel.
///
/// Cheap by design — a 3-state timer and one AnimatedSwitcher, no continuous
/// animation. Under reduce-motion it holds on the final state and stops.
class HeroPreview extends StatefulWidget {
  const HeroPreview({super.key, this.comingLater = false});

  /// With sign-in the capture is not built yet, so the card is labelled a
  /// preview rather than "Live capture".
  final bool comingLater;

  @override
  State<HeroPreview> createState() => _HeroPreviewState();
}

class _HeroPreviewState extends State<HeroPreview> {
  int _step = 0;
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _step = 2;
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (!mounted) return;
      setState(() => _step = (_step + 1) % 3);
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
      raised: true,
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: c.jade, shape: BoxShape.circle),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.comingLater ? 'Capture preview · coming later' : 'Live capture',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.eyebrow(c.inkFaint),
                ),
              ),
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                AnimatedContainer(
                  duration: context.motion(Motion.quick),
                  width: i == _step ? 14 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: i == _step ? c.jade : c.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Insets.md),
          AnimatedSize(
            duration: context.motion(Motion.standard),
            curve: Motion.enter,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: context.motion(Motion.standard),
              child: KeyedSubtree(key: ValueKey(_step), child: _body(context, c)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppPalette c) {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.sms_outlined, size: 13, color: c.inkFaint),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Meezan (8558) · just now',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(c.inkFaint, size: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            const RawTextBlock(
              text: 'Meezan Bank: Rs.145,000.00 credited to A/c ***8820 from '
                  'RAZA AHMED via RAAST on 05-SEP-26 15:12. Avl Bal Rs.842,400.00',
            ),
            const SizedBox(height: 13),
            Text(
              'A message arrives. Nothing has happened yet.',
              style: AppType.body(c.inkMuted, size: 12.5),
            ),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_outlined, size: 13, color: c.lapis),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Parsed on your device',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(c.inkFaint, size: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            const RawTextBlock(
              text: 'Meezan Bank: Rs.145,000.00 credited to A/c ***8820 from '
                  'RAZA AHMED via RAAST on 05-SEP-26 15:12. Avl Bal Rs.842,400.00',
              highlights: ['Rs.145,000.00 credited', 'from RAZA AHMED', 'via RAAST'],
            ),
            const SizedBox(height: 13),
            _kv(c, 'Amount', 'PKR 1,45,000', 0.99),
            _kv(c, 'From', 'Raza Ahmed', 0.95),
            _kv(c, 'Looks like', 'Rent — Gulberg apartment', 0.71),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.help_outline_rounded, size: 13, color: c.brass),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Your call',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(c.inkFaint, size: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: c.jadeSoft,
                borderRadius: BorderRadius.circular(Corners.md),
                border: Border.all(color: c.jade.withValues(alpha: 0.28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Book PKR 1,45,000 as September rent against the Gulberg apartment?',
                    style: AppType.body(c.ink, size: 13, height: 1.5),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'The tenant link is inferred from eight identical monthly transfers — '
                    'not from anything the bank confirms.',
                    style: AppType.body(c.inkMuted, size: 11.5, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                AppButton(
                  label: 'Add to portfolio',
                  tone: ButtonTone.primary,
                  dense: true,
                  icon: Icons.check_rounded,
                  onPressed: () {},
                ),
                AppButton(label: 'Edit', tone: ButtonTone.secondary, dense: true, onPressed: () {}),
                AppButton(label: 'Not mine', tone: ButtonTone.ghost, dense: true, onPressed: () {}),
              ],
            ),
          ],
        );
    }
  }

  Widget _kv(AppPalette c, String k, String v, double conf) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(width: 78, child: Text(k, style: AppType.body(c.inkMuted, size: 12))),
            Expanded(
              child: Text(v, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600)),
            ),
            ConfidenceMeter(value: conf, width: 34, compact: true),
          ],
        ),
      );
}
