import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';
import 'entry_form.dart';
import 'holding_form.dart';
import 'load_gate.dart';

/// The holdings table and the per-holding detail sheet.
///
/// The columns are chosen to answer questions a Pakistani portfolio actually
/// raises: not just "what is it worth" but "where did that number come from",
/// "how old is it", "can I sell it this week" and "does it pass the screen".
class HoldingsTable extends StatelessWidget {
  const HoldingsTable({
    super.key,
    required this.holdings,
    required this.onOpen,
    this.showHeader = true,
  });

  final List<Holding> holdings;
  final ValueChanged<Holding> onOpen;

  /// False for a table that follows another one under the same column heads.
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compactNums = context.prefs.compactNumbers;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;

    if (holdings.isEmpty) {
      return const EmptyState(
        icon: Icons.inbox_outlined,
        title: 'Nothing here yet',
        body: 'Confirm something from the inbox, or add a holding manually.',
      );
    }

    return Column(
      children: [
        if (wide && showHeader) _headerRow(c),
        for (final h in holdings)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Row(
              holding: h,
              wide: wide,
              compactNums: compactNums,
              onTap: () => onOpen(h),
            ),
          ),
      ],
    );
  }

  Widget _headerRow(AppPalette c) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(
          children: [
            const Expanded(flex: 7, child: Eyebrow('Holding')),
            const Expanded(flex: 4, child: Eyebrow('Value')),
            const Expanded(flex: 4, child: Eyebrow('Gain')),
            const Expanded(flex: 5, child: Eyebrow('Priced by')),
            SizedBox(width: 26, child: Eyebrow('', color: c.inkFaint)),
          ],
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.holding,
    required this.wide,
    required this.compactNums,
    required this.onTap,
  });

  final Holding holding;
  final bool wide;
  final bool compactNums;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final h = holding;
    final tint = c.assetColor(h.assetClass.key);
    final stale = h.stalenessDays(context.app.today);
    final isStale = (h.valuationSource == ValuationSource.manual ||
            h.valuationSource == ValuationSource.estimated) &&
        stale >= 60;

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                h.name,
                style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (h.shariah == ShariahStatus.nonCompliant) ...[
              const SizedBox(width: 7),
              Tooltip(
                message: 'Fails your Shariah screen: ${h.shariah.blurb}',
                child: Icon(Icons.block_rounded, size: 12, color: c.negative),
              ),
            ] else if (h.shariah == ShariahStatus.review) ...[
              const SizedBox(width: 7),
              Tooltip(
                message: 'Borderline on your Shariah screen: ${h.shariah.blurb}',
                child: Icon(Icons.error_outline_rounded, size: 12, color: c.caution),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          h.subtitle,
          style: AppType.body(c.inkFaint, size: 11.5),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    final valueCol = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(
          Money.bare(h.value, compactStyle: compactNums),
          style: AppType.mono(c.ink, size: 13, weight: FontWeight.w600),
        ),
        if (h.quantity != null) ...[
          const SizedBox(height: 4),
          Text(
            '${_qty(h)} ${h.unit ?? ''}',
            style: AppType.mono(c.inkFaint, size: 11),
          ),
        ],
      ],
    );

    final gainCol = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        DeltaLabel(delta: h.gainPct, size: 12),
        const SizedBox(height: 4),
        Text(
          Money.bare(h.gain, compactStyle: compactNums),
          style: AppType.mono(h.gain >= 0 ? c.positive : c.negative, size: 11),
        ),
      ],
    );

    final sourceCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tag(
          h.valuationSource.label,
          color: switch (h.valuationSource) {
            ValuationSource.market => c.positive,
            ValuationSource.contractual => c.lapis,
            ValuationSource.manual => isStale ? c.caution : c.inkMuted,
            ValuationSource.estimated => c.caution,
          },
          dense: true,
          tooltip: h.valuationSource.blurb,
        ),
        const SizedBox(height: 5),
        Text(
          isStale ? '$stale days old' : Dates.relative(h.lastPriced, now: context.app.today),
          style: AppType.body(isStale ? c.caution : c.inkFaint, size: 10.5),
        ),
      ],
    );

    return HoverCard(
      onTap: onTap,
      accent: tint,
      padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
      semanticLabel: '${h.name}, ${h.subtitle}, worth '
          '${Money.bare(h.value, compactStyle: compactNums)} rupees, '
          '${h.gainPct >= 0 ? 'up' : 'down'} ${h.gainPct.abs().toStringAsFixed(1)} percent.',
      child: wide
          ? Row(
              children: [
                Expanded(flex: 7, child: identity),
                Expanded(flex: 4, child: valueCol),
                Expanded(flex: 4, child: gainCol),
                Expanded(flex: 5, child: sourceCol),
                SizedBox(
                  width: 26,
                  child: Icon(Icons.chevron_right_rounded, size: 17, color: c.inkFaint),
                ),
              ],
            )
          : Column(
              children: [
                Row(
                  children: [
                    Expanded(child: identity),
                    const SizedBox(width: 12),
                    valueCol,
                  ],
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(child: sourceCol),
                    gainCol,
                  ],
                ),
              ],
            ),
    );
  }

  static String _qty(Holding h) {
    final q = h.quantity!;
    if (q == q.roundToDouble() && q.abs() < 100000) return q.toStringAsFixed(0);
    return q.toStringAsFixed(q < 10 ? 3 : 2);
  }
}

