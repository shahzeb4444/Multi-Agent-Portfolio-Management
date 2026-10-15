import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/models/models.dart';

import 'support/fake_supabase_gateway.dart';

/// Plan step 6: what "today" means per mode, timeouts, writes that fail
/// offline, a refused session and a failed seed. All on the in-memory gateway;
/// no network and no Supabase project.

const _short = Duration(milliseconds: 40);
final _now = DateTime(2026, 10, 15, 9, 30);

Holding _holding({String id = 'local-1', String name = 'Test savings', double value = 1000, DateTime? priced}) =>
    Holding(
      id: id,
      name: name,
      subtitle: 'Added in a test',
      assetClass: AssetClass.cash,
      value: value,
      invested: value,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.instant,
      lastPriced: priced ?? DateTime(2026, 10, 15, 12),
    );

Liability _liability() => Liability(
      id: 'local',
      name: 'Car loan',
      institution: 'Bank',
      outstanding: 100,
      monthlyPayment: 10,
      ratePct: 12,
      endsOn: DateTime(2028, 5, 1),
    );

Goal _goal() => Goal(
      id: 'local',
      name: 'Hajj',
      icon: '🕋',
      targetToday: 1000,
      saved: 0,
      targetDate: DateTime(2029, 5, 1),
      monthly: 10,
      inflationPct: 11,
    );

Committee _committee() => Committee(
      id: 'local',
      name: 'BC',
      monthlyAmount: 1000,
      members: 10,
      currentMonth: 1,
      myPayoutMonth: 4,
      organiser: 'Zainab',
      startedOn: DateTime(2026, 1, 5),
    );

const _offline = 'internet connection';

/// A loaded [AppState] on [db] with a fixed clock.
Future<AppState> _loaded(FakeSupabaseGateway db, {Duration timeout = SupabaseRepository.defaultTimeout}) async {
  final s = AppState(repository: SupabaseRepository(db, timeout: timeout), clock: () => _now);
  await s.load();
  expect(s.loadState, LoadState.ready);
  return s;
}

