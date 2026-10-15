import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/models/models.dart';

/// AppState add / edit / delete for every kind of manual entry (plan step 5):
/// optimistic, saved through the repository, logged, and rolled back with a
/// visible error when the save fails.

/// Demo data, but every write of a portfolio item throws.
class _FailingRepository extends DemoRepository {
  Never _fail() => throw const RepositoryException('save rejected');

  @override
  Future<void> saveHolding(Holding holding) async => _fail();
  @override
  Future<void> deleteHolding(String id) async => _fail();
  @override
  Future<void> saveLiability(Liability liability) async => _fail();
  @override
  Future<void> deleteLiability(String id) async => _fail();
  @override
  Future<void> saveGoal(Goal goal) async => _fail();
  @override
  Future<void> deleteGoal(String id) async => _fail();
  @override
  Future<void> saveCommittee(Committee committee) async => _fail();
  @override
  Future<void> deleteCommittee(String id) async => _fail();
}

/// Stores added liabilities under a new id, as a database would.
class _RenamingRepository extends DemoRepository {
  @override
  Future<Liability> addLiability(Liability l) async {
    final stored = Liability(
      id: 'db-liability',
      name: l.name,
      institution: l.institution,
      outstanding: l.outstanding,
      monthlyPayment: l.monthlyPayment,
      ratePct: l.ratePct,
      endsOn: l.endsOn,
    );
    await saveLiability(stored);
    return stored;
  }
}

Liability _liability({String id = 'local-liability-1', String name = 'Bike loan', double outstanding = 90000}) =>
    Liability(
      id: id,
      name: name,
      institution: 'Bank Alfalah',
      outstanding: outstanding,
      monthlyPayment: 7500,
      ratePct: 21,
      endsOn: DateTime(2027, 12, 1),
    );

Goal _goal({String id = 'local-goal-1', String name = 'Umrah', double target = 600000}) => Goal(
      id: id,
      name: name,
      icon: '🕋',
      targetToday: target,
      saved: 50000,
      targetDate: DateTime(2028, 1, 1),
      monthly: 20000,
      inflationPct: 9,
    );

Committee _committee({String id = 'local-committee-1', int members = 10, int payout = 4}) =>
    Committee(
      id: id,
      name: 'Office committee',
      monthlyAmount: 25000,
      members: members,
      currentMonth: 2,
      myPayoutMonth: payout,
      organiser: 'Saima',
      startedOn: DateTime(2026, 8, 1),
    );

Holding _holding({String id = 'local-holding-1', double value = 250000}) => Holding(
      id: id,
      name: 'Prize bonds',
      subtitle: 'Rs 750 denomination',
      assetClass: AssetClass.savings,
      value: value,
      invested: 250000,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.weeks,
      lastPriced: kToday,
    );