/// Full detail for one holding. `onClose` is only set when this is embedded
/// somewhere that isn't already a page with its own back arrow — the
/// full-screen `HoldingDetailPage` below leaves it null.
class HoldingDetail extends StatelessWidget {
  const HoldingDetail({super.key, required this.holding, this.onClose, this.onDeleted});

  final Holding holding;
  final VoidCallback? onClose;

  /// Called after the holding was deleted from its edit form.
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final h = holding;
    final compactNums = context.prefs.compactNumbers;
    final tint = c.assetColor(h.assetClass.key);
    final stale = h.stalenessDays(context.app.today);
    final isStale = (h.valuationSource == ValuationSource.manual ||
            h.valuationSource == ValuationSource.estimated) &&
        stale >= 60;

    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tag(h.assetClass.label, color: tint, dense: true),
                    const SizedBox(height: 11),
                    Text(h.name, style: AppType.title(c.ink, size: 22)),
                    const SizedBox(height: 5),
                    Text(h.subtitle, style: AppType.body(c.inkMuted, size: 12.5)),
                  ],
                ),
              ),
              if (onClose != null)
                IconButton(
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, size: 18, color: c.inkFaint),
                  tooltip: 'Close',
                ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          Row(
            children: [
              Expanded(
                child: StatBlock(
                  label: 'Current value',
                  value: Money.bare(h.value, compactStyle: compactNums),
                  size: 22,
                ),
              ),
              Expanded(
                child: StatBlock(
                  label: 'Gain',
                  value: Money.bare(h.gain, compactStyle: compactNums),
                  size: 22,
                  delta: h.gainPct,
                  valueColor: h.gain >= 0 ? c.positive : c.negative,
                ),
              ),
            ],
          ),
          if (h.valueLow != null && h.valueHigh != null) ...[
            const SizedBox(height: Insets.md),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(Corners.md),
                border: Border.all(color: c.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Eyebrow('Honest range'),
                      const Spacer(),
                      Text(
                        '${Money.bare(h.valueLow!, compactStyle: true)} — '
                        '${Money.bare(h.valueHigh!, compactStyle: true)}',
                        style: AppType.mono(c.inkMuted, size: 11.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  ProgressRail(
                    fraction: ((h.value - h.valueLow!) / (h.valueHigh! - h.valueLow!)).clamp(0, 1),
                    color: tint,
                    height: 6,
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Pakistan has no transacted-price feed for this kind of asset. Carrying it '
                    'as a single number would be false precision, so we keep the range.',
                    style: AppType.body(c.inkFaint, size: 11, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: Insets.lg),
          const Hairline(),
          const SizedBox(height: Insets.sm),
          DetailRow(
            label: 'Invested',
            value: Money.bare(h.invested, compactStyle: compactNums),
            mono: true,
          ),
          if (h.quantity != null)
            DetailRow(
              label: 'Quantity',
              value: '${_Row._qty(h)} ${h.unit ?? ''}',
              mono: true,
            ),
          if (h.unitPrice != null)
            DetailRow(
              label: 'Unit price',
              value: Money.bare(h.unitPrice!, compactStyle: false),
              mono: true,
            ),
          if (h.incomePerMonth > 0)
            DetailRow(
              label: 'Income per month',
              value: Money.bare(h.incomePerMonth, compactStyle: compactNums),
              mono: true,
              valueColor: c.positive,
              help: 'Rent, profit or dividend this holding pays out.',
            ),
          DetailRow(label: 'Held at', value: h.institution),
          DetailRow(
            label: 'Liquidity',
            value: h.liquidity.label,
            help: h.liquidity.blurb,
          ),
          DetailRow(
            label: 'Priced by',
            value: h.valuationSource.label,
            help: h.valuationSource.blurb,
            valueColor: isStale ? c.caution : null,
          ),
          DetailRow(
            label: 'Last updated',
            value: '${Dates.long(h.lastPriced)} · ${stale}d ago',
            valueColor: isStale ? c.caution : null,
          ),
          if (h.shariah != ShariahStatus.notApplicable)
            DetailRow(
              label: 'Shariah screen',
              value: h.shariah.label,
              help: h.shariah.blurb,
              valueColor: switch (h.shariah) {
                ShariahStatus.compliant => c.positive,
                ShariahStatus.nonCompliant => c.negative,
                ShariahStatus.review => c.caution,
                ShariahStatus.notApplicable => null,
              },
            ),
          DetailRow(
            label: 'Zakat',
            value: h.zakatable ? 'In the base' : 'Excluded',
            help: h.zakatBasisNote ?? 'Counts toward your zakatable wealth at market value.',
            valueColor: h.zakatable ? c.brass : c.inkMuted,
          ),

          if (h.zakatBasisNote != null) ...[
            const SizedBox(height: Insets.md),
            Callout(tone: CalloutTone.info, dense: true, text: h.zakatBasisNote!),
          ],
          if (h.notes != null) ...[
            const SizedBox(height: 10),
            Callout(
              tone: h.tags.contains('Regulatory grey area') ? CalloutTone.warn : CalloutTone.info,
              dense: true,
              text: h.notes!,
            ),
          ],
          if (isStale) ...[
            const SizedBox(height: 10),
            Callout(
              tone: CalloutTone.warn,
              title: 'This number is $stale days old',
              text: 'Net worth, zakat and every goal projection inherit this error. '
                  'Property in Pakistan can move several percent in a quarter.',
            ),
          ],

          const SizedBox(height: Insets.lg),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (h.valuationSource == ValuationSource.manual ||
                  h.valuationSource == ValuationSource.estimated)
                AppButton(
                  key: const ValueKey('holding-revalue'),
                  label: 'Revalue',
                  tone: ButtonTone.primary,
                  dense: true,
                  icon: Icons.published_with_changes_rounded,
                  onPressed: () => showRevalueForm(context, h),
                ),
              AppButton(
                key: const ValueKey('holding-edit'),
                label: 'Edit',
                tone: ButtonTone.secondary,
                dense: true,
                icon: Icons.edit_outlined,
                onPressed: () async {
                  final result = await showHoldingForm(context, holding: h);
                  if (result == EntryResult.deleted) onDeleted?.call();
                },
              ),
              AppButton(
                label: 'History',
                tone: ButtonTone.secondary,
                dense: true,
                icon: Icons.history_rounded,
                onPressed: () {},
              ),
              AppButton(
                label: 'Ask the agents',
                tone: ButtonTone.secondary,
                dense: true,
                icon: Icons.forum_outlined,
                onPressed: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A holding, on its own page. Every asset used to open into a 420px side
/// panel on wide screens or a draggable sheet on narrow ones — two code paths
/// for what is really one job. This is the one job: a plain page with a back
/// arrow, so an asset is never harder to look at than the table it came from.
class HoldingDetailPage extends StatelessWidget {
  const HoldingDetailPage({super.key, required this.holding});

  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // Follow edits and revaluations; fall back to the snapshot if it is gone.
    final live = context.app.holdingById(holding.id) ?? holding;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 20, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded, size: 19, color: c.inkMuted),
                    tooltip: 'Back to portfolio',
                  ),
                  const SizedBox(width: 4),
                  Text('Portfolio', style: AppType.body(c.inkFaint, size: 12.5, weight: FontWeight.w600)),
                ],
              ),
            ),
            // This page covers the shell, so it shows its own save failures.
            const SaveErrorBanner(),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  Insets.page(context).left,
                  Insets.sm,
                  Insets.page(context).right,
                  Insets.xxl,
                ),
                child: HoldingDetail(
                  holding: live,
                  onDeleted: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
