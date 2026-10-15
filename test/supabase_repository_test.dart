import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/models/models.dart';

import 'support/fake_supabase_gateway.dart';

/// [SupabaseRepository] against an in-memory gateway. Nothing here talks to a
/// Supabase project; the real client and the tables' own behaviour (RLS,
/// constraints, the seed function) are not exercised.

Holding _holding({String id = 'local-1', String name = 'Test savings', double value = 1000}) => Holding(
      id: id,
      name: name,
      subtitle: 'Added in a test',
      assetClass: AssetClass.cash,
      value: value,
      invested: value,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.instant,
      lastPriced: DateTime(2026, 10, 15, 12),
    );

Liability _liability({String id = 'local', double outstanding = 100}) => Liability(
      id: id,
      name: 'Car loan',
      institution: 'Bank',
      outstanding: outstanding,
      monthlyPayment: 10,
      ratePct: 12,
      endsOn: DateTime(2028, 5, 1),
    );

Goal _goal({String id = 'local', double saved = 0}) => Goal(
      id: id,
      name: 'Hajj',
      icon: '🕋',
      targetToday: 1000,
      saved: saved,
      targetDate: DateTime(2029, 5, 1),
      monthly: 10,
      inflationPct: 11,
    );

Committee _committee({String id = 'local', int currentMonth = 1}) => Committee(
      id: id,
      name: 'BC',
      monthlyAmount: 1000,
      members: 10,
      currentMonth: currentMonth,
      myPayoutMonth: 4,
      organiser: 'Zainab',
      startedOn: DateTime(2026, 1, 5),
    );

Matcher _repoError(Object message, {String? code}) {
  var m = isA<RepositoryException>().having((e) => e.message, 'message', message);
  if (code != null) m = m.having((e) => e.code, 'code', code);
  return throwsA(m);
}

