import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/core/sector_groups.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/psx_sectors.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/pages/portfolio_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';

/// D29: PSX sectors from a static map, the grouped Equities view, the
/// concentration note.

Holding _eq(String name, double value, {String? ticker}) => Holding(
      id: 'h-$name',
      name: name,
      subtitle: '$name Ltd',
      assetClass: AssetClass.equity,
      value: value,
      invested: value,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.days,
      lastPriced: DateTime(2026, 12, 1),
      ticker: ticker,
    );

List<SectorGroup<Holding>> _group(List<Holding> hs) =>
    groupBySector<Holding>(hs, tickerOf: (h) => h.ticker, valueOf: (h) => h.value);

void main() {
  group('sectorOf', () {
    test('known tickers', () {
      expect(sectorOf('OGDC'), 'Oil & Gas Exploration Companies');
      expect(sectorOf('MEBL'), 'Commercial Banks');
      expect(sectorOf('LUCK'), 'Cement');
      expect(sectorOf('ffc '), 'Fertilizer'); // case and spaces ignored
    });

    test('every demo ticker has a real sector', () {
      for (final t in psxDemoTickers) {
        expect(sectorOf(t), isNot(kUnclassifiedSector), reason: t);
      }
    });

    test('unknown, blank and null fall under Other / unclassified', () {
      expect(sectorOf('ZZZZ'), kUnclassifiedSector);
      expect(sectorOf(''), kUnclassifiedSector);
      expect(sectorOf('  '), kUnclassifiedSector);
      expect(sectorOf(null), kUnclassifiedSector);
      for (final t in psxUnclassifiedKnownTickers) {
        expect(sectorOf(t), kUnclassifiedSector, reason: t);
      }
    });
  });

  group('groupBySector', () {
    test('subtotals add up to the total, largest first, shares sum to 1', () {
      final g = _group([
        _eq('A', 100, ticker: 'UBL'),
        _eq('B', 300, ticker: 'OGDC'),
        _eq('C', 50, ticker: 'MEBL'),
        _eq('D', 25), // no ticker
        _eq('E', 25, ticker: 'NOPE'),
      ]);
      expect(g.map((x) => x.sector).toList(),
          ['Oil & Gas Exploration Companies', 'Commercial Banks', kUnclassifiedSector]);
      expect(g.map((x) => x.value).toList(), [300, 150, 50]);
      expect(g.fold<double>(0, (s, x) => s + x.value), 500);
      expect(g.fold<double>(0, (s, x) => s + x.share), closeTo(1, 1e-9));
      expect(g.fold<int>(0, (s, x) => s + x.items.length), 5);
      expect(g.first.share, closeTo(0.6, 1e-9));
    });

    test('empty list and zero total do not divide by zero', () {
      expect(_group([]), isEmpty);
      expect(_group([_eq('A', 0, ticker: 'UBL')]).single.share, 0);
    });
  });

  group('concentration note', () {
    test('appears above 40% and says the share', () {
      final n = sectorConcentrationNote(_group([_eq('A', 46, ticker: 'UBL'), _eq('B', 27, ticker: 'OGDC'), _eq('C', 27, ticker: 'LUCK')]));
      expect(n, 'Commercial Banks are 46% of your stocks.');
    });

    test('exactly 40% does not trigger; just over does', () {
      // Three sectors so none is over: 40 / 30 / 30.
      expect(
          sectorConcentrationNote(_group([_eq('A', 40, ticker: 'UBL'), _eq('B', 30, ticker: 'OGDC'), _eq('C', 30, ticker: 'LUCK')])),
          isNull);
      expect(
          sectorConcentrationNote(_group([_eq('A', 40.5, ticker: 'UBL'), _eq('B', 29.75, ticker: 'OGDC'), _eq('C', 29.75, ticker: 'LUCK')])),
          isNotNull);
    });

    test('a big Other / unclassified group is never called out', () {
      expect(sectorConcentrationNote(_group([_eq('A', 90), _eq('B', 10, ticker: 'UBL')])), isNull);
    });
  });

  group('Portfolio Equities view', () {
    Future<void> pump(WidgetTester tester, AppState s, Size size, AppBrightness b) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final palette = b == AppBrightness.dark ? AppPalette.dark : AppPalette.light;
      await tester.pumpWidget(AppTheme(
        palette: palette,
        prefs: AppPrefs(brightness: b),
        setPrefs: (_) {},
        child: AppScope(
          state: s,
          child: MaterialApp(
            theme: buildMaterialTheme(palette),
            home: Scaffold(body: PortfolioPage(initialClassKey: 'equity', onNavigate: (_, {String? sessionId, String? classKey}) {})),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 700));
    }

    /// An account with only [holdings] as equities (the demo ones are removed).
    Future<AppState> only(List<Holding> holdings) async {
      final s = AppState();
      for (final h in s.ofClass(AssetClass.equity)) {
        await s.deleteHolding(h.id);
      }
      for (final h in holdings) {
        await s.addManualHolding(h);
      }
      expect(s.ofClass(AssetClass.equity).length, holdings.length);
      return s;
    }

    Future<AppState> state() async {
      return only([
        _eq('UBL', 600000, ticker: 'UBL'),
        _eq('MEBL', 300000, ticker: 'MEBL'),
        _eq('OGDC', 200000, ticker: 'OGDC'),
        _eq('LUCK', 100000, ticker: 'LUCK'),
        _eq('Mystery', 50000),
      ]);
    }

    for (final size in const [Size(390, 4000), Size(1280, 3000)]) {
      for (final b in AppBrightness.values) {
        testWidgets('${size.width.toInt()} px · ${b.name}: sectors, subtotals and the note', (tester) async {
          final s = await state();
          await pump(tester, s, size, b);
          expect(tester.takeException(), isNull);
          final equities = s.ofClass(AssetClass.equity);
          final total = equities.fold<double>(0, (a, h) => a + h.value);
          final groups = _group(equities);
          expect(groups.fold<double>(0, (a, g) => a + g.value), total);
          for (final g in groups) {
            expect(find.byKey(ValueKey('sector-head-${g.sector}'), skipOffstage: false), findsOneWidget, reason: g.sector);
          }
          // Banks hold 900k of the equities, over 40%: the note shows.
          expect(find.byKey(const ValueKey('sector-concentration'), skipOffstage: false), findsOneWidget);
          expect(find.textContaining('Commercial Banks are', skipOffstage: false), findsOneWidget);
          expect(find.textContaining(kUnclassifiedSector, skipOffstage: false), findsWidgets);
        });
      }
    }

    testWidgets('no note when no sector is over 40%', (tester) async {
      final s = await only([
        _eq('UBL', 35, ticker: 'UBL'),
        _eq('OGDC', 35, ticker: 'OGDC'),
        _eq('LUCK', 30, ticker: 'LUCK'),
      ]);
      await pump(tester, s, const Size(1280, 3000), AppBrightness.dark);
      expect(find.byKey(const ValueKey('sector-concentration'), skipOffstage: false), findsNothing);
    });

    testWidgets('demo mode: tickerless demo stocks all sit under Other / unclassified', (tester) async {
      await pump(tester, AppState(), const Size(1280, 3000), AppBrightness.light);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('sector-head-$kUnclassifiedSector'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('sector-concentration'), skipOffstage: false), findsNothing);
    });
  });
}
