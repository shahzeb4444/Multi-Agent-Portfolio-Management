import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/formatters.dart';

/// ---------------------------------------------------------------------------
/// Primitives
///
/// Two rules run through all of these:
///   1. Anything interactive is reachable by keyboard, shows a visible focus
///      ring, and carries a Semantics label. On the web that is not optional.
///   2. Every animation goes through `context.motion(...)`, so "reduce motion"
///      genuinely means zero.
/// ---------------------------------------------------------------------------

/// The workhorse container.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Insets.lg),
    this.accent,
    this.raised = false,
    this.sunken = false,
    this.radius = Corners.lg,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Draws a 2px rule down the leading edge — used sparingly, for panels that
  /// belong to an asset class or carry a status.
  final Color? accent;
  final bool raised;
  final bool sunken;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: sunken ? c.surfaceSunken : (raised ? c.surfaceRaised : c.surface),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.border),
        boxShadow: c.isDark || !raised
            ? null
            : [BoxShadow(color: const Color(0x0F101A16), blurRadius: 18, offset: const Offset(0, 4))],
      ),
      // The accent rule is overlaid rather than laid out beside the content:
      // a stretched Row here would demand an infinite height from a panel
      // inside a scroll view.
      child: accent == null
          ? Padding(padding: padding, child: child)
          : Stack(
              children: [
                Padding(padding: padding, child: child),
                Positioned(
                  left: 0,
                  top: 14,
                  bottom: 14,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Small uppercase label above a block of content.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Text(text.toUpperCase(), style: AppType.eyebrow(color ?? c.inkFaint));
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.trailing,
    this.size = 22,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Eyebrow(eyebrow!),
                const SizedBox(height: 8),
              ],
              Semantics(
                header: true,
                child: Text(title, style: AppType.title(c.ink, size: size)),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 7),
                Text(subtitle!, style: AppType.body(c.inkMuted, size: 14)),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: Insets.md), trailing!],
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// Buttons
/// ---------------------------------------------------------------------------
enum ButtonTone { primary, secondary, ghost, danger }

class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.tone = ButtonTone.secondary,
    this.icon,
    this.dense = false,
    this.expand = false,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonTone tone;
  final IconData? icon;
  final bool dense;
  final bool expand;
  final String? tooltip;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final enabled = widget.onPressed != null;

    late Color bg, fg, border;
    switch (widget.tone) {
      case ButtonTone.primary:
        bg = _hover ? Color.lerp(c.jade, c.ink, 0.12)! : c.jade;
        fg = c.isDark ? const Color(0xFF04140D) : Colors.white;
        border = Colors.transparent;
      case ButtonTone.secondary:
        bg = _hover ? c.surfaceRaised : (c.isDark ? c.surface : Colors.white);
        fg = c.ink;
        border = _hover ? c.borderStrong : c.border;
      case ButtonTone.ghost:
        bg = _hover ? c.jadeSoft : Colors.transparent;
        fg = _hover ? c.jade : c.inkMuted;
        border = Colors.transparent;
      case ButtonTone.danger:
        bg = _hover ? c.negative.withValues(alpha: 0.16) : c.negative.withValues(alpha: 0.10);
        fg = c.negative;
        border = c.negative.withValues(alpha: 0.34);
    }

    if (!enabled) {
      bg = c.isDark ? c.surfaceSunken : c.surfaceSunken;
      fg = c.inkFaint;
      border = c.hairline;
    }

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: widget.dense ? 14 : 16, color: fg),
          const SizedBox(width: 7),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(
              fg,
              size: widget.dense ? 12.5 : 13.5,
              weight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ),
      ],
    );

    Widget button = AnimatedContainer(
      duration: context.motion(Motion.quick),
      curve: Motion.enter,
      padding: EdgeInsets.symmetric(
        horizontal: widget.dense ? 12 : 18,
        vertical: widget.dense ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: border),
        boxShadow: _focus
            ? [BoxShadow(color: c.focus.withValues(alpha: 0.45), blurRadius: 0, spreadRadius: 2.5)]
            : null,
      ),
      child: content,
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() => _hover = v && enabled),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(onTap: widget.onPressed, child: button),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Tags & chips
/// ---------------------------------------------------------------------------
class Tag extends StatelessWidget {
  const Tag(
    this.label, {
    super.key,
    this.color,
    this.icon,
    this.filled = true,
    this.dense = false,
    this.tooltip,
  });

