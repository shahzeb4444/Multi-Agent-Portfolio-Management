import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/app/app_shell.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/theme/formatters.dart';
import 'package:portfolio_app/widgets/charts.dart';

import 'support/fake_supabase_gateway.dart';

/// Plan step 6b, part C: daily net-worth snapshots (D11) on the in-memory
/// gateway. The real upsert (PostgREST `on_conflict`, RLS, the unique
/// constraint) is not exercised here.

final _clock = DateTime(2026, 10, 15, 10);

Holding _holding({String id = 'local-1', String name = 'Savings', double value = 1000}) => Holding(
      id: id,
      name: name,
      subtitle: '',
      assetClass: AssetClass.cash,
      value: value,
      invested: value,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.instant,
      lastPriced: DateTime(2026, 10, 15, 9),
    );

Liability _liability({double outstanding = 300}) => Liability(
      id: 'local-l',
      name: 'Car loan',
      institution: 'Bank',
      outstanding: outstanding,
      monthlyPayment: 10,
      ratePct: 12,
      endsOn: DateTime(2028, 5, 1),
    );

Goal _goal() => Goal(
      id: 'local-g',
      name: 'Hajj',
      icon: '🕋',
      targetToday: 1000,
      saved: 0,
      targetDate: DateTime(2029, 5, 1),
      monthly: 10,
      inflationPct: 11,
    );

FakeSupabaseGateway _gateway({bool holdings = true}) {
  final db = FakeSupabaseGateway()
    ..profile!['risk_profile'] = 'balanced'
    ..profile!['view_density'] = 'detailed';
  if (holdings) db.store('holdings', holdingToRow(_holding()));
  return db;
}

Future<AppState> _account(FakeSupabaseGateway db, {DateTime? now}) async {
  final s = AppState(repository: SupabaseRepository(db), clock: () => now ?? _clock);
  await s.load();
  await s.pendingSnapshotSaves;
  expect(s.loadState, LoadState.ready);
  return s;
}

List<DbRow> _snapshotRows(FakeSupabaseGateway db) => db.tables['net_worth_snapshots']!;

/// Demo data, counting snapshot calls (it is still demo mode).
class _CountingDemoRepository extends DemoRepository {
  int snapshotSaves = 0;
  int snapshotLoads = 0;

  @override
  Future<List<NetWorthSnapshot>> loadSnapshots() {
    snapshotLoads++;
    return super.loadSnapshots();
  }

  @override
  Future<NetWorthSnapshot> saveTodaySnapshot(double a, double l, double n, {required DateTime today}) {
    snapshotSaves++;
    return super.saveTodaySnapshot(a, l, n, today: today);
  }
}