void main() {
  group('today', () {
    test('demo mode keeps the fixed demo date', () {
      final s = AppState(clock: () => _now);
      expect(s.today, kToday);
      expect(s.daysToZakat, DateTime(2026, 10, 21).difference(kToday).inDays);
      expect(s.zakatDateIsSample, isFalse);
    });

    test('Supabase mode uses the clock for staleness, zakat and revalue', () async {
      final db = FakeSupabaseGateway()
        ..store('holdings', holdingToRow(_holding(name: 'Old plot', priced: DateTime(2026, 6, 1))));
      final s = await _loaded(db);

      expect(s.today, _now);
      // 136 days old against the real date (kToday would have said 100).
      expect(s.stale().single.stalenessDays(s.today), 136);
      expect(s.daysToZakat, 6);
      expect(s.zakatDateIsSample, isTrue);

      await s.revalue(s.holdings.single.id, 2000);
      expect(s.holdings.single.lastPriced, _now);
      expect(db.tables['holdings']!.single['last_priced'], isNot(contains('2026-09-09')));
    });

    test('a passed sample zakat date moves forward a lunar year, never into the past', () async {
      final s = AppState(
        repository: SupabaseRepository(FakeSupabaseGateway()),
        clock: () => DateTime(2026, 11, 1),
      );
      await s.load();
      expect(s.zakatDate, DateTime(2026, 10, 21).add(const Duration(days: 354)));
      expect(s.daysToZakat, greaterThanOrEqualTo(0));
    });

    test('activity says "You" on a real account and the persona in the demo', () async {
      final s = await _loaded(FakeSupabaseGateway());
      await s.addManualHolding(_holding());
      expect(s.activity.first, 'You added "Test savings" manually');

      final demo = AppState();
      await demo.addManualHolding(_holding());
      expect(demo.activity.first, '${Persona.initials} added "Test savings" manually');
    });

    test('no demo Inbox signals on a real account', () async {
      final s = await _loaded(FakeSupabaseGateway());
      expect(s.signals, isEmpty);
      expect(s.pendingCount, 0);
      expect(AppState().signals, isNotEmpty);
    });
  });

  group('timeouts', () {
    test('a call that never answers fails with a timeout message', () async {
      final db = FakeSupabaseGateway()..hang = true;
      final repo = SupabaseRepository(db, timeout: _short);
      await expectLater(
        repo.loadHoldings(),
        throwsA(isA<RepositoryException>()
            .having((e) => e.code, 'code', RepositoryException.timeoutCode)
            .having((e) => e.message, 'message', contains('did not answer'))),
      );
    });

    test('a load that never answers ends in the error state, and retry works', () async {
      final db = FakeSupabaseGateway()..hang = true;
      final s = AppState(repository: SupabaseRepository(db, timeout: _short), clock: () => _now);
      await s.load();
      expect(s.loadState, LoadState.error);
      expect(s.loadError, contains('did not answer'));

      db.hang = false;
      await s.load();
      expect(s.loadState, LoadState.ready);
    });

    test('a write that never answers is rolled back with the timeout message', () async {
      final db = FakeSupabaseGateway();
      final s = await _loaded(db, timeout: _short);
      db.hang = true;
      expect(await s.addManualHolding(_holding()), isFalse);
      expect(s.holdings, isEmpty);
      expect(s.saveError, contains('did not answer'));
      expect(s.saveError, contains('reload to see whether it was kept'));
    });

    test('a seed that never answers stops the busy state and can be retried', () async {
      final db = FakeSupabaseGateway()..seedRows = [holdingToRow(demoHoldings.first)];
      final s = await _loaded(db, timeout: _short);
      db.hang = true;
      expect(await s.loadDemoPortfolio(), isFalse);
      expect(s.isSeeding, isFalse);
      expect(s.seedError, contains('did not answer'));

      db.hang = false;
      expect(await s.loadDemoPortfolio(), isTrue);
      expect(s.seedError, isNull);
      expect(s.holdings, hasLength(1));
    });
  });

  group('offline during a write: rolled back with a message', () {
    late FakeSupabaseGateway db;
    late AppState s;

    setUp(() async {
      db = FakeSupabaseGateway()
        ..store('holdings', holdingToRow(_holding(name: 'Savings')))
        ..store('liabilities', liabilityToRow(_liability()))
        ..store('goals', goalToRow(_goal()))
        ..store('committees', committeeToRow(_committee()));
      s = await _loaded(db);
    });

    void goOffline() => db.nextError = Exception('XMLHttpRequest error');

    void expectRolledBack(String what) {
      expect(s.saveError, contains(what));
      expect(s.saveError, contains('The change was undone'));
      expect(s.saveError, contains(_offline));
    }

    test('add a holding', () async {
      goOffline();
      await s.addManualHolding(_holding(name: 'New'));
      expect(s.holdings.map((h) => h.name), ['Savings']);
      expectRolledBack('Could not save "New"');
    });

    test('edit and revalue a holding', () async {
      final h = s.holdings.single;
      goOffline();
      await s.updateHolding(h.copyWith(value: 5));
      expect(s.holdings.single.value, h.value);
      expectRolledBack('Could not save your changes');

      goOffline();
      await s.revalue(h.id, 9);
      expect(s.holdings.single.value, h.value);
      expectRolledBack('Could not save the new value');
    });

    test('delete a holding, a liability, a goal and a committee', () async {
      goOffline();
      await s.deleteHolding(s.holdings.single.id);
      expect(s.holdings, hasLength(1));
      expectRolledBack('Could not delete');

      goOffline();
      await s.deleteLiability(s.liabilities.single.id);
      expect(s.liabilities, hasLength(1));

      goOffline();
      await s.deleteGoal(s.goals.single.id);
      expect(s.goals, hasLength(1));

      goOffline();
      await s.deleteCommittee(s.committees.single.id);
      expect(s.committees, hasLength(1));
      expectRolledBack('Could not delete "BC"');
    });

    test('add a liability, a goal and a committee', () async {
      goOffline();
      await s.addLiability(_liability());
      expect(s.liabilities, hasLength(1));
      goOffline();
      await s.addGoal(_goal());
      expect(s.goals, hasLength(1));
      goOffline();
      await s.addCommittee(_committee());
      expect(s.committees, hasLength(1));
      expectRolledBack('Could not save "BC"');
    });

    test('a setting', () async {
      goOffline();
      await s.setFiler(true);
      expect(s.isFiler, isFalse);
      expectRolledBack('Could not save your filer status');
    });

    test('the demo portfolio seed', () async {
      final seedDb = FakeSupabaseGateway()..seedRows = [holdingToRow(demoHoldings.first)];
      final seeding = await _loaded(seedDb);
      seedDb.nextError = Exception('XMLHttpRequest error');
      expect(await seeding.loadDemoPortfolio(), isFalse);
      expect(seeding.seedError, contains(_offline));
      expect(seeding.isSeeding, isFalse);
      expect(seeding.holdings, isEmpty);
      // Retry once back online.
      expect(await seeding.loadDemoPortfolio(), isTrue);
      expect(seeding.holdings, hasLength(1));
    });
  });

  group('a refused session', () {
    const expired = sb.PostgrestException(message: 'JWT expired', code: 'PGRST301');

    test('is reported with one code whichever way the server says it', () async {
      final db = FakeSupabaseGateway();
      final repo = SupabaseRepository(db);
      for (final e in const [
        expired,
        sb.PostgrestException(message: 'JWSError', code: 'PGRST303'),
        sb.PostgrestException(message: 'Unauthorized', code: '401'),
      ]) {
        db.nextError = e;
        await expectLater(
          repo.loadGoals(),
          throwsA(isA<RepositoryException>()
              .having((x) => x.isSessionExpired, 'isSessionExpired', isTrue)
              .having((x) => x.message, 'message', contains('session has expired'))),
        );
      }
      db.nextError = const sb.PostgrestException(message: 'nope', code: '42501');
      await expectLater(
        repo.loadGoals(),
        throwsA(isA<RepositoryException>().having((x) => x.isSessionExpired, 'isSessionExpired', isFalse)),
      );
    });

    test('during a load sets sessionExpired', () async {
      final db = FakeSupabaseGateway()..nextError = expired;
      final s = AppState(repository: SupabaseRepository(db));
      await s.load();
      expect(s.loadState, LoadState.error);
      expect(s.sessionExpired, isTrue);
    });

    test('during a save rolls back and sets sessionExpired', () async {
      final db = FakeSupabaseGateway();
      final s = await _loaded(db);
      db.nextError = expired;
      await s.addGoal(_goal());
      expect(s.goals, isEmpty);
      expect(s.sessionExpired, isTrue);
      expect(s.saveError, contains('session has expired'));
    });

    test('an ordinary failure does not', () async {
      final db = FakeSupabaseGateway();
      final s = await _loaded(db);
      db.nextError = Exception('XMLHttpRequest error');
      await s.addGoal(_goal());
      expect(s.sessionExpired, isFalse);
    });
  });
}
