import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// Conditional imports — the real registration uses dart:ui_web + package:web,
// which only exist on the web target.  The stub is a no-op on native.
import 'tradingview_chart_web.dart' if (dart.library.io) 'tradingview_chart_stub.dart'
    as platform;

/// An interactive TradingView chart for a single ticker, rendered as an HTML
/// iframe inside Flutter Web's platform-view system.
///
/// On non-web targets the widget renders a placeholder instead.
class TradingViewChart extends StatefulWidget {
  const TradingViewChart({
    super.key,
    required this.symbol,
    this.height = 500,
    this.interval = '1D',
    this.darkMode = true,
  });

  /// TradingView symbol, e.g. `PSX:ENGRO`, `FX_IDC:USDPKR`, `OANDA:XAUUSD`.
  final String symbol;

  final double height;

  /// Time interval: `1`, `5`, `15`, `60`, `1D`, `1W`, `1M`.
  final String interval;

  final bool darkMode;

  @override
  State<TradingViewChart> createState() => _TradingViewChartState();
}

class _TradingViewChartState extends State<TradingViewChart> {
  late final String _viewId;

  @override
  void initState() {
    super.initState();
    // Unique per symbol + interval + theme so multiple charts coexist cleanly.
    _viewId =
        'tradingview-v3-${widget.symbol.replaceAll(':', '-').toLowerCase()}-${widget.interval}-${widget.darkMode ? 'dark' : 'light'}';
    if (kIsWeb) {
      platform.registerTradingView(
        viewId: _viewId,
        symbol: widget.symbol,
        interval: widget.interval,
        darkMode: widget.darkMode,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      final c = context.palette;
      return SizedBox(
        width: double.infinity,
        height: widget.height,
        child: Center(
          child: Text(
            'TradingView charts are available on the web build.',
            style: AppType.body(c.inkFaint, size: 13),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corners.md),
        child: HtmlElementView(viewType: _viewId),
      ),
    );
  }
}
