import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../web_utils.dart' if (dart.library.io) '../web_utils_stub.dart' as web_utils;
import '../widgets/common_widgets.dart';
import '../widgets/tradingview_chart.dart';

/// ---------------------------------------------------------------------------
/// Markets — Live TradingView charts
///
/// A dedicated page that hosts live TradingView charts for PSX stocks,
/// currencies and commodities that are relevant to a Pakistani portfolio.
/// The user can switch between tickers and intervals. All styling follows
/// the existing Mizan design system.
/// ---------------------------------------------------------------------------

class MarketsPage extends StatefulWidget {
  const MarketsPage({super.key});

  @override
  State<MarketsPage> createState() => _MarketsPageState();
}

/// Ticker presets relevant to Pakistani investors.
class _Ticker {
  const _Ticker(this.symbol, this.label, this.category);

  final String symbol;
  final String label;
  final String category;
}

const _kTickers = <_Ticker>[
  // Currency & global commodities (live embedded charts)
  _Ticker('FX_IDC:USDPKR', 'USD / PKR', 'FX'),
  _Ticker('OANDA:XAUUSD', 'Gold (XAU/USD)', 'Commodity'),
  _Ticker('TVC:UKOIL', 'Brent Crude Oil', 'Commodity'),
  _Ticker('TVC:SILVER', 'Silver', 'Commodity'),
  _Ticker('COMEX:GC1!', 'Gold Futures', 'Commodity'),
  // PSX blue chips (open on TradingView)
  _Ticker('PSX:ENGRO', 'Engro Corp', 'PSX'),
  _Ticker('PSX:LUCK', 'Lucky Cement', 'PSX'),
  _Ticker('PSX:SYS', 'Systems Ltd', 'PSX'),
  _Ticker('PSX:HUBC', 'Hub Power', 'PSX'),
  _Ticker('PSX:OGDC', 'OGDC', 'PSX'),
  _Ticker('PSX:PPL', 'Pakistan Petroleum', 'PSX'),
  _Ticker('PSX:MCB', 'MCB Bank', 'PSX'),
  _Ticker('PSX:HBL', 'Habib Bank', 'PSX'),
  // Indices
  _Ticker('KSE:KSE100', 'KSE-100 Index', 'Index'),
];

const _kIntervals = <String, String>{
  '1': '1m',
  '5': '5m',
  '15': '15m',
  '60': '1H',
  '1D': '1D',
  '1W': '1W',
  '1M': '1M',
};

class _MarketsPageState extends State<MarketsPage> {
  int _selectedTicker = 0;
  String _interval = '1D';
  String? _selectedCategory;

  List<_Ticker> get _filteredTickers => _selectedCategory == null
      ? _kTickers
      : _kTickers.where((t) => t.category == _selectedCategory).toList();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compact = Breakpoints.isCompact(context);
    final ticker = _kTickers[_selectedTicker];
    final isPsx = ticker.category == 'PSX' || ticker.category == 'Index';

