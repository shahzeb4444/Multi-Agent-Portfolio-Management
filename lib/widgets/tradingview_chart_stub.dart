/// No-op stub for non-web platforms.
///
/// On Android, iOS, Linux, macOS and Windows there is no browser to host a
/// TradingView iframe, so registration is a no-op and the widget shows a
/// placeholder instead.
void registerTradingView({
  required String viewId,
  required String symbol,
  required String interval,
  required bool darkMode,
}) {}