  final String label;
  final Color? color;
  final IconData? icon;
  final bool filled;
  final bool dense;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = color ?? c.inkMuted;
    final w = Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: filled ? tint.withValues(alpha: c.isDark ? 0.13 : 0.09) : Colors.transparent,
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(color: tint.withValues(alpha: filled ? 0.24 : 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 10 : 12, color: tint),
            const SizedBox(width: 5),
          ],
          // Wraps rather than overflows when a label is wider than its line.
          Flexible(
            child: Text(
              label,
              style: AppType.body(tint, size: dense ? 10.5 : 11.5, weight: FontWeight.w600, height: 1.2),
            ),
          ),
        ],
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// A segmented control. Used for the answer/reasoning switch, asset filters and
/// anything else with 2–4 exclusive options.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labels,
    this.icons,
    this.tooltips,
    this.dense = false,
    this.expand = false,
  });

  final T value;
  final List<T> options;
  final ValueChanged<T> onChanged;
  final String Function(T)? labels;
  final IconData? Function(T)? icons;
  final String Function(T)? tooltips;
  final bool dense;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final control = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final o in options)
            expand
                ? Expanded(child: _segment(context, c, o))
                : _segment(context, c, o),
        ],
      ),
    );

    if (expand) return control;

    // A segmented control sizes to its labels, and labels are translated,
    // re-worded and re-rendered in whatever font actually loads. Rather than
    // let a few pixels of overshoot produce an overflow stripe, scale the
    // control down to fit. At the sizes this happens at the shrink is
    // imperceptible; it only ever engages when the alternative is a broken
    // layout.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: control,
    );
  }

  static Widget _maybeFlexible(bool flexible, Widget child) =>
      flexible ? Flexible(child: child) : child;

  Widget _segment(BuildContext context, AppPalette c, T o) {
    final selected = o == value;
    final label = labels?.call(o) ?? o.toString();
    final icon = icons?.call(o);
    final tip = tooltips?.call(o);

    Widget seg = AnimatedContainer(
      duration: context.motion(Motion.quick),
      curve: Motion.enter,
      padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 14, vertical: dense ? 6 : 8),
      decoration: BoxDecoration(
        color: selected ? (c.isDark ? c.surfaceRaised : Colors.white) : Colors.transparent,
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(color: selected ? c.border : Colors.transparent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: selected ? c.jade : c.inkFaint),
            const SizedBox(width: 6),
          ],
          // When the control stretches, each segment is bounded, so a long
          // label has to be allowed to ellipsize rather than overflow.
          _maybeFlexible(
            expand,
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(
                selected ? c.ink : c.inkMuted,
                size: dense ? 11.5 : 12.5,
                weight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );

    if (tip != null) seg = Tooltip(message: tip, child: seg);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      label: label,
      child: _Pressable(onTap: () => onChanged(o), child: seg),
    );
  }
}

/// Keyboard-focusable tap target with a visible ring — used by anything that
/// isn't an AppButton but still needs to be operable without a mouse.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap();
          return null;
        }),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Corners.sm),
            boxShadow: _focus
                ? [BoxShadow(color: c.focus.withValues(alpha: 0.5), blurRadius: 0, spreadRadius: 2)]
                : null,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Public wrapper so pages can make arbitrary content keyboard-operable.
class Pressable extends StatelessWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.semanticLabel});

  final Widget child;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final w = _Pressable(onTap: onTap, child: child);
    return semanticLabel == null
        ? w
        : Semantics(button: true, label: semanticLabel, child: w);
  }
}

/// A card that lifts on hover. Used for lists of holdings, signals, sessions.
class HoverCard extends StatefulWidget {
  const HoverCard({
    super.key,
    required this.child,
    this.onTap,
    this.accent,
    this.padding = const EdgeInsets.all(Insets.md),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? accent;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  State<HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<HoverCard> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final interactive = widget.onTap != null;

    final card = AnimatedContainer(
      duration: context.motion(Motion.quick),
      curve: Motion.enter,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: _hover && interactive ? c.surfaceRaised : c.surface,
        borderRadius: BorderRadius.circular(Corners.lg),
        border: Border.all(
          color: _focus ? c.focus : (_hover && interactive ? c.borderStrong : c.border),
          width: _focus ? 2 : 1,
        ),
      ),
      child: widget.child,
    );

    final withAccent = widget.accent == null
        ? card
        : Stack(
            children: [
              card,
              Positioned(
                left: 0,
                top: 14,
                bottom: 14,
                child: Container(
                  width: 3,
                  decoration: BoxDecoration(
                    color: widget.accent,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
                  ),
                ),
              ),
            ],
          );

    if (!interactive) return withAccent;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap!();
            return null;
          }),
        },
        child: GestureDetector(onTap: widget.onTap, child: withAccent),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Numbers
