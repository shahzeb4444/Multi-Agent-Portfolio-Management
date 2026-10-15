import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/app/app_shell.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/data/validation.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/theme/formatters.dart';
import 'package:portfolio_app/widgets/common_widgets.dart';
import 'package:portfolio_app/widgets/nav_bar.dart';
import 'package:portfolio_app/widgets/rates_panel.dart';

import 'support/fake_supabase_gateway.dart';

/// Plan step 6b, part B: "My rates" (D10). Everything runs on the in-memory
/// gateway; the real `profiles` columns and their check constraints are not
/// exercised here.

final _clock = DateTime(2026, 10, 15, 10);

DbRow _profileRow(DbRow extra) => {
      'user_id': '11111111-2222-4333-8444-555555555555',
      'is_filer': false,
      'islamic_only': true,
      'nisab_basis': 'silver',
      'explanation_mode': 'answer',
      'capture_mode': 'manual',
      'risk_profile': 'balanced',
      'view_density': 'detailed',
      ...extra,
    };

FakeSupabaseGateway _gateway({DbRow rates = const {}}) {
  final db = FakeSupabaseGateway(profile: _profileRow(rates));
  for (final h in demoHoldings) {
    db.store('holdings', holdingToRow(h));
  }
  for (final l in demoLiabilities) {
    db.store('liabilities', liabilityToRow(l));
  }
  return db;
}

Future<AppState> _account(FakeSupabaseGateway db) async {
  final s = AppState(repository: SupabaseRepository(db), clock: () => _clock);
  await s.load();
  expect(s.loadState, LoadState.ready);
  return s;
}

