import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/pages/markets_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/tradingview_chart.dart';

Widget _wrap(Widget child, {AppBrightness brightness = AppBrightness.dark}) {
  final prefs = AppPrefs(brightness: brightness);
  final palette = brightness == AppBrightness.dark ? AppPalette.dark : AppPalette.light;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildMaterialTheme(palette),
    home: AppTheme(
      palette: palette,
      prefs: prefs,
      setPrefs: (_) {},
      child: AppScope(
        state: AppState(),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  group('MarketsPage Unit & Widget Tests', () {
    testWidgets('renders initial state with USD / PKR selected', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrap(const MarketsPage()));
      await tester.pumpAndSettle();

      // Heading and live callout
      expect(find.text('USD / PKR'), findsAtLeast(1));
      expect(find.text('FX_IDC:USDPKR'), findsAtLeast(1));
      expect(find.text('Chart'), findsOneWidget);
      expect(find.text('Tickers'), findsOneWidget);

      // Embedded chart should be rendered for USD/PKR
      expect(find.byType(TradingViewChart), findsOneWidget);
    });

    testWidgets('can switch time intervals', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrap(const MarketsPage()));
      await tester.pumpAndSettle();

      // Tap on the '1H' interval chip
      final h1Finder = find.text('1H');
      expect(h1Finder, findsOneWidget);
      await tester.tap(h1Finder);
      await tester.pumpAndSettle();

      // Verify TradingViewChart recreated with new interval key
      final chart = tester.widget<TradingViewChart>(find.byType(TradingViewChart));
      expect(chart.interval, '60');
    });

    testWidgets('filtering by category filters ticker list', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrap(const MarketsPage()));
      await tester.pumpAndSettle();

      // Tap on 'Commodity' category filter
      final commodityChip = find.text('Commodity');
      expect(commodityChip, findsAtLeast(1));
      await tester.tap(commodityChip.first);
      await tester.pumpAndSettle();

      // Gold and Silver should be visible
      expect(find.text('Gold (XAU/USD)'), findsOneWidget);
      expect(find.text('Silver'), findsOneWidget);
      expect(find.text('Brent Crude Oil'), findsOneWidget);

      // PSX blue chips should be filtered out
      expect(find.text('Lucky Cement'), findsNothing);
      expect(find.text('Engro Corp'), findsNothing);
    });

    testWidgets('selecting a PSX stock displays the dedicated PSX guidance card', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrap(const MarketsPage()));
      await tester.pumpAndSettle();

      // Tap on 'Lucky Cement'
      final luckyCard = find.text('Lucky Cement');
      expect(luckyCard, findsOneWidget);
      await tester.tap(luckyCard);
      await tester.pumpAndSettle();

      // Should show PSX guidance and restriction notice
      expect(find.text('PSX Exchange Restriction'), findsOneWidget);
      expect(find.textContaining('Pakistan Stock Exchange (PSX) market data is restricted'), findsOneWidget);
      expect(find.text('Open on TradingView'), findsAtLeast(1));
      expect(find.text('View USD / PKR'), findsOneWidget);
      expect(find.text('View Gold (XAU/USD)'), findsOneWidget);

      // Embedded TradingViewChart should NOT be rendered for PSX stocks
      expect(find.byType(TradingViewChart), findsNothing);
    });

    testWidgets('shortcut button switches back to live chart from PSX card', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrap(const MarketsPage()));
      await tester.pumpAndSettle();

      // Switch to Lucky Cement
      await tester.tap(find.text('Lucky Cement'));
      await tester.pumpAndSettle();
      expect(find.byType(TradingViewChart), findsNothing);

      // Click "View Gold (XAU/USD)" button
      final goldBtn = find.text('View Gold (XAU/USD)');
      expect(goldBtn, findsOneWidget);
      await tester.tap(goldBtn);
      await tester.pumpAndSettle();

      // Now Gold chart is selected and TradingViewChart is visible again
      expect(find.byType(TradingViewChart), findsOneWidget);
      expect(find.text('OANDA:XAUUSD'), findsAtLeast(1));
    });

    testWidgets('TradingViewChart displays non-web notice in native test environment', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const TradingViewChart(
            symbol: 'OANDA:XAUUSD',
            interval: '1D',
            height: 400,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In Flutter test (native Dart VM, not web), kIsWeb is false
      expect(find.text('TradingView charts are available on the web build.'), findsOneWidget);
    });
  });
}