    // Categories for filter chips
    final categories = _kTickers.map((t) => t.category).toSet().toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        // ── Header panel ──────────────────────────────────────────
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.candlestick_chart_rounded, color: c.jade, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ticker.label,
                                style: AppType.title(c.ink, size: compact ? 17 : 22),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Tag(ticker.category, color: c.lapis),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ticker.symbol,
                          style: AppType.mono(c.inkFaint, size: 12),
                        ),
                      ],
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 10),
                    AppButton(
                      label: 'Open on TradingView',
                      icon: Icons.open_in_new_rounded,
                      dense: true,
                      tone: isPsx ? ButtonTone.primary : ButtonTone.secondary,
                      tooltip: 'Open live chart on TradingView in a new tab',
                      onPressed: () {
                        final sym = ticker.symbol.replaceAll(':', '-');
                        web_utils.openExternalUrl('https://www.tradingview.com/symbols/$sym/');
                      },
                    ),
                  ],
                ],
              ),
              if (compact) ...[
                const SizedBox(height: Insets.sm),
                AppButton(
                  label: 'Open on TradingView',
                  icon: Icons.open_in_new_rounded,
                  dense: true,
                  tone: isPsx ? ButtonTone.primary : ButtonTone.secondary,
                  tooltip: 'Open live chart on TradingView in a new tab',
                  onPressed: () {
                    final sym = ticker.symbol.replaceAll(':', '-');
                    web_utils.openExternalUrl('https://www.tradingview.com/symbols/$sym/');
                  },
                ),
              ],
              const SizedBox(height: Insets.md),
              Callout(
                tone: isPsx ? CalloutTone.warn : CalloutTone.info,
                dense: false,
                title: isPsx ? 'PSX Exchange Restriction' : null,
                text: isPsx
                    ? 'Pakistan Stock Exchange (PSX) licensing restricts free third-party widget embedding ("This symbol is only available on TradingView"). Click "Open on TradingView" above to view live PSX charts with full orderbook & technical indicators directly on TradingView, or select USD / PKR, Gold, or Brent Oil below to view live embedded charts.'
                    : 'Live market data powered by TradingView. Charts may be delayed by 15–20 minutes depending on the exchange.',
              ),
            ],
          ),
        ),

        const SizedBox(height: Insets.md),

        // ── Interval selector ─────────────────────────────────────
        SectionHeading(
          title: 'Chart',
          eyebrow: 'LIVE DATA',
          size: 19,
        ),
        const SizedBox(height: Insets.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in _kIntervals.entries)
              _IntervalChip(
                label: entry.value,
                selected: _interval == entry.key,
                onTap: () => setState(() => _interval = entry.key),
              ),
          ],
        ),

        const SizedBox(height: Insets.md),

        // ── The chart itself ──────────────────────────────────────
        Panel(
          padding: isPsx ? const EdgeInsets.all(Insets.xl) : EdgeInsets.zero,
          child: isPsx
              ? Container(
                  constraints: BoxConstraints(minHeight: compact ? 340 : 420),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(Insets.md),
                            decoration: BoxDecoration(
                              color: c.jadeSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.candlestick_chart_rounded,
                              size: 44,
                              color: c.jade,
                            ),
                          ),
                          const SizedBox(height: Insets.md),
                          Text(
                            ticker.label,
                            style: AppType.title(c.ink, size: 20),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ticker.symbol,
                            style: AppType.mono(c.inkFaint, size: 13),
                          ),
                          const SizedBox(height: Insets.md),
                          Text(
                            'Pakistan Stock Exchange (PSX) market data is restricted from '
                            'free third-party widget embeds by exchange data licensing policy. '
                            'You can open this live chart directly on TradingView with real-time quotes '
                            'and technical indicators, or view USD / PKR and Commodities directly inside the app.',
                            style: AppType.body(c.inkMuted, size: 13, height: 1.5),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: Insets.lg),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              AppButton(
                                label: 'Open on TradingView',
                                icon: Icons.open_in_new_rounded,
                                tone: ButtonTone.primary,
                                onPressed: () {
                                  final sym = ticker.symbol.replaceAll(':', '-');
                                  web_utils.openExternalUrl('https://www.tradingview.com/symbols/$sym/');
                                },
                              ),
                              AppButton(
                                label: 'View USD / PKR',
                                icon: Icons.currency_exchange_rounded,
                                tone: ButtonTone.secondary,
                                onPressed: () {
                                  setState(() {
                                    final idx = _kTickers.indexWhere((t) => t.symbol == 'FX_IDC:USDPKR');
                                    if (idx != -1) _selectedTicker = idx;
                                  });
                                },
                              ),
                              AppButton(
                                label: 'View Gold (XAU/USD)',
                                icon: Icons.show_chart_rounded,
                                tone: ButtonTone.secondary,
                                onPressed: () {
                                  setState(() {
                                    final idx = _kTickers.indexWhere((t) => t.symbol == 'OANDA:XAUUSD');
                                    if (idx != -1) _selectedTicker = idx;
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(Corners.lg),
                  child: TradingViewChart(
                    key: ValueKey('${ticker.symbol}-$_interval-${c.isDark}'),
                    symbol: ticker.symbol,
                    interval: _interval,
                    darkMode: c.isDark,
                    height: compact ? 480 : 640,
                  ),
                ),
        ),

        const SizedBox(height: Insets.lg),

        // ── Ticker selector ───────────────────────────────────────
        SectionHeading(
          title: 'Tickers',
          eyebrow: '${_filteredTickers.length} AVAILABLE',
          size: 19,
        ),

        const SizedBox(height: Insets.sm),

        // Category filter chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CategoryChip(
              label: 'All',
              selected: _selectedCategory == null,
              onTap: () => setState(() => _selectedCategory = null),
            ),
            for (final cat in categories)
              _CategoryChip(
                label: cat,
                selected: _selectedCategory == cat,
                onTap: () => setState(() => _selectedCategory = cat),
              ),
          ],
        ),

        const SizedBox(height: Insets.md),

        // Ticker cards
        for (var i = 0; i < _filteredTickers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.xs),
            child: _TickerCard(
              ticker: _filteredTickers[i],
              selected: _kTickers.indexOf(_filteredTickers[i]) == _selectedTicker,
              onTap: () {
                setState(() {
                  _selectedTicker = _kTickers.indexOf(_filteredTickers[i]);
                });
              },
            ),
          ),
      ],
    );
  }
}