/// ---------------------------------------------------------------------------

/// A headline figure with an optional delta underneath.
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    this.deltaLabel,
    this.size = 26,
    this.help,
    this.valueColor,
  });

  final String label;
  final String value;
  final double? delta;
  final String? deltaLabel;
  final double size;
  final String? help;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Eyebrow(label)),
            if (help != null) ...[
              const SizedBox(width: 5),
              Tooltip(
                message: help!,
                child: Icon(Icons.info_outline_rounded, size: 12, color: c.inkFaint),
              ),
            ],
          ],
        ),
        const SizedBox(height: 9),
        Text(
          value,
          style: AppType.number(valueColor ?? c.ink, size: size),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (delta != null || deltaLabel != null) ...[
          const SizedBox(height: 7),
          DeltaLabel(delta: delta, label: deltaLabel),
        ],
      ],
    );
  }
}

class DeltaLabel extends StatelessWidget {
  const DeltaLabel({super.key, this.delta, this.label, this.size = 12.5});

  final double? delta;
  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final positive = (delta ?? 0) >= 0;
    final tint = delta == null ? c.inkMuted : (positive ? c.positive : c.negative);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (delta != null) ...[
          // A shape as well as a colour — colour alone fails for the ~8% of
          // men with a red/green deficiency, which is a lot of a Pakistani
          // investor base.
          Icon(
            positive ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: size,
            color: tint,
          ),
          const SizedBox(width: 3),
          Text(
            Money.pct(delta!, sign: false),
            style: AppType.mono(tint, size: size, weight: FontWeight.w600),
          ),
        ],
        if (label != null) ...[
          if (delta != null) const SizedBox(width: 7),
          Flexible(
            child: Text(
              label!,
              style: AppType.body(c.inkFaint, size: size - 0.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// Confidence expressed as a bar plus a number. Never as a bare percentage —
/// a lone "0.62" tells a user nothing about whether to trust it.
class ConfidenceMeter extends StatelessWidget {
  const ConfidenceMeter({
    super.key,
    required this.value,
    this.width = 64,
    this.showLabel = true,
    this.compact = false,
  });

  final double value;
  final double width;
  final bool showLabel;
  final bool compact;

  static String band(double v) {
    if (v >= 0.95) return 'Near-certain';
    if (v >= 0.85) return 'High';
    if (v >= 0.7) return 'Moderate';
    if (v >= 0.5) return 'Low — check it';
    return 'Very low';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = value >= 0.85 ? c.positive : (value >= 0.7 ? c.caution : c.negative);
    return Tooltip(
      message: '${(value * 100).toStringAsFixed(0)}% confidence — ${band(value)}.\n'
          'Below 85% we hold the entry for you to review.',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: width,
            height: 5,
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: c.hairline),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0.02, 1),
              child: Container(
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ),
          if (showLabel) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                compact
                    ? '${(value * 100).toStringAsFixed(0)}%'
                    : '${(value * 100).toStringAsFixed(0)}% · ${band(value)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.mono(tint, size: 11.5, weight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Horizontal progress with an optional marker (used for nisab, goals).
class ProgressRail extends StatelessWidget {
  const ProgressRail({
    super.key,
    required this.fraction,
    this.color,
    this.height = 8,
    this.markerFraction,
    this.markerLabel,
  });

  final double fraction;
  final Color? color;
  final double height;
  final double? markerFraction;
  final String? markerLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = color ?? c.jade;
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(height / 2),
                border: Border.all(color: c.hairline),
              ),
            ),
            AnimatedContainer(
              duration: context.motion(Motion.slow),
              curve: Motion.emphasised,
              width: box.maxWidth * fraction.clamp(0, 1),
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(height / 2),
              ),
            ),
            if (markerFraction != null)
              Positioned(
                left: (box.maxWidth * markerFraction!.clamp(0, 1)) - 1,
                top: -2,
                bottom: -2,
                child: Tooltip(
                  message: markerLabel ?? '',
                  child: Container(width: 2, color: c.ink.withValues(alpha: 0.55)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Structure helpers
/// ---------------------------------------------------------------------------
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.vertical = false, this.length});

  final bool vertical;
  final double? length;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return vertical
        ? Container(width: 1, height: length, color: c.hairline)
        : Container(height: 1, width: length, color: c.hairline);
  }
}

/// Key/value row used inside detail panels.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.mono = false,
    this.help,
    this.trailing,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool mono;
  final String? help;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Row(
              children: [
                Flexible(
                  child: Text(label, style: AppType.body(c.inkMuted, size: 12.5)),
                ),
                if (help != null) ...[
                  const SizedBox(width: 5),
                  Tooltip(
                    message: help!,
                    child: Icon(Icons.info_outline_rounded, size: 12, color: c.inkFaint),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: trailing ??
                Text(
                  value,
                  textAlign: TextAlign.right,
                  style: mono
                      ? AppType.mono(valueColor ?? c.ink, size: 12.5, weight: FontWeight.w500)
                      : AppType.body(valueColor ?? c.ink, size: 12.5, weight: FontWeight.w500),
                ),
          ),
        ],
      ),
    );
  }
}

/// A callout. Tone maps to colour *and* to an icon, never colour alone.
enum CalloutTone { info, warn, danger, good }

class Callout extends StatelessWidget {
  const Callout({
    super.key,
    required this.text,
    this.tone = CalloutTone.info,
    this.title,
    this.dense = false,
  });