void main() {
  late FakeSupabaseGateway db;
  late SupabaseRepository repo;

  setUp(() {
    db = FakeSupabaseGateway();
    repo = SupabaseRepository(db);
  });

  group('load', () {
    test('maps rows to models whose ids are the database uuids', () async {
      final h = db.store('holdings', holdingToRow(_holding()));
      db.store('liabilities', liabilityToRow(_liability()));
      db.store('goals', goalToRow(_goal()));
      db.store('committees', committeeToRow(_committee()));

      final holdings = await repo.loadHoldings();
      expect(holdings.single.id, h['id']);
      expect(isDatabaseId(holdings.single.id), isTrue);
      expect((await repo.loadLiabilities()).single.endsOn, DateTime(2028, 5, 1));
      expect((await repo.loadGoals()).single.name, 'Hajj');
      expect((await repo.loadCommittees()).single.myPayoutMonth, 4);
      expect(db.lastOrder['holdings'], [('created_at', true), ('name', true)]);
    });

    test('activity loads newest first', () async {
      db.store('activity_log', {'message': 'first'});
      db.store('activity_log', {'message': 'second'});
      expect((await repo.loadActivity()).map((e) => e.message), ['second', 'first']);
      expect(db.lastOrder['activity_log'], [('created_at', false)]);
    });

    test('the profile loads; a missing profile row is a readable error', () async {
      db.profile!['risk_profile'] = 'growth';
      expect((await repo.loadProfile()).riskProfile, RiskProfile.growth);

      db.profile = null;
      await expectLater(repo.loadProfile(), _repoError(contains('profile was not found'), code: 'profile_missing'));
    });

    test('a row the app cannot read becomes a readable error', () async {
      db.store('holdings', {...holdingToRow(_holding()), 'shariah': 'unknown'});
      await expectLater(repo.loadHoldings(), _repoError(contains('could not be read')));
    });
  });

  group('holdings', () {
    test('add sends no id or user_id and returns the stored copy', () async {
      final stored = await repo.addHolding(_holding());

      expect(isDatabaseId(stored.id), isTrue);
      expect(stored.name, 'Test savings');
      final (table, row) = db.sent.single;
      expect(table, 'holdings');
      expect(row.containsKey('id'), isFalse);
      expect(row.containsKey('user_id'), isFalse);
      expect(row['last_priced'], endsWith('Z'));
      expect((await repo.loadHoldings()).single.id, stored.id);
    });

    test('update changes the stored row', () async {
      final stored = await repo.addHolding(_holding());
      final updated = await repo.updateHolding(stored.copyWith(value: 5));
      expect(updated.value, 5);
      expect((await repo.loadHoldings()).single.value, 5);
    });

    test('update or delete of an unsaved or missing holding fails clearly', () async {
      await expectLater(repo.updateHolding(_holding()), _repoError(contains('not been saved'), code: 'not_saved'));
      await expectLater(repo.deleteHolding('local-1'), _repoError(contains('not been saved')));
      const gone = '00000000-0000-4000-8000-999999999999';
      await expectLater(repo.updateHolding(_holding(id: gone)), _repoError(contains('no longer exists'), code: 'not_found'));
      await expectLater(repo.deleteHolding(gone), _repoError(contains('no longer exists')));
    });

    test('delete removes the row', () async {
      final stored = await repo.addHolding(_holding());
      await repo.deleteHolding(stored.id);
      expect(await repo.loadHoldings(), isEmpty);
    });

    test('invalid holdings are refused before anything is sent', () async {
      await expectLater(repo.addHolding(_holding(name: '  ')), _repoError('Give the holding a name.', code: 'invalid'));
      await expectLater(repo.addHolding(_holding(value: -5)), _repoError('The value cannot be negative.'));
      expect(db.sent, isEmpty);
    });

    test('saveHolding inserts a new holding and updates a saved one', () async {
      await repo.saveHolding(_holding());
      final stored = (await repo.loadHoldings()).single;
      await repo.saveHolding(stored.copyWith(value: 9));
      final all = await repo.loadHoldings();
      expect(all, hasLength(1));
      expect(all.single.value, 9);
    });
  });

  group('liabilities, goals and committees', () {
    test('liabilities: add, update, delete', () async {
      final l = await repo.addLiability(_liability());
      expect(db.sent.last.$2['ends_on'], '2028-05-01');
      await repo.updateLiability(_liability(id: l.id, outstanding: 50));
      expect((await repo.loadLiabilities()).single.outstanding, 50);
      await repo.deleteLiability(l.id);
      expect(await repo.loadLiabilities(), isEmpty);
      await expectLater(repo.addLiability(_liability(outstanding: -1)), _repoError(contains('outstanding')));
    });

    test('goals: add, update, delete', () async {
      final g = await repo.addGoal(_goal());
      await repo.updateGoal(_goal(id: g.id, saved: 70));
      expect((await repo.loadGoals()).single.saved, 70);
      await repo.deleteGoal(g.id);
      expect(await repo.loadGoals(), isEmpty);
      await expectLater(repo.updateGoal(_goal(id: g.id)), _repoError(contains('no longer exists')));
    });

    test('committees: add, update, delete', () async {
      final c = await repo.addCommittee(_committee());
      await repo.updateCommittee(_committee(id: c.id, currentMonth: 3));
      expect((await repo.loadCommittees()).single.currentMonth, 3);
      await repo.deleteCommittee(c.id);
      expect(await repo.loadCommittees(), isEmpty);
    });
  });

  group('profile, activity and seed', () {
    test('saveProfile writes the settings columns', () async {
      await repo.saveProfile(const UserProfile(riskProfile: RiskProfile.conservative, viewDensity: ViewDensity.detailed));
      expect(db.profile!['risk_profile'], 'conservative');
      expect(db.profile!['view_density'], 'detailed');
      expect(db.sent.single.$2.containsKey('user_id'), isFalse);
    });

    test('profile writes are sent one after another, in order', () async {
      final slow = _SlowProfileGateway();
      final r = SupabaseRepository(slow);
      final first = r.saveProfile(const UserProfile(nisabBasis: NisabBasis.gold));
      final second = r.saveProfile(const UserProfile(nisabBasis: NisabBasis.silver));
      await Future.wait([first, second]);
      expect(slow.order, ['gold', 'silver']);
      expect(slow.profile!['nisab_basis'], 'silver');
    });

    test('a failed profile write does not block the next one', () async {
      db.nextError = Exception('XMLHttpRequest error');
      await expectLater(repo.saveProfile(const UserProfile(isFiler: true)), throwsA(isA<RepositoryException>()));
      await repo.saveProfile(const UserProfile(isFiler: true));
      expect(db.profile!['is_filer'], isTrue);
    });

    test('activity sends only the message', () async {
      await repo.addActivity(ActivityEntry(message: 'Added X', createdAt: DateTime(2026)));
      expect(db.sent.single.$1, 'activity_log');
      expect(db.sent.single.$2, {'message': 'Added X'});
      await expectLater(repo.addActivity(ActivityEntry(message: '', createdAt: DateTime(2026))), _repoError(contains('message')));
    });

    test('seed reads the function answer', () async {
      db.seedRows = [holdingToRow(_holding())];
      expect(await repo.seedDemoPortfolio(), isTrue);
      expect(await repo.seedDemoPortfolio(), isFalse);
      expect(db.rpcCalls, 2);

      db.seedResult = 'ok';
      await expectLater(repo.seedDemoPortfolio(), _repoError(contains('does not understand'), code: 'bad_reply'));
    });
  });

  group('errors become readable messages', () {
    test('check violation names the constraint', () async {
      db.nextError = const sb.PostgrestException(
        message: 'new row for relation "holdings" violates check constraint "holdings_value_check"',
        code: '23514',
      );
      await expectLater(
        repo.addHolding(_holding()),
        _repoError(allOf(contains('out of range'), contains('holdings_value_check')), code: '23514'),
      );
    });

    test('permission, expired session and unknown codes', () async {
      db.nextError = const sb.PostgrestException(message: 'new row violates row-level security policy', code: '42501');
      await expectLater(repo.loadHoldings(), _repoError(contains('permission')));
      db.nextError = const sb.PostgrestException(message: 'JWT expired', code: 'PGRST301');
      await expectLater(repo.loadGoals(), _repoError(contains('session has expired')));
      db.nextError = const sb.PostgrestException(message: 'Something odd', code: 'XX000');
      await expectLater(repo.loadGoals(), _repoError(contains('Something odd')));
    });

    test('a network failure says so', () async {
      db.nextError = Exception('XMLHttpRequest error');
      await expectLater(repo.loadActivity(), _repoError(contains('internet connection')));
      db.nextError = Exception('Failed host lookup');
      await expectLater(repo.seedDemoPortfolio(), _repoError(contains('internet connection')));
    });

    test('describeDataError passes repository messages through', () {
      expect(describeDataError(const RepositoryException('As is.')), 'As is.');
    });

    test('isDatabaseId tells uuids from local ids', () {
      expect(isDatabaseId('6f1c2a3b-4d5e-4f60-8a7b-9c0d1e2f3a4b'), isTrue);
      expect(isDatabaseId('6F1C2A3B-4D5E-4F60-8A7B-9C0D1E2F3A4B'), isTrue);
      expect(isDatabaseId('eq-mebl'), isFalse);
      expect(isDatabaseId('manual-1'), isFalse);
    });
  });

  group('AppState on SupabaseRepository', () {
    test('is not demo mode, loads, and saves onboarding to the profile row', () async {
      final s = AppState(repository: repo);
      expect(s.isDemoMode, isFalse);
      await s.load();
      expect(s.loadState, LoadState.ready);
      expect(s.riskProfile, isNull);
      expect(s.holdings, isEmpty);

      await s.completeOnboarding(RiskProfile.balanced, islamicOnly: false);
      expect(db.profile!['risk_profile'], 'balanced');
      expect(db.profile!['islamic_only'], isFalse);

      // A fresh session (a browser refresh) no longer needs the quiz.
      final again = AppState(repository: SupabaseRepository(db));
      await again.load();
      expect(again.riskProfile, RiskProfile.balanced);
    });

    test('a manual holding gets its database id and an activity entry', () async {
      final s = AppState(repository: repo);
      await s.load();
      await s.addManualHolding(_holding());

      expect(s.holdings.single.id, isNot('local-1'));
      expect(isDatabaseId(s.holdings.single.id), isTrue);
      expect(db.tables['activity_log']!.single['message'], contains('Test savings'));
      expect(s.saveError, isNull);
    });

    test('a refused save rolls back with the readable reason', () async {
      final s = AppState(repository: repo);
      await s.load();
      await s.addManualHolding(_holding(value: -1));

      expect(s.holdings, isEmpty);
      expect(s.saveError, contains('The value cannot be negative.'));
      expect(db.sent, isEmpty);
    });

    test('a failed load shows the readable reason', () async {
      db.nextError = Exception('XMLHttpRequest error');
      final s = AppState(repository: repo);
      await s.load();
      expect(s.loadState, LoadState.error);
      expect(s.loadError, contains('internet connection'));
    });

    test('loading the demo portfolio seeds and reloads', () async {
      db.seedRows = [for (final h in demoHoldings.take(3)) holdingToRow(h)];
      final s = AppState(repository: repo);
      await s.load();
      expect(s.holdings, isEmpty);

      expect(await s.loadDemoPortfolio(), isTrue);
      expect(s.holdings, hasLength(3));
      expect(s.activity.first, 'Loaded the demo portfolio');
    });
  });
}

/// Answers the first profile write slowest, to show writes are not
/// overlapped.
class _SlowProfileGateway extends FakeSupabaseGateway {
  final order = <String>[];
  var _calls = 0;

  @override
  Future<bool> updateProfile(DbRow row) async {
    final delay = _calls++ == 0 ? 30 : 0;
    await Future<void>.delayed(Duration(milliseconds: delay));
    order.add(row['nisab_basis'] as String);
    return super.updateProfile(row);
  }
}