Future<void> _pump(WidgetTester tester, AppState state, Widget child,
    {Size size = const Size(1680, 6000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  var prefs = const AppPrefs();
  await tester.pumpWidget(
    StatefulBuilder(
      builder: (context, setState) => AppTheme(
        palette: AppPalette.dark,
        prefs: prefs,
        setPrefs: (p) => setState(() => prefs = p),
        child: AppScope(
          state: state,
          child: MaterialApp(theme: buildMaterialTheme(AppPalette.dark), home: child),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
}

Finder _key(String k) => find.byKey(ValueKey(k));

Finder _field(String key) =>
    find.descendant(of: _key('rate-$key'), matching: find.byType(TextFormField));

bool _isSampleLabel(WidgetTester tester, String key) =>
    find.descendant(of: _key(key), matching: find.byType(SampleLabel)).evaluate().isNotEmpty;

void main() {
  group('mappers', () {
    test('rate columns are read, and null means not set', () {
      final p = profileFromRow(_profileRow({
        'gold_per_tola': 250000,
        'silver_per_tola': '3100.5', // numeric as a string is accepted
        'usd_pkr': null,
        'policy_rate': 12,
        'rates_updated_at': '2026-10-15T05:00:00+00:00',
      }));
      expect(p.goldPerTola, 250000);
      expect(p.silverPerTola, 3100.5);
      expect(p.usdPkr, isNull);
      expect(p.policyRate, 12);
      expect(p.ratesUpdatedAt, DateTime.utc(2026, 10, 15, 5).toLocal());
    });

    test('a row without the rate columns reads as no rates', () {
      final p = profileFromRow(_profileRow({}));
      expect([p.goldPerTola, p.silverPerTola, p.usdPkr, p.policyRate, p.ratesUpdatedAt],
          everyElement(isNull));
    });

    test('a rate that is not a number is rejected', () {
      expect(() => profileFromRow(_profileRow({'usd_pkr': 'abc'})), throwsFormatException);
      expect(() => profileFromRow(_profileRow({'rates_updated_at': 'yesterday'})),
          throwsFormatException);
    });

    test('ratesToRow sends exactly the rate columns, nulls included, in UTC', () {
      final when = DateTime(2026, 10, 15, 10);
      final row = ratesToRow(UserProfile(goldPerTola: 250000, policyRate: 11, ratesUpdatedAt: when));
      expect(row, {
        'gold_per_tola': 250000.0,
        'silver_per_tola': null,
        'usd_pkr': null,
        'policy_rate': 11.0,
        'rates_updated_at': when.toUtc().toIso8601String(),
      });
      expect(profileToRow(const UserProfile(goldPerTola: 1)).containsKey('gold_per_tola'), isFalse);
    });

    test('round trip through a stored row', () {
      final p = UserProfile(
        riskProfile: RiskProfile.balanced,
        viewDensity: ViewDensity.detailed,
        captureMode: CaptureMode.manual,
        goldPerTola: 250000,
        silverPerTola: 3000,
        usdPkr: 280.5,
        policyRate: 10.5,
        ratesUpdatedAt: DateTime(2026, 10, 15, 10),
      );
      final row = _profileRow({...profileToRow(p), ...ratesToRow(p)});
      expect(profileFromRow(row), p);
    });
  });

  group('validation matches the SQL checks', () {
    test('profileProblem', () {
      expect(profileProblem(const UserProfile()), isNull);
      expect(profileProblem(const UserProfile(goldPerTola: 1, silverPerTola: 1, usdPkr: 1, policyRate: 0)),
          isNull);
      expect(profileProblem(const UserProfile(policyRate: 100)), isNull);
      expect(profileProblem(const UserProfile(goldPerTola: 0)), contains('gold rate must be more than zero'));
      expect(profileProblem(const UserProfile(silverPerTola: -1)), contains('silver rate'));
      expect(profileProblem(const UserProfile(usdPkr: 0)), contains('USD/PKR'));
      expect(profileProblem(const UserProfile(policyRate: -0.5)), contains('between 0 and 100'));
      expect(profileProblem(const UserProfile(policyRate: 100.01)), contains('between 0 and 100'));
      expect(profileProblem(const UserProfile(usdPkr: double.nan)), contains('not a number'));
    });

    test('field validators: empty is allowed (sample), bad values are refused', () {
      expect(validateRatePrice(''), isNull);
      expect(validateRatePrice('2,50,000'), isNull);
      expect(validateRatePrice('PKR 250000'), isNull);
      expect(validateRatePrice('0'), 'Must be more than zero.');
      expect(validateRatePrice('-3'), 'Must be more than zero.');
      expect(validateRatePrice('abc'), startsWith('Enter a number'));
      expect(validatePolicyRate(''), isNull);
      expect(validatePolicyRate('0'), isNull);
      expect(validatePolicyRate('11.5%'), isNull);
      expect(validatePolicyRate('101'), 'Must be between 0 and 100.');
      expect(validatePolicyRate('-1'), 'Must be between 0 and 100.');
    });
  });

  group('repositories', () {
    test('Supabase: saveRates sends only the rate columns; saveProfile none of them', () async {
      final db = FakeSupabaseGateway();
      final repo = SupabaseRepository(db);
      await repo.saveRates(const UserProfile(goldPerTola: 250000, viewDensity: ViewDensity.detailed));
      expect(db.sent.last.$2.keys.toSet(), ratesToRow(const UserProfile()).keys.toSet());
      expect(db.profile!['gold_per_tola'], 250000);
      expect(db.profile!['view_density'], 'simple');

      await repo.saveProfile(const UserProfile(viewDensity: ViewDensity.detailed));
      expect(db.sent.last.$2.containsKey('gold_per_tola'), isFalse);
      expect(db.profile!['gold_per_tola'], 250000);
    });

    test('Supabase: an invalid rate is refused before anything is sent', () async {
      final db = FakeSupabaseGateway();
      final repo = SupabaseRepository(db);
      await expectLater(
        repo.saveRates(const UserProfile(policyRate: 150)),
        throwsA(isA<RepositoryException>().having((e) => e.code, 'code', 'invalid')),
      );
      expect(db.sent, isEmpty);
    });

    test('Demo: settings and rates are saved apart and do not overwrite each other', () async {
      final repo = DemoRepository();
      await repo.saveRates(const UserProfile(usdPkr: 280));
      await repo.saveProfile(const UserProfile(isFiler: true));
      var p = await repo.loadProfile();
      expect(p.usdPkr, 280);
      expect(p.isFiler, isTrue);
      await repo.saveRates(const UserProfile(isFiler: false));
      p = await repo.loadProfile();
      expect(p.usdPkr, isNull);
      expect(p.isFiler, isTrue);
    });
  });

  group('effective rates', () {
    test('no rates set: every rate is the sample and flagged', () {
      final r = EffectiveRates.of(const UserProfile());
      expect(r.goldPerTola.value, Rates.goldPerTola);
      expect(r.silverPerTola.value, Rates.silverPerTola);
      expect(r.usdPkr.value, Rates.usdPkr);
      expect(r.policyRate.value, Rates.policyRate);
      expect(r.allSample, isTrue);
      expect(r.nisabGold, closeTo(Rates.nisabGold, 1e-6));
      expect(r.nisabSilver, closeTo(Rates.nisabSilver, 1e-6));
    });

    test('a rate the user set wins; the others stay samples', () {
      final r = EffectiveRates.of(const UserProfile(silverPerTola: 3000, policyRate: 0));
      expect(r.silverPerTola.value, 3000);
      expect(r.silverPerTola.isSample, isFalse);
      expect(r.policyRate.value, 0);
      expect(r.policyRate.isSample, isFalse);
      expect(r.goldPerTola.isSample, isTrue);
      expect(r.usdPkr.isSample, isTrue);
      expect(r.anySample, isTrue);
      expect(r.allSample, isFalse);
      expect(r.nisabSilver, closeTo(3000 * 612.36 / 11.6638, 1e-6));
    });

    test('demo mode uses the samples exactly as before', () {
      final s = AppState();
      expect(s.effectiveRates.allSample, isTrue);
      expect(s.nisab, Rates.nisabSilver);
      expect(s.nisabIsSample, isTrue);
    });

    test('AppState: nisab and its note follow the basis and the user rate', () async {
      final s = await _account(_gateway(rates: {'silver_per_tola': 3000}));
      expect(s.nisab, closeTo(3000 * Rates.nisabSilverTola, 1e-6));
      expect(s.nisabIsSample, isFalse);
      expect(s.nisabSourceNote, 'Nisab from your silver rate.');
      await s.setNisabBasis(NisabBasis.gold);
      expect(s.nisab, closeTo(Rates.nisabGold, 1e-6));
      expect(s.nisabIsSample, isTrue);
      expect(s.nisabSourceNote, 'Nisab from a sample gold rate, not yours.');
    });
  });

  group('AppState.saveRates', () {
    late FakeSupabaseGateway db;
    late AppState s;

    setUp(() async {
      db = _gateway();
      s = await _account(db);
    });

    test('saves, dates the rates with today, and the pages see them', () async {
      expect(await s.saveRates(goldPerTola: 250000, silverPerTola: null, usdPkr: 280, policyRate: 11),
          isTrue);
      expect(s.effectiveRates.goldPerTola.value, 250000);
      expect(s.effectiveRates.goldPerTola.isSample, isFalse);
      expect(s.effectiveRates.silverPerTola.isSample, isTrue);
      expect(s.effectiveRates.updatedAt, _clock);
      expect(db.profile!['gold_per_tola'], 250000);
      expect(db.profile!['rates_updated_at'], _clock.toUtc().toIso8601String());
      expect(s.saveError, isNull);
    });

    test('clearing every rate goes back to samples with no date', () async {
      await s.saveRates(goldPerTola: 250000, silverPerTola: null, usdPkr: null, policyRate: null);
      await s.saveRates(goldPerTola: null, silverPerTola: null, usdPkr: null, policyRate: null);
      expect(s.effectiveRates.allSample, isTrue);
      expect(s.effectiveRates.updatedAt, isNull);
      expect(db.profile!['rates_updated_at'], isNull);
    });

    test('an invalid rate is refused with a message and nothing changes', () async {
      expect(await s.saveRates(goldPerTola: 0, silverPerTola: null, usdPkr: null, policyRate: null),
          isFalse);
      expect(s.effectiveRates.allSample, isTrue);
      expect(s.saveError, contains('gold rate must be more than zero'));
      expect(db.sent, isEmpty);
    });

    test('a failed save rolls back and says so', () async {
      await s.saveRates(goldPerTola: 250000, silverPerTola: null, usdPkr: null, policyRate: null);
      db.nextError = Exception('XMLHttpRequest error');
      expect(await s.saveRates(goldPerTola: 260000, silverPerTola: 3000, usdPkr: null, policyRate: null),
          isFalse);
      expect(s.effectiveRates.goldPerTola.value, 250000);
      expect(s.effectiveRates.silverPerTola.isSample, isTrue);
      expect(s.saveError, contains('Could not save your rates.'));
      expect(s.saveError, contains('The change was undone'));
    });

    test('a rollback does not undo a setting changed while it was saving', () async {
      db.nextError = Exception('XMLHttpRequest error');
      final saving = s.saveRates(goldPerTola: 250000, silverPerTola: null, usdPkr: null, policyRate: null);
      final setting = s.setFiler(true);
      await Future.wait([saving, setting]);
      expect(s.effectiveRates.goldPerTola.isSample, isTrue);
      expect(s.isFiler, isTrue);
    });
  });

  group('My rates panel', () {
    testWidgets('demo mode: no panel, Settings unchanged', (tester) async {
      await _pump(tester, AppState(), const AppShell(initial: Destination.settings));
      expect(_key('my-rates-panel'), findsNothing);
    });

    testWidgets('every rate starts as a labelled sample, not set yet', (tester) async {
      final s = await _account(_gateway());
      await _pump(tester, s, const AppShell(initial: Destination.settings));
      expect(_key('my-rates-panel'), findsOneWidget);
      for (final k in ['gold', 'silver', 'usd', 'policy']) {
        expect(_isSampleLabel(tester, 'rate-$k-source'), isTrue, reason: k);
      }
      expect(find.text('Sample rate'), findsNWidgets(4));
      expect(find.text('Not set yet: every rate is a sample'), findsOneWidget);
    });

    testWidgets('validation: a bad value shows inline and nothing is saved', (tester) async {
      final db = _gateway();
      final s = await _account(db);
      await _pump(tester, s, const AppShell(initial: Destination.settings));
      await tester.enterText(_field('gold'), '0');
      await tester.enterText(_field('policy'), '120');
      await tester.enterText(_field('usd'), 'abc');
      await tester.tap(_key('rates-save'));
      await tester.pump();
      expect(find.text('Must be more than zero.'), findsOneWidget);
      expect(find.text('Must be between 0 and 100.'), findsOneWidget);
      expect(find.textContaining('Enter a number'), findsOneWidget);
      expect(db.sent, isEmpty);
      expect(s.effectiveRates.allSample, isTrue);
    });

    testWidgets('save: the labels change to "Your rate" with the date', (tester) async {
      final db = _gateway();
      final s = await _account(db);
      await _pump(tester, s, const AppShell(initial: Destination.settings));
      await tester.enterText(_field('gold'), '2,50,000');
      await tester.enterText(_field('usd'), '280.5');
      await tester.tap(_key('rates-save'));
      await tester.pump();
      await tester.pump();

      expect(db.profile!['gold_per_tola'], 250000);
      expect(db.profile!['usd_pkr'], 280.5);
      expect(_isSampleLabel(tester, 'rate-gold-source'), isFalse);
      expect(_isSampleLabel(tester, 'rate-usd-source'), isFalse);
      expect(_isSampleLabel(tester, 'rate-silver-source'), isTrue);
      expect(_isSampleLabel(tester, 'rate-policy-source'), isTrue);
      expect(find.text('Your rate'), findsNWidgets(2));
      expect(find.text('Last updated 15 Oct 2026'), findsOneWidget);
      expect(_key('rates-saved'), findsOneWidget);
    });

    testWidgets('a failed save rolls back with a visible message', (tester) async {
      final db = _gateway();
      final s = await _account(db);
      await _pump(tester, s, const AppShell(initial: Destination.settings));
      await tester.enterText(_field('silver'), '3000');
      db.nextError = Exception('XMLHttpRequest error');
      await tester.tap(_key('rates-save'));
      await tester.pump();
      await tester.pump();

      expect(_key('rates-error'), findsOneWidget);
      expect(find.textContaining('Could not save your rates.'), findsWidgets);
      expect(_isSampleLabel(tester, 'rate-silver-source'), isTrue);
      expect(s.effectiveRates.silverPerTola.isSample, isTrue);
      expect(find.text('Not set yet: every rate is a sample'), findsOneWidget);
    });

    testWidgets('the fields start with the saved rates; samples stay empty', (tester) async {
      final s = await _account(_gateway(rates: {
        'gold_per_tola': 250000,
        'rates_updated_at': '2026-10-14T05:00:00+00:00',
      }));
      await _pump(tester, s, Scaffold(body: ListView(children: const [MyRatesPanel()])));
      expect(tester.widget<TextFormField>(_field('gold')).controller!.text, '250000');
      expect(tester.widget<TextFormField>(_field('silver')).controller!.text, '');
      expect(find.text('Last updated 14 Oct 2026'), findsOneWidget);
    });
  });

  group('pages say whose rates they use', () {
    testWidgets('zakat: sample rates are labelled, the nisab line says so', (tester) async {
      final s = await _account(_gateway());
      await _pump(tester, s, const AppShell(initial: Destination.zakat));
      expect(_key('nisab-sample'), findsOneWidget);
      expect(find.text('Sample rates'), findsOneWidget);
      expect(_key('nisab-mine'), findsNothing);
      final line = tester.widget<Text>(_key('zakat-nisab-line')).data!;
      expect(line, contains('Nisab from a sample silver rate, not yours.'));
    });

    testWidgets('zakat: the user\'s rates are used and named', (tester) async {
      final s = await _account(_gateway(rates: {
        'gold_per_tola': 250000,
        'silver_per_tola': 3000,
        'rates_updated_at': '2026-10-14T05:00:00+00:00',
      }));
      await _pump(tester, s, const AppShell(initial: Destination.zakat));
      expect(_key('nisab-mine'), findsOneWidget);
      expect(_key('nisab-sample'), findsNothing);
      // DetailRow shows its help as a tooltip.
      expect(find.byTooltip('612.36 g of silver at PKR 3,000/tola. Your rate, entered 14 Oct 2026.'),
          findsOneWidget);
      expect(find.byTooltip('87.48 g of gold at PKR 2,50,000/tola. Your rate, entered 14 Oct 2026.'),
          findsOneWidget);
      final line = tester.widget<Text>(_key('zakat-nisab-line')).data!;
      expect(line, contains(Money.pkr(3000 * Rates.nisabSilverTola, compactStyle: true)));
      expect(line, contains('Nisab from your silver rate of 14 Oct 2026.'));
    });

    testWidgets('zakat: one metal set, one sample, is "partly sample"', (tester) async {
      final s = await _account(_gateway(rates: {'gold_per_tola': 250000}));
      await _pump(tester, s, const AppShell(initial: Destination.zakat));
      expect(find.text('Partly sample rates'), findsOneWidget);
    });

    testWidgets('Overview: the nisab line and the market rail', (tester) async {
      final s = await _account(_gateway(rates: {'usd_pkr': 280, 'silver_per_tola': 3000}));
      await _pump(tester, s, const AppShell());
      final line = tester.widget<Text>(_key('overview-nisab-line')).data!;
      expect(line, contains('Nisab from your silver rate.'));
      expect(_key('rail-mine-USD/PKR'), findsOneWidget);
      expect(_key('rail-mine-GOLD'), findsNothing);
      expect(find.text('Sample data, except your rates'), findsOneWidget);
      expect(
          find.descendant(of: find.byType(MarketRail), matching: find.text(Money.bare(280, compactStyle: false))),
          findsOneWidget);
    });

    testWidgets('Portfolio: gold, USD/PKR and policy-rate tags', (tester) async {
      final s = await _account(_gateway(rates: {'gold_per_tola': 250000, 'policy_rate': 10}));
      await _pump(tester, s, const AppShell(initial: Destination.portfolio));

      await tester.tap(find.text(AssetClass.gold.label).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('PKR 2,50,000/tola'), findsOneWidget);
      expect(_key('gold-rate-source'), findsOneWidget);

      await tester.tap(find.text(AssetClass.savings.label).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('SBP policy rate 10.0%'), findsOneWidget);
      expect(_key('policy-rate-source'), findsOneWidget);
      expect(_key('rates-sample'), findsOneWidget); // KIBOR and CPI

      await tester.tap(find.text(AssetClass.foreign.label).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('USD/PKR ${Rates.usdPkr}'), findsOneWidget);
      expect(_key('rates-sample'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
