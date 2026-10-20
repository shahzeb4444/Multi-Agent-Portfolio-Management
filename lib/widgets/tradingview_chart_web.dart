import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// Registers a TradingView Advanced Chart iframe as a Flutter platform view.
///
/// Must only be called on the web target (`kIsWeb == true`). The conditional
/// import in `tradingview_chart.dart` ensures this.
void registerTradingView({
  required String viewId,
  required String symbol,
  required String interval,
  required bool darkMode,
}) {
  // platformViewRegistry.registerViewFactory is idempotent for a given viewId.
  // ignore: undefined_prefixed_name
  ui_web.platformViewRegistry.registerViewFactory(viewId, (int id) {
    final container = web.document.createElement('div') as web.HTMLDivElement;
    container.style.width = '100%';
    container.style.height = '100%';

    // We create a self-contained HTML page that loads the TradingView widget
    // library and calls `new TradingView.widget(...)`.
    final theme = darkMode ? 'dark' : 'light';
    final bgColor = darkMode ? '111815' : 'FFFFFF';

    final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    * {
      box-sizing: border-box;
    }
    html, body {
      margin: 0 !important;
      padding: 0 !important;
      width: 100% !important;
      height: 100% !important;
      overflow: hidden !important;
      background-color: #$bgColor !important;
    }
    .tradingview-widget-container,
    .tradingview-widget-container__widget,
    #tv_chart,
    #tv_chart iframe,
    iframe {
      margin: 0 !important;
      padding: 0 !important;
      width: 100% !important;
      height: 100% !important;
      min-height: 100% !important;
      border: none !important;
      display: block !important;
    }
  </style>
</head>
<body>
  <div class="tradingview-widget-container" style="width:100%;height:100%;">
    <div id="tv_chart" style="width:100%;height:100%;"></div>
  </div>
  <script type="text/javascript" src="https://s3.tradingview.com/tv.js"></script>
  <script type="text/javascript">
    function initChart() {
      new TradingView.widget({
        "autosize": true,
        "width": "100%",
        "height": "100%",
        "symbol": "$symbol",
        "interval": "$interval",
        "timezone": "Asia/Karachi",
        "theme": "$theme",
        "style": "1",
        "locale": "en",
        "toolbar_bg": "#$bgColor",
        "enable_publishing": false,
        "hide_top_toolbar": false,
        "hide_legend": false,
        "save_image": false,
        "hide_volume": false,
        "backgroundColor": "#$bgColor",
        "container_id": "tv_chart"
      });
    }
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', initChart);
    } else {
      initChart();
    }
  </script>
</body>
</html>
''';

    final parts = <JSAny>[html.toJS].toJS;
    final blob = web.Blob(
      parts,
      web.BlobPropertyBag(type: 'text/html'),
    );
    final url = web.URL.createObjectURL(blob);

    final iframe = web.document.createElement('iframe') as web.HTMLIFrameElement;
    iframe.src = url;
    iframe.style.border = 'none';
    iframe.style.width = '100%';
    iframe.style.height = '100%';
    iframe.style.display = 'block';

    container.appendChild(iframe);
    return container;
  });
}