  final String text;
  final CalloutTone tone;
  final String? title;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (tint, icon) = switch (tone) {
      CalloutTone.info => (c.lapis, Icons.info_outline_rounded),
      CalloutTone.warn => (c.caution, Icons.error_outline_rounded),
      CalloutTone.danger => (c.negative, Icons.report_gmailerrorred_rounded),
      CalloutTone.good => (c.positive, Icons.check_circle_outline_rounded),
    };
    return Container(
      padding: EdgeInsets.all(dense ? 10 : 13),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: c.isDark ? 0.09 : 0.06),
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: tint.withValues(alpha: 0.26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: dense ? 14 : 16, color: tint),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!, style: AppType.body(tint, size: 12.5, weight: FontWeight.w700)),
                  const SizedBox(height: 3),
                ],
                Text(text, style: AppType.body(c.inkMuted, size: dense ? 12 : 12.5, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Monospaced block for raw SMS/email, with optional highlighted spans. The
/// highlight is what turns "trust us" into "here is the exact text we read it
/// from".
class RawTextBlock extends StatelessWidget {
  const RawTextBlock({
    super.key,
    required this.text,
    this.highlights = const [],
    this.highlightColor,
    this.maxLines,
  });

  final String text;
  final List<String> highlights;
  final Color? highlightColor;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = highlightColor ?? c.jade;

    final spans = <TextSpan>[];
    final marks = List<bool>.filled(text.length, false);
    for (final h in highlights) {
      if (h.isEmpty) continue;
      var from = 0;
      while (true) {
        final i = text.indexOf(h, from);
        if (i == -1) break;
        for (var k = i; k < i + h.length && k < marks.length; k++) {
          marks[k] = true;
        }
        from = i + h.length;
      }
    }

    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      final boundary = i == text.length || marks[i] != marks[i - 1];
      if (!boundary) continue;
      final chunk = text.substring(start, i);
      spans.add(
        TextSpan(
          text: chunk,
          style: marks[start]
              ? AppType.mono(c.ink, size: 12, height: 1.65).copyWith(
                  backgroundColor: tint.withValues(alpha: c.isDark ? 0.20 : 0.16),
                  fontWeight: FontWeight.w600,
                )
              : AppType.mono(c.inkMuted, size: 12, height: 1.65),
        ),
      );
      start = i;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.hairline),
      ),
      child: SelectableText.rich(
        TextSpan(children: spans),
        maxLines: maxLines,
      ),
    );
  }
}

/// Reveal-on-scroll wrapper. Deliberately cheap: one opacity + one small
/// translate, no blur, no scale, and disabled entirely under reduce-motion.
class FadeIn extends StatefulWidget {
  const FadeIn({super.key, required this.child, this.delayMs = 0, this.offset = 14});

  final Widget child;
  final int delayMs;
  final double offset;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_c.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, widget.offset * (1 - t)), child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Responsive column/row: side by side when there is room, stacked when not.
class Responsive extends StatelessWidget {
  const Responsive({
    super.key,
    required this.children,
    this.flexes,
    this.gap = Insets.md,
    this.breakpoint = Breakpoints.medium,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final List<Widget> children;
  final List<int>? flexes;
  final double gap;
  final double breakpoint;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= breakpoint;
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(flex: flexes?[i] ?? 1, child: children[i]),
        ],
      ],
    );
  }
}