// ── Supporting widgets ──────────────────────────────────────────────────────

class _IntervalChip extends StatefulWidget {
  const _IntervalChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_IntervalChip> createState() => _IntervalChipState();
}

class _IntervalChipState extends State<_IntervalChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: context.motion(Motion.quick),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: widget.selected
                ? c.jadeSoft
                : (_hover ? c.surfaceRaised : c.surface),
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(
              color: widget.selected ? c.jade : c.border,
              width: widget.selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            widget.label,
            style: AppType.mono(
              widget.selected ? c.jade : c.inkMuted,
              size: 12,
              weight: widget.selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatefulWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_CategoryChip> createState() => _CategoryChipState();
}

class _CategoryChipState extends State<_CategoryChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: context.motion(Motion.quick),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: widget.selected
                ? c.lapisSoft
                : (_hover ? c.surfaceRaised : Colors.transparent),
            borderRadius: BorderRadius.circular(Corners.pill),
            border: Border.all(
              color: widget.selected ? c.lapis : c.border,
            ),
          ),
          child: Text(
            widget.label,
            style: AppType.body(
              widget.selected ? c.lapis : c.inkMuted,
              size: 12,
              weight: widget.selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _TickerCard extends StatefulWidget {
  const _TickerCard({
    required this.ticker,
    required this.selected,
    required this.onTap,
  });

  final _Ticker ticker;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_TickerCard> createState() => _TickerCardState();
}

class _TickerCardState extends State<_TickerCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: context.motion(Motion.quick),
          padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: 14),
          decoration: BoxDecoration(
            color: widget.selected
                ? c.jadeSoft
                : (_hover ? c.surfaceRaised : c.surface),
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(
              color: widget.selected ? c.jade : c.border,
              width: widget.selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.selected
                      ? c.jade.withValues(alpha: 0.15)
                      : c.surfaceSunken,
                  borderRadius: BorderRadius.circular(Corners.sm),
                ),
                alignment: Alignment.center,
                child: Icon(
                  _iconForCategory(widget.ticker.category),
                  size: 18,
                  color: widget.selected ? c.jade : c.inkMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.ticker.label,
                      style: AppType.body(
                        widget.selected ? c.ink : c.inkMuted,
                        size: 13.5,
                        weight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.ticker.symbol,
                      style: AppType.mono(c.inkFaint, size: 11),
                    ),
                  ],
                ),
              ),
              Tag(
                widget.ticker.category,
                color: _colorForCategory(widget.ticker.category, c),
                dense: true,
              ),
              if (widget.selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, size: 18, color: c.jade),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForCategory(String cat) => switch (cat) {
        'PSX' => Icons.show_chart_rounded,
        'FX' => Icons.currency_exchange_rounded,
        'Commodity' => Icons.diamond_outlined,
        'Index' => Icons.analytics_outlined,
        _ => Icons.trending_up_rounded,
      };

  Color _colorForCategory(String cat, AppPalette c) => switch (cat) {
        'PSX' => c.jade,
        'FX' => c.lapis,
        'Commodity' => c.brass,
        'Index' => c.positive,
        _ => c.inkMuted,
      };
}