Future<void> _pump(WidgetTester tester, AppState state, {Size size = const Size(1680, 3000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  var prefs = const AppPrefs();
  await tester.pumpWidget(
    StatefulBuilder(
      builder: (context, setState) => AppTheme(
        palette: AppPalette.dark,
        prefs: prefs,
        setPrefs: (p) => setState(() => prefs = p),
        child: AppScope(
          state: state,
          child: MaterialApp(theme: buildMaterialTheme(AppPalette.dark), home: const AppShell()),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  group('mappers and validation', () {
    test('a snapshot row round trips; the date has no zone', () {
      final s = NetWorthSnapshot(
          date: DateTime(2026, 10, 15), totalAssets: 1000, totalLiabilities: 300, netWorth: 700);
      final row = snapshotToRow(s);
      expect(row, {
        'snapshot_date': '2026-10-15',
        'total_assets': 1000.0,
        'total_liabilities': 300.0,
        'net_worth': 700.0,
      });
      final back = snapshotFromRow({'id': 'x', 'user_id': 'u', ...row, 'net_worth': '700'});
      expect(back.date, DateTime(2026, 10, 15));
      expect(back.netWorth, 700);
      expect(() => snapshotFromRow({...row, 'snapshot_date': null}), throwsFormatException);
      expect(() => snapshotFromRow({...row, 'total_assets': null}), throwsFormatException);
    });

    test('snapshotProblem mirrors the checks; net worth may be negative', () {
      expect(snapshotProblem(0, 0, 0), isNull);
      expect(snapshotProblem(100, 500, -400), isNull);
      expect(snapshotProblem(-1, 0, -1), contains('assets'));
      expect(snapshotProblem(1, -1, 2), contains('liabilities'));
      expect(snapshotProblem(double.nan, 0, 0), contains('not numbers'));
    });
  });

  group('repositories', () {
    test('Supabase: an upsert on (user_id, snapshot_date), one row per day', () async {
      final db = FakeSupabaseGateway();
      final repo = SupabaseRepository(db);
      final a = await repo.saveTodaySnapshot(1000, 300, 700, today: DateTime(2026, 10, 15, 23, 59));
      expect(a.date, DateTime(2026, 10, 15));
      expect(db.upserts.single.$1, 'net_worth_snapshots');
      expect(db.upserts.single.$3, 'user_id,snapshot_date');
      expect(db.upserts.single.$2['snapshot_date'], '2026-10-15');

      await repo.saveTodaySnapshot(1200, 300, 900, today: DateTime(2026, 10, 15, 8));
      expect(_snapshotRows(db), hasLength(1));
      expect(_snapshotRows(db).single['net_worth'], 900);

      await repo.saveTodaySnapshot(1300, 300, 1000, today: DateTime(2026, 10, 16, 8));
      final loaded = await repo.loadSnapshots();
      expect(loaded.map((s) => s.date), [DateTime(2026, 10, 15), DateTime(2026, 10, 16)]);
      expect(db.lastOrder['net_worth_snapshots'], [('snapshot_date', true)]);
    });

    test('Supabase: invalid totals are refused before anything is sent', () async {
      final db = FakeSupabaseGateway();
      await expectLater(
        SupabaseRepository(db).saveTodaySnapshot(-5, 0, -5, today: _clock),
        throwsA(isA<RepositoryException>().having((e) => e.code, 'code', 'invalid')),
      );
      expect(db.upserts, isEmpty);
    });

    test('Demo: in memory, one per day, oldest first', () async {
      final repo = DemoRepository();
      await repo.saveTodaySnapshot(1, 0, 1, today: DateTime(2026, 10, 16, 9));
      await repo.saveTodaySnapshot(2, 0, 2, today: DateTime(2026, 10, 15, 9));
      await repo.saveTodaySnapshot(3, 0, 3, today: DateTime(2026, 10, 16, 20));
      final all = await repo.loadSnapshots();
      expect(all.map((s) => s.netWorth), [2, 3]);
    });
  });

  group('AppState saves today\'s snapshot in Supabase mode', () {
    test('after load, with today\'s date and the loaded totals', () async {
      final db = _gateway()..store('liabilities', liabilityToRow(_liability()));
      final s = await _account(db);
      expect(db.upserts, hasLength(1));
      expect(db.upserts.single.$2, {
        'snapshot_date': '2026-10-15',
        'total_assets': 1000.0,
        'total_liabilities': 300.0,
        'net_worth': 700.0,
      });
      expect(s.netWorthHistory.single.netWorth, 700);
    });

    test('not when the portfolio is empty', () async {
      final db = _gateway(holdings: false);
      final s = await _account(db);
      expect(db.upserts, isEmpty);
      expect(s.netWorthHistory, isEmpty);
    });

    test('after each saved holding or liability change, with the new totals', () async {
      final db = _gateway();
      final s = await _account(db);
      final worth = <double>[];
      Future<void> step(Future<Object?> write) async {
        await write;
        await s.pendingSnapshotSaves;
        worth.add(db.upserts.last.$2['net_worth'] as double);
      }

      await step(s.addManualHolding(_holding(id: 'local-2', name: 'Gold', value: 500)));
      final gold = s.holdings.firstWhere((h) => h.name == 'Gold');
      await step(s.updateHolding(gold.copyWith(value: 600)));
      await step(s.revalue(gold.id, 650));
      await step(s.addLiability(_liability()));
      final loan = s.liabilities.single;
      await step(s.updateLiability(Liability(
        id: loan.id,
        name: loan.name,
        institution: loan.institution,
        outstanding: 100,
        monthlyPayment: loan.monthlyPayment,
        ratePct: loan.ratePct,
        endsOn: loan.endsOn,
      )));
      await step(s.deleteLiability(loan.id));
      await step(s.deleteHolding(gold.id));
      expect(worth, [1500, 1600, 1650, 1350, 1550, 1650, 1000]);
      expect(db.upserts, hasLength(8)); // load + 7 writes
      expect(_snapshotRows(db), hasLength(1)); // all on the same day
      expect(s.netWorthHistory.single.netWorth, 1000);
    });

    test('not after a goal or a setting, nor after a failed write', () async {
      final db = _gateway();
      final s = await _account(db);
      await s.addGoal(_goal());
      await s.setFiler(true);
      db.nextError = Exception('XMLHttpRequest error');
      expect(await s.addManualHolding(_holding(id: 'local-3', name: 'Fails')), isFalse);
      await s.pendingSnapshotSaves;
      expect(db.upserts, hasLength(1)); // only the one after load
    });

    test('not after deleting the last holding', () async {
      final db = _gateway();
      final s = await _account(db);
      await s.deleteHolding(s.holdings.single.id);
      await s.pendingSnapshotSaves;
      expect(db.upserts, hasLength(1));
    });

    test('a failed snapshot never blocks or undoes the write; it is only logged', () async {
      final logged = <String>[];
      final original = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) => logged.add(m ?? '');
      addTearDown(() => debugPrint = original);

      final db = _gateway()..upsertError = Exception('XMLHttpRequest error');
      final s = await _account(db);
      expect(await s.addManualHolding(_holding(id: 'local-2', name: 'Gold', value: 500)), isTrue);
      await s.pendingSnapshotSaves;

      expect(s.holdings.map((h) => h.name), contains('Gold'));
      expect(db.tables['holdings'], hasLength(2));
      expect(s.saveError, isNull);
      expect(s.sessionExpired, isFalse);
      expect(s.netWorthHistory, isEmpty);
      expect(logged.where((m) => m.startsWith('Net-worth snapshot not saved')), hasLength(2));
    });

    test('a failed history load leaves the rest loaded and says why', () async {
      final db = _gateway()..failingSelects.add('net_worth_snapshots');
      final s = await _account(db);
      expect(s.holdings, hasLength(1));
      expect(s.netWorthHistoryError, contains('Could not reach the server'));
    });

    test('the date is AppState.today\'s calendar day', () async {
      final db = _gateway();
      await _account(db, now: DateTime(2026, 12, 31, 23, 58));
      expect(db.upserts.single.$2['snapshot_date'], '2026-12-31');
    });

    test('demo mode never loads or saves snapshots', () async {
      final repo = _CountingDemoRepository();
      final s = AppState(repository: repo);
      await s.load();
      await s.addManualHolding(_holding(id: 'local-9', name: 'Demo add'));
      await s.pendingSnapshotSaves;
      expect(repo.snapshotSaves, 0);
      expect(repo.snapshotLoads, 0);
      expect(s.netWorthHistory, isEmpty);
    });
  });

  group('the Overview chart', () {
    testWidgets('no points: the placeholder', (tester) async {
      final s = await _account(_gateway()..upsertError = Exception('down'));
      await _pump(tester, s);
      expect(_key('history-building'), findsOneWidget);
      expect(find.text('Your history builds as you add data'), findsOneWidget);
      expect(_key('history-one-point'), findsNothing);
      expect(find.byType(TrendChart), findsNothing);
    });

    testWidgets('one point: the value and "History builds daily"', (tester) async {
      final s = await _account(_gateway());
      await _pump(tester, s);
      expect(_key('history-one-point'), findsOneWidget);
      expect(tester.widget<Text>(_key('history-one-point')).data, Money.pkr(1000, compactStyle: true));
      expect(find.text('Net worth on 15 Oct 2026 · History builds daily'), findsOneWidget);
      expect(find.byType(TrendChart), findsNothing);
    });

    testWidgets('two or more points: drawn with the real dates', (tester) async {
      final db = _gateway()
        ..store('net_worth_snapshots', snapshotToRow(NetWorthSnapshot(
            date: DateTime(2026, 10, 13), totalAssets: 800, totalLiabilities: 0, netWorth: 800)))
        ..store('net_worth_snapshots', snapshotToRow(NetWorthSnapshot(
            date: DateTime(2026, 10, 14), totalAssets: 900, totalLiabilities: 0, netWorth: 900)));
      final s = await _account(db);
      await _pump(tester, s);

      expect(_key('history-chart'), findsOneWidget);
      final chart = tester.widget<TrendChart>(find.byType(TrendChart));
      expect(chart.values, [800, 900, 1000]);
      expect(chart.labels, ['13 Oct 2026', '14 Oct 2026', '15 Oct 2026']);
      expect(find.textContaining('3 daily readings, 13 Oct 2026 to 15 Oct 2026'), findsOneWidget);
      expect(find.text('since 13 Oct 2026'), findsOneWidget);
      expect(_key('history-building'), findsNothing);
      expect(find.textContaining('Real return'), findsNothing);
    });

    testWidgets('a failed history load is shown, not hidden', (tester) async {
      final db = _gateway()
        ..failingSelects.add('net_worth_snapshots')
        ..upsertError = Exception('down');
      final s = await _account(db);
      await _pump(tester, s);
      expect(_key('history-error'), findsOneWidget);
    });

    testWidgets('demo mode keeps the demo series', (tester) async {
      final s = AppState();
      await s.setViewDensity(ViewDensity.detailed);
      await _pump(tester, s);
      final chart = tester.widget<TrendChart>(find.byType(TrendChart));
      expect(chart.values, demoNetWorthHistory);
      expect(_key('history-chart'), findsNothing);
    });
  });
}