/// An empty state that says what to do next rather than just what is missing.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 30, color: c.inkFaint),
          const SizedBox(height: 14),
          Text(title, style: AppType.title(c.ink, size: 17), textAlign: TextAlign.center),
          const SizedBox(height: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Text(
              body,
              style: AppType.body(c.inkMuted, size: 13),
              textAlign: TextAlign.center,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// Marks figures or examples that ship with the app rather than come from the
/// user's account: reference rates, illustrative tax totals, pre-run agent
/// sessions. Shown outside demo mode, where everything else is the user's own.
class SampleLabel extends StatelessWidget {
  const SampleLabel({super.key, this.label = 'Sample data', this.tooltip});

  final String label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Tag(
      label,
      color: c.caution,
      icon: Icons.science_outlined,
      dense: true,
      tooltip: tooltip ??
          'Fixed reference figures that ship with the app. They are not live and do not '
              'come from your account.',
    );
  }
}

/// Says where a rate came from (D10): the amber "Sample rate" label for a
/// built-in figure, or a jade "Your rate" tag, dated, for one the user
/// entered in Settings › My rates.
class RateSourceLabel extends StatelessWidget {
  const RateSourceLabel({
    super.key,
    required this.sample,
    this.updatedAt,
    this.sampleLabel = 'Sample rate',
    this.mineLabel = 'Your rate',
  });

  final bool sample;
  final DateTime? updatedAt;
  final String sampleLabel;
  final String mineLabel;

  @override
  Widget build(BuildContext context) {
    if (sample) {
      return SampleLabel(
        label: sampleLabel,
        tooltip: 'A fixed reference figure that ships with the app, not a live quote. '
            'Enter your own in Settings › My rates.',
      );
    }
    final when = updatedAt;
    return Tag(
      mineLabel,
      color: context.palette.jade,
      icon: Icons.edit_note_rounded,
      dense: true,
      tooltip: when == null
          ? 'You entered this in Settings › My rates.'
          : 'You entered this in Settings › My rates on ${Dates.long(when)}.',
    );
  }
}

/// Reading bank SMS, email and notifications is out of scope for now (D2).
/// Outside demo mode this replaces anything that would show detected
/// messages, so nothing demo-made acts on the user's holdings.
class AutoCaptureComingLater extends StatelessWidget {
  const AutoCaptureComingLater({super.key, this.action, this.dense = false});

  final Widget? action;
  final bool dense;

  static const String title = 'Auto-capture: coming later';
  static const String text = 'Reading bank SMS, email and notifications is not part of this '
      'version, so nothing is read from your phone or inbox. Add and update your holdings by '
      'hand; every entry is saved to your account.';

  @override
  Widget build(BuildContext context) {
    final callout = Callout(
      key: const ValueKey('auto-capture-coming-later'),
      tone: CalloutTone.info,
      title: title,
      text: text,
      dense: dense,
    );
    if (action == null) return callout;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [callout, const SizedBox(height: Insets.md), action!],
    );
  }
}

/// Editorial sub-tab bar for progressive disclosure on dense screens.
/// Keeps each tab focused on a single workflow without hiding features.
class EditorialSubTabBar extends StatelessWidget {
  const EditorialSubTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline, width: 1.0)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (int i = 0; i < tabs.length; i++) ...[
              InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(Corners.sm),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == selectedIndex ? c.jade : Colors.transparent,
                        width: 2.0,
                      ),
                    ),
                  ),
                  child: Text(
                    tabs[i],
                    style: AppType.body(
                      i == selectedIndex ? c.ink : c.inkMuted,
                      size: 13.5,
                      weight: i == selectedIndex ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
              if (i < tabs.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// Progressive disclosure wrapper: shows a clean, minimal summary by default
/// with an explicit "Show details" / "Hide details" toggle for extra detail.
class DetailDisclosure extends StatefulWidget {
  const DetailDisclosure({
    super.key,
    required this.child,
    this.showLabel = 'Show details',
    this.hideLabel = 'Hide details',
    this.initiallyExpanded = false,
  });

  final Widget child;
  final String showLabel;
  final String hideLabel;
  final bool initiallyExpanded;

  @override
  State<DetailDisclosure> createState() => _DetailDisclosureState();
}

class _DetailDisclosureState extends State<DetailDisclosure> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(Corners.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _expanded ? widget.hideLabel : widget.showLabel,
                  style: AppType.body(c.jade, size: 12.5, weight: FontWeight.w600),
                ),
                const SizedBox(width: 4),
                Icon(
                  _expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 16,
                  color: c.jade,
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: 8),
          widget.child,
        ],
      ],
    );
  }
}
