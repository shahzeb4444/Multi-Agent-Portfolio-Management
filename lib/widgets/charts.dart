import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';

/// ---------------------------------------------------------------------------
/// Charts
///
/// All hand-drawn with CustomPainter — no charting package. On Flutter web a
/// charting dependency is a meaningful chunk of the bundle for four chart
/// forms, and none of these need more than a path and a hover test.
///
/// Rules held throughout:
///   · one axis, never two scales in a frame
///   · 2px strokes, recessive grid, 2px surface gaps between stacked fills
///   · every mark that carries identity also carries a text label
///   · hover is not optional — a chart on a screen is an interactive object
/// ---------------------------------------------------------------------------

/// Net worth over time. One series, so no legend: the heading names it.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 190,
    this.color,
    this.compactNumbers = true,
  });

  final List<double> values;

  /// One label per point, used in the tooltip.
  final List<String> labels;
  final double height;
  final Color? color;
  final bool compactNumbers;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _hoverIndex;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = widget.color ?? c.jade;
    if (widget.values.length < 2) return SizedBox(height: widget.height);

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return MouseRegion(
          onHover: (e) {
            final i = ((e.localPosition.dx / w) * (widget.values.length - 1))
                .round()
                .clamp(0, widget.values.length - 1);
            if (i != _hoverIndex) setState(() => _hoverIndex = i);
          },
          onExit: (_) => setState(() => _hoverIndex = null),
          child: Semantics(
            label: 'Net worth trend. '
                'From ${Money.bare(widget.values.first, compactStyle: true)} '
                'to ${Money.bare(widget.values.last, compactStyle: true)} rupees '
                'over ${widget.values.length} months.',
            child: SizedBox(
              height: widget.height,
              width: w,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: Size(w, widget.height),
                      painter: _TrendPainter(
                        values: widget.values,
                        tint: tint,
                        grid: c.hairline,
                        surface: c.surface,
                        hoverIndex: _hoverIndex,
                        crosshair: c.inkFaint,
                      ),
                    ),
                  ),
                  if (_hoverIndex != null) _tooltip(context, c, w, tint),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tooltip(BuildContext context, AppPalette c, double w, Color tint) {
    final i = _hoverIndex!;
    final v = widget.values[i];
    final prev = i > 0 ? widget.values[i - 1] : v;
    final delta = prev == 0 ? 0.0 : (v - prev) / prev * 100;
    final x = (i / (widget.values.length - 1)) * w;
    const cardW = 168.0;
    final left = (x - cardW / 2).clamp(0.0, math.max(0.0, w - cardW)).toDouble();

    return Positioned(
      left: left,
      top: -6,
      child: IgnorePointer(
        child: Container(
          width: cardW,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: c.surfaceRaised,
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(color: c.borderStrong),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 14),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                i < widget.labels.length ? widget.labels[i] : '',
                style: AppType.eyebrow(c.inkFaint, size: 10),
              ),
              const SizedBox(height: 5),
              Text(
                'PKR ${Money.bare(v, compactStyle: widget.compactNumbers)}',
                style: AppType.mono(c.ink, size: 13.5, weight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              DeltaLabel(delta: delta, label: 'vs prior month', size: 11),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.tint,
    required this.grid,
    required this.surface,
    required this.crosshair,
    this.hoverIndex,
  });

  final List<double> values;
  final Color tint;
  final Color grid;
  final Color surface;
  final Color crosshair;
  final int? hoverIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = (maxV - minV).abs() < 1e-9 ? 1.0 : maxV - minV;
    const padTop = 18.0;
    const padBottom = 16.0;
    final plotH = size.height - padTop - padBottom;

    double xAt(int i) => (i / (values.length - 1)) * size.width;
    double yAt(double v) => padTop + plotH - ((v - minV) / span) * plotH * 0.86 - plotH * 0.07;

    // Recessive grid — three lines, no labels. The tooltip carries the numbers.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var k = 0; k <= 2; k++) {
      final y = padTop + plotH * (k / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final path = Path()..moveTo(xAt(0), yAt(values[0]));
    for (var i = 1; i < values.length; i++) {
      // Monotone-ish smoothing: horizontal control points only, so the curve
      // can never overshoot into values the data does not contain.
      final x0 = xAt(i - 1), y0 = yAt(values[i - 1]);
      final x1 = xAt(i), y1 = yAt(values[i]);
      final dx = (x1 - x0) / 2;
      path.cubicTo(x0 + dx, y0, x1 - dx, y1, x1, y1);
    }

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint.withValues(alpha: 0.26), tint.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = tint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Terminal marker, always visible so the "now" value is locatable.
    final lastX = xAt(values.length - 1), lastY = yAt(values.last);
    canvas.drawCircle(Offset(lastX, lastY), 5, Paint()..color = surface);
    canvas.drawCircle(
      Offset(lastX, lastY),
      4,
      Paint()
        ..color = tint
        ..style = PaintingStyle.fill,
    );

    if (hoverIndex != null) {
      final hx = xAt(hoverIndex!), hy = yAt(values[hoverIndex!]);
      canvas.drawLine(
        Offset(hx, padTop),
        Offset(hx, size.height - padBottom),
        Paint()
          ..color = crosshair.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
      // 2px surface ring keeps the marker legible over the fill.
      canvas.drawCircle(Offset(hx, hy), 6, Paint()..color = surface);
      canvas.drawCircle(Offset(hx, hy), 4.5, Paint()..color = tint);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.hoverIndex != hoverIndex || old.values != values || old.tint != tint;
}

/// A single stacked bar showing the shape of the portfolio. Segments render in
/// canonical asset-class order so colours never move when values do, separated
/// by a 2px surface gap.
class AllocationRail extends StatefulWidget {
  const AllocationRail({
    super.key,
    required this.segments,
    this.height = 14,
    this.compactNumbers = true,
    this.onTap,
  });

  final List<AllocSegment> segments;
  final double height;
  final bool compactNumbers;
  final ValueChanged<AllocSegment>? onTap;

  @override
  State<AllocationRail> createState() => _AllocationRailState();
}

class AllocSegment {
  const AllocSegment({required this.key, required this.label, required this.value, required this.color});

  final String key;
  final String label;
  final double value;
  final Color color;
}

class _AllocationRailState extends State<AllocationRail> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final total = widget.segments.fold(0.0, (s, e) => s + e.value);
    if (total <= 0) return SizedBox(height: widget.height);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Allocation: ${widget.segments.map((s) => '${s.label} '
              '${(s.value / total * 100).toStringAsFixed(0)} percent').join(', ')}.',
          child: SizedBox(
            height: widget.height,
            child: Row(
              children: [
                for (var i = 0; i < widget.segments.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: math.max(1, (widget.segments[i].value / total * 10000).round()),
                    child: MouseRegion(
                      onEnter: (_) => setState(() => _hover = i),
                      onExit: (_) => setState(() => _hover = null),
                      cursor: widget.onTap != null
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      child: GestureDetector(
                        onTap: widget.onTap == null
                            ? null
                            : () => widget.onTap!(widget.segments[i]),
                        child: Tooltip(
                          message: '${widget.segments[i].label}\n'
                              'PKR ${Money.bare(widget.segments[i].value, compactStyle: widget.compactNumbers)} · '
                              '${(widget.segments[i].value / total * 100).toStringAsFixed(1)}%',
                          child: AnimatedContainer(
                            duration: context.motion(Motion.quick),
                            decoration: BoxDecoration(
                              color: widget.segments[i].color.withValues(
                                alpha: _hover == null || _hover == i ? 1 : 0.42,
                              ),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Ranked horizontal bars. This is the primary allocation view rather than a
/// donut: angles are hard to compare, lengths are not, and every row here can
/// carry its own name, value and share as text.
class RankedBars extends StatelessWidget {
  const RankedBars({
    super.key,
    required this.rows,
    required this.compactNumbers,
    this.onTap,
    this.maxRows,
    this.showShare = true,
  });

  final List<RankedRow> rows;
  final bool compactNumbers;
  final ValueChanged<RankedRow>? onTap;
  final int? maxRows;
  final bool showShare;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final visible = maxRows == null ? rows : rows.take(maxRows!).toList();
    final total = rows.fold(0.0, (s, r) => s + r.value);
    final maxV = rows.isEmpty ? 1.0 : rows.map((r) => r.value).reduce(math.max);

    return Column(
      children: [
        for (final r in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Pressable(
              onTap: () => onTap?.call(r),
              semanticLabel: '${r.label}, PKR ${Money.bare(r.value, compactStyle: compactNumbers)}, '
                  '${(r.value / total * 100).toStringAsFixed(1)} percent',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(color: r.color, borderRadius: BorderRadius.circular(2)),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          r.label,
                          style: AppType.body(c.ink, size: 13, weight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'PKR ${Money.bare(r.value, compactStyle: compactNumbers)}',
                        style: AppType.mono(c.ink, size: 12.5, weight: FontWeight.w500),
                      ),
                      if (showShare) ...[
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${(r.value / total * 100).toStringAsFixed(1)}%',
                            textAlign: TextAlign.right,
                            style: AppType.mono(c.inkFaint, size: 12),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 7),
                  // 4px rounded data-end anchored to a zero baseline.
                  LayoutBuilder(
                    builder: (context, box) => Stack(
                      children: [
                        Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: c.surfaceSunken,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        AnimatedContainer(
                          duration: context.motion(Motion.slow),
                          curve: Motion.emphasised,
                          height: 6,
                          width: box.maxWidth * (r.value / maxV).clamp(0.008, 1),
                          decoration: BoxDecoration(
                            color: r.color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (r.note != null) ...[
                    const SizedBox(height: 5),
                    Text(r.note!, style: AppType.body(c.inkFaint, size: 11.5)),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class RankedRow {
  const RankedRow({
    required this.key,
    required this.label,
    required this.value,
    required this.color,
    this.note,
  });

  final String key;
  final String label;
  final double value;
  final Color color;
  final String? note;
}

/// Tiny sparkline for the market rail. No axes, no tooltip — the tile beside it
/// carries the number and the change.
class MiniSpark extends StatelessWidget {
  const MiniSpark({super.key, required this.values, required this.color, this.width = 62, this.height = 24});

  final List<double> values;
  final Color color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(width: width, height: height);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width, height),
        painter: _SparkPainter(values, color),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = (maxV - minV).abs() < 1e-9 ? 1.0 : maxV - minV;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final y = size.height - ((values[i] - minV) / span) * (size.height - 4) - 2;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}

/// A legend. Always present when two or more series share a frame, and it
/// carries text, so identity never rests on colour alone.
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.entries, this.compactNumbers = true, this.showValues = false});

  final List<AllocSegment> entries;
  final bool compactNumbers;
  final bool showValues;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final total = entries.fold(0.0, (s, e) => s + e.value);
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final e in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 6),
              Text(e.label, style: AppType.body(c.inkMuted, size: 11.5)),
              const SizedBox(width: 5),
              Text(
                showValues
                    ? 'PKR ${Money.bare(e.value, compactStyle: compactNumbers)}'
                    : '${(e.value / total * 100).toStringAsFixed(0)}%',
                style: AppType.mono(c.ink, size: 11.5, weight: FontWeight.w600),
              ),
            ],
          ),
      ],
    );
  }
}