void main() {
  group('holdings', () {
    test('edit replaces in place, is saved and logged', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);
      final original = s.holdings[3];
      final edited = Holding(
        id: original.id,
        name: 'Renamed',
        subtitle: original.subtitle,
        assetClass: original.assetClass,
        value: original.value + 1,
        invested: original.invested,
        valuationSource: ValuationSource.manual,
        liquidity: original.liquidity,
        lastPriced: kToday,
      );

      expect(await s.updateHolding(edited), isTrue);

      expect(s.holdings[3].name, 'Renamed');
      expect(s.holdings.length, demoHoldings.length);
      expect((await repo.loadHoldings())[3].name, 'Renamed');
      expect(s.activity.first, '${Persona.initials} edited "Renamed"');
      expect((await repo.loadActivity()).first.message, s.activity.first);
      expect(s.saveError, isNull);
    });

    test('delete removes, is saved and logged', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);
      final target = s.holdings.first;
      final before = s.totalAssets;

      expect(await s.deleteHolding(target.id), isTrue);

      expect(s.holdingById(target.id), isNull);
      expect(s.totalAssets, closeTo(before - target.value, 0.01));
      expect((await repo.loadHoldings()).any((h) => h.id == target.id), isFalse);
      expect(s.activity.first, '${Persona.initials} deleted "${target.name}"');
    });

    test('a failed edit goes back to the previous holding', () async {
      final s = AppState(repository: _FailingRepository());
      final original = s.holdings[2];
      final pending = s.updateHolding(_holding(id: original.id));
      // Optimistic: visible before the save finishes.
      expect(s.holdings[2].name, 'Prize bonds');
      expect(await pending, isFalse);

      expect(identical(s.holdings[2], original), isTrue);
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('Could not save your changes to "Prize bonds".'));
      expect(s.saveError, contains('save rejected'));
    });

    test('a failed delete puts the holding back where it was', () async {
      final s = AppState(repository: _FailingRepository());
      final ids = s.holdings.map((h) => h.id).toList();
      final pending = s.deleteHolding(ids[5]);
      expect(s.holdingById(ids[5]), isNull);
      expect(await pending, isFalse);

      expect(s.holdings.map((h) => h.id), ids);
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('Could not delete'));
    });

    test('an invalid holding is refused before anything changes', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);
      var notified = 0;
      s.addListener(() => notified++);

      expect(await s.addManualHolding(_holding(value: -1)), isFalse);

      expect(s.holdings.length, demoHoldings.length);
      expect((await repo.loadHoldings()).length, demoHoldings.length);
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('The value cannot be negative.'));
      expect(notified, 1);
    });

    test('editing a holding that is gone reports it', () async {
      final s = AppState();
      expect(await s.updateHolding(_holding(id: 'no-such-id')), isFalse);
      expect(s.saveError, contains('no longer in your portfolio'));
      expect(s.activity, isEmpty);
    });
  });

  group('liabilities', () {
    test('add, edit and delete are saved and logged', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);
      final before = s.totalLiabilities;

      expect(await s.addLiability(_liability()), isTrue);
      expect(s.liabilities.last.name, 'Bike loan');
      expect(s.totalLiabilities, closeTo(before + 90000, 0.01));
      expect(s.activity.first, '${Persona.initials} added the liability "Bike loan"');

      expect(await s.updateLiability(_liability(name: 'Bike loan (Honda)', outstanding: 80000)), isTrue);
      expect(s.liabilities.last.outstanding, 80000);
      expect((await repo.loadLiabilities()).last.name, 'Bike loan (Honda)');
      expect(s.activity.first, contains('edited the liability "Bike loan (Honda)"'));

      expect(await s.deleteLiability('local-liability-1'), isTrue);
      expect(s.liabilities.length, demoLiabilities.length);
      expect((await repo.loadLiabilities()).length, demoLiabilities.length);
      expect(s.activity.first, contains('deleted the liability'));
      expect((await repo.loadActivity()).length, 3);
    });

    test('an added liability takes the stored id', () async {
      final s = AppState(repository: _RenamingRepository());
      await s.addLiability(_liability());
      expect(s.liabilities.any((l) => l.id == 'local-liability-1'), isFalse);
      expect(s.liabilities.last.id, 'db-liability');
    });

    test('failed add, edit and delete all roll back', () async {
      final s = AppState(repository: _FailingRepository());
      final before = s.liabilities;

      expect(await s.addLiability(_liability()), isFalse);
      expect(s.liabilities, before);

      final card = before.last;
      expect(await s.updateLiability(_liability(id: card.id, name: 'Changed')), isFalse);
      expect(identical(s.liabilities.last, card), isTrue);

      expect(await s.deleteLiability(card.id), isFalse);
      expect(s.liabilities.map((l) => l.id), before.map((l) => l.id));
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('Could not delete "${card.name}".'));
    });

    test('a negative amount is refused', () async {
      final s = AppState();
      expect(await s.addLiability(_liability(outstanding: -1)), isFalse);
      expect(s.saveError, contains('cannot be negative'));
      expect(s.liabilities.length, demoLiabilities.length);
    });
  });

  group('goals', () {
    test('add, edit and delete are saved and logged', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);

      expect(await s.addGoal(_goal()), isTrue);
      expect(s.goals.last.name, 'Umrah');
      expect(s.activity.first, '${Persona.initials} added the goal "Umrah"');

      final first = s.goals.first;
      expect(await s.updateGoal(_goal(id: first.id, name: 'Renamed goal')), isTrue);
      expect(s.goals.first.name, 'Renamed goal');
      expect((await repo.loadGoals()).first.name, 'Renamed goal');

      expect(await s.deleteGoal(first.id), isTrue);
      expect(s.goals.any((g) => g.id == first.id), isFalse);
      expect(s.goals.length, demoGoals.length);
      expect(s.activity.first, contains('deleted the goal "Renamed goal"'));
    });

    test('a target of zero is refused (target_today > 0)', () async {
      final s = AppState();
      expect(await s.addGoal(_goal(target: 0)), isFalse);
      expect(s.saveError, contains('more than zero'));
      expect(s.goals.length, demoGoals.length);
    });

    test('a failed edit and delete roll back', () async {
      final s = AppState(repository: _FailingRepository());
      final first = s.goals.first;

      expect(await s.updateGoal(_goal(id: first.id)), isFalse);
      expect(identical(s.goals.first, first), isTrue);
      expect(await s.deleteGoal(first.id), isFalse);
      expect(s.goals.first.id, first.id);
      expect(s.goals.length, demoGoals.length);
      expect(s.activity, isEmpty);
      expect(s.saveError, isNotNull);
    });
  });

  group('committee', () {
    test('delete, add and edit are saved and logged', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);

      expect(await s.deleteCommittee(demoCommittee.id), isTrue);
      expect(s.committees, isEmpty);

      expect(await s.addCommittee(_committee()), isTrue);
      expect(s.committees.single.name, 'Office committee');

      expect(await s.updateCommittee(_committee(payout: 9)), isTrue);
      expect(s.committees.single.myPayoutMonth, 9);
      expect((await repo.loadCommittees()).single.myPayoutMonth, 9);
      expect(s.activity.take(3), [
        '${Persona.initials} edited the committee "Office committee"',
        '${Persona.initials} added the committee "Office committee"',
        '${Persona.initials} deleted the committee "${demoCommittee.name}"',
      ]);
    });

    test('a payout month after the last member is refused', () async {
      final s = AppState();
      expect(await s.updateCommittee(_committee(id: demoCommittee.id, members: 5, payout: 6)), isFalse);
      expect(s.saveError, contains('payout month'));
      expect(s.committees.single.myPayoutMonth, demoCommittee.myPayoutMonth);
    });

    test('a failed delete puts the committee back', () async {
      final s = AppState(repository: _FailingRepository());
      expect(await s.deleteCommittee(demoCommittee.id), isFalse);
      expect(s.committees.single.id, demoCommittee.id);
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('Could not delete'));
    });
  });
}
