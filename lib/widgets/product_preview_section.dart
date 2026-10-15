import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'nav_bar.dart' show Wordmark;

/// The landing page's top bar. Deliberately thin: a wordmark, three anchors,
/// a theme switch and the one button that matters.
class LandingNav extends StatelessWidget {
  const LandingNav({
    super.key,
    required this.onEnter,
    required this.onJump,
    this.enterLabel = 'Open the demo',
    this.enterLabelCompact = 'Demo',
  });

  final VoidCallback onEnter;
  final ValueChanged<String> onJump;
  final String enterLabel;
  final String enterLabelCompact;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final theme = AppTheme.of(context);
    final compact = Breakpoints.isCompact(context);

    return Container(
      decoration: BoxDecoration(
        color: c.canvas.withValues(alpha: 0.88),
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      padding: EdgeInsets.symmetric(horizontal: compact ? 18 : 40, vertical: 14),
      child: Row(
        children: [
          Wordmark(size: compact ? 17 : 19, gloss: !compact),
          // The anchor links live inside the flexible middle, so however wide
          // the labels render they can never push the bar into an overflow.
          if (compact)
            const Spacer()
          else
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  children: [
                    _NavLink(label: 'Why Pakistan', onTap: () => onJump('why')),
                    const SizedBox(width: 4),
                    _NavLink(label: 'How it works', onTap: () => onJump('how')),
                    const SizedBox(width: 4),
                    _NavLink(label: 'Faithfulness', onTap: () => onJump('faith')),
                    const SizedBox(width: Insets.md),
                  ],
                ),
              ),
            ),
          Tooltip(
            message: c.isDark ? 'Switch to light' : 'Switch to dark',
            child: Pressable(
              onTap: () => theme.setPrefs(
                theme.prefs.copyWith(
                  brightness: c.isDark ? AppBrightness.light : AppBrightness.dark,
                ),
              ),
              semanticLabel: 'Toggle theme',
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Corners.md),
                  border: Border.all(color: c.border),
                ),
                child: Icon(
                  c.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 16,
                  color: c.inkMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          AppButton(
            label: compact ? enterLabelCompact : enterLabel,
            tone: ButtonTone.primary,
            dense: true,
            icon: Icons.arrow_forward_rounded,
            onPressed: onEnter,
          ),
        ],
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  const _NavLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Pressable(
        onTap: widget.onTap,
        semanticLabel: widget.label,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            widget.label,
            style: AppType.body(
              _hover ? c.ink : c.inkMuted,
              size: 13,
              weight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
