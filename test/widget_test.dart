import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/main.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/theme/formatters.dart';

void main() {
  group('Pakistani money formatting', () {
    test('groups digits the South Asian way', () {
      // 2-2-3 from the right, not 3-3-3. A Pakistani reader should not have to
      // re-group "46213600" in their head.
      expect(Money.group(12345678), '1,23,45,678');
      expect(Money.group(462136), '4,62,136');
      expect(Money.group(842), '842');
      expect(Money.group(-1250000), '-12,50,000');
    });

    test('speaks in lakh and crore', () {
      expect(Money.compact(62881872), '6.29 Cr');
      expect(Money.compact(1850000), '18.5 Lac');
      expect(Money.compact(84200), '84,200');
    });

    test('renders negatives without losing the currency', () {
      expect(Money.pkr(-5000, compactStyle: false), '−PKR 5,000');
      expect(Money.pkr(5000, compactStyle: false, sign: true), '+PKR 5,000');
    });

    test('measures land in marla and kanal', () {
      expect(Money.land(20), '1 kanal');
      expect(Money.land(10), '10 marla');
      expect(Money.land(25), '1 kanal 5 marla');
    });

    test('names the tax year by its end, July to June', () {
      expect(Dates.taxYear(DateTime(2026, 9, 9)), 'TY 2027');
      expect(Dates.taxYear(DateTime(2026, 5, 9)), 'TY 2026');
    });
  });

  group('AppState', () {
    test('net worth is assets less liabilities', () {
      final s = AppState();
      expect(s.netWorth, closeTo(s.totalAssets - s.totalLiabilities, 0.01));
      expect(s.netWorth, greaterThan(0));
    });

    test('confirming a signal moves the portfolio and is reversible', () {
      final s = AppState();
      final before = s.netWorth;
      final pending = s.pendingCount;

      s.confirmSignal('sig-luck');

      expect(s.pendingCount, pending - 1);
      expect(s.netWorth, greaterThan(before));

      s.resetSignal('sig-luck');

      expect(s.pendingCount, pending);
      expect(s.netWorth, closeTo(before, 0.01));
    });

    test('a utility bill has no portfolio effect', () {
      final s = AppState();
      final before = s.netWorth;
      s.confirmSignal('sig-sngpl');
      expect(s.netWorth, closeTo(before, 0.01));
    });

    test('zakat excludes the pension and the home that is rented out', () {
      final s = AppState();
      final excluded = s.holdings.where((h) => !h.zakatable).map((h) => h.id).toSet();

      expect(excluded, contains('fund-vps'));
      expect(excluded, contains('prop-gulberg'));
      // The plot file is held for resale, so it stays in the base.
      expect(excluded, isNot(contains('prop-dha')));

      expect(s.zakatDue, isTrue);
      expect(s.zakatPayable, closeTo(s.zakatBase * 0.025, 0.01));
    });

    test('silver nisab is the lower threshold', () {
      final s = AppState();
      final silver = s.nisab;
      s.setNisabBasis(NisabBasis.gold);
      expect(s.nisab, greaterThan(silver));
    });

    test('liquidity excludes property and locked products', () {
      final s = AppState();
      expect(s.liquidWithinAWeek, lessThan(s.totalAssets));
      final propertyValue = s.byAssetClass[AssetClass.property] ?? 0;
      expect(s.liquidWithinAWeek, lessThan(s.totalAssets - propertyValue + 1));
    });
  });

  testWidgets('landing page renders and opens the demo', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MizanApp());
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Mizan'), findsWidgets);
    expect(find.textContaining('not just the part with an API'), findsOneWidget);

    await tester.tap(find.text('Open the demo').first);
    await tester.pump(const Duration(milliseconds: 200));

    // MFA gates entry first — a "sending" beat, then the 6-digit entry.
    expect(find.textContaining('Sending a verification code'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Enter the code we sent'), findsOneWidget);

    final code = '123456'.split('');
    for (var i = 0; i < code.length; i++) {
      await tester.enterText(find.byType(TextField).at(i), code[i]);
    }
    await tester.pump(const Duration(milliseconds: 900));

    // The risk-assessment quiz opens next, for a first-time user.
    expect(find.textContaining('drops 20%'), findsOneWidget);

    await tester.tap(find.text('Skip for now').first);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // We are in the app shell now.
    expect(find.text('Overview'), findsWidgets);
  });
}
