import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/load_gate.dart';

/// A repository that is not the demo one, so `AppState` has to load it. Loads
/// can be made to fail, or held open until [release] is called.
class _FakeRepository implements PortfolioRepository {
  _FakeRepository({this.failLoads = false, this.holdLoads = false});

  bool failLoads;
  bool holdLoads;
  final _source = DemoRepository();
  Completer<void>? _gate;
  int loadCalls = 0;

  void release() => _gate?.complete();

  Future<T> _read<T>(Future<T> Function() read) async {
    if (holdLoads) {
      _gate ??= Completer<void>();
      await _gate!.future;
    }
    if (failLoads) throw StateError('network down');
    return read();
  }

  @override
  Future<UserProfile> loadProfile() {
    loadCalls++;
    return _read(_source.loadProfile);
  }

  @override
  Future<List<Holding>> loadHoldings() => _read(_source.loadHoldings);
  @override
  Future<List<Liability>> loadLiabilities() => _read(_source.loadLiabilities);
  @override
  Future<List<Goal>> loadGoals() => _read(_source.loadGoals);
  @override
  Future<List<Committee>> loadCommittees() => _read(_source.loadCommittees);
  @override
  Future<List<ActivityEntry>> loadActivity() => _read(_source.loadActivity);

  @override
  Future<void> saveProfile(UserProfile profile) => _source.saveProfile(profile);
  @override
  Future<void> saveRates(UserProfile profile) => _source.saveRates(profile);
  @override
  Future<List<NetWorthSnapshot>> loadSnapshots() => _source.loadSnapshots();
  @override
  Future<NetWorthSnapshot> saveTodaySnapshot(double a, double l, double n, {required DateTime today}) =>
      _source.saveTodaySnapshot(a, l, n, today: today);
  @override
  Future<void> saveHolding(Holding holding) => _source.saveHolding(holding);
  @override
  Future<void> saveLiability(Liability liability) => _source.saveLiability(liability);
  @override
  Future<void> saveGoal(Goal goal) => _source.saveGoal(goal);
  @override
  Future<void> saveCommittee(Committee committee) => _source.saveCommittee(committee);
  @override
  Future<void> addActivity(ActivityEntry entry) => _source.addActivity(entry);

  @override
  Future<Holding> addHolding(Holding holding) => _source.addHolding(holding);
  @override
  Future<Holding> updateHolding(Holding holding) => _source.updateHolding(holding);
  @override
  Future<void> deleteHolding(String id) => _source.deleteHolding(id);
  @override
  Future<Liability> addLiability(Liability liability) => _source.addLiability(liability);
  @override
  Future<Liability> updateLiability(Liability liability) => _source.updateLiability(liability);
  @override
  Future<void> deleteLiability(String id) => _source.deleteLiability(id);
  @override
  Future<Goal> addGoal(Goal goal) => _source.addGoal(goal);
  @override
  Future<Goal> updateGoal(Goal goal) => _source.updateGoal(goal);
  @override
  Future<void> deleteGoal(String id) => _source.deleteGoal(id);
  @override
  Future<Committee> addCommittee(Committee committee) => _source.addCommittee(committee);
  @override
  Future<Committee> updateCommittee(Committee committee) => _source.updateCommittee(committee);
  @override
  Future<void> deleteCommittee(String id) => _source.deleteCommittee(id);
  bool failSeed = false;

  @override
  Future<bool> seedDemoPortfolio() async {
    if (failSeed) throw const RepositoryException('seed rejected');
    return _source.seedDemoPortfolio();
  }

  @override
  Future<ModelBackend> loadModelBackend() => _source.loadModelBackend();

  @override
  Future<void> saveModelBackend(ModelBackend backend) => _source.saveModelBackend(backend);

  @override
  Future<List<SavedDebate>> loadDebates() => _source.loadDebates();

  @override
  Future<SavedDebate> saveDebate(SavedDebate debate) => _source.saveDebate(debate);

  @override
  Future<void> deleteDebate(String id) => _source.deleteDebate(id);

  @override
  Future<void> saveInvestor(InvestorProfile investor) => _source.saveInvestor(investor);

  @override
  Future<List<Holding>> addHoldings(List<Holding> holdings) => _source.addHoldings(holdings);

  @override
  Future<SavedProposal> saveProposal(SavedProposal proposal) => _source.saveProposal(proposal);
}

/// Stores added holdings under a new id, as a database would.
class _RenamingRepository extends _FakeRepository {
  var _next = 0;

  @override
  Future<Holding> addHolding(Holding holding) async {
    final stored = Holding(
      id: 'db-${++_next}',
      name: holding.name,
      subtitle: holding.subtitle,
      assetClass: holding.assetClass,
      value: holding.value,
      invested: holding.invested,
      valuationSource: holding.valuationSource,
      liquidity: holding.liquidity,
      lastPriced: holding.lastPriced,
    );
    await _source.saveHolding(stored);
    return stored;
  }
}

class _CountingProfileRepository extends _FakeRepository {
  int profileSaves = 0;

  @override
  Future<void> saveProfile(UserProfile profile) {
    profileSaves++;
    return super.saveProfile(profile);
  }
}

/// Demo data, but every write throws (or only the activity log write does).
class _FailingWritesRepository extends DemoRepository {
  _FailingWritesRepository({this.onlyActivityFails = false});

  final bool onlyActivityFails;

  @override
  Future<void> saveProfile(UserProfile profile) async {
    if (!onlyActivityFails) throw StateError('save rejected');
    return super.saveProfile(profile);
  }

  @override
  Future<void> saveHolding(Holding holding) async {
    if (!onlyActivityFails) throw StateError('save rejected');
    return super.saveHolding(holding);
  }

  @override
  Future<void> addActivity(ActivityEntry entry) async => throw StateError('log rejected');
}

Holding _manualHolding() => Holding(
      id: 'manual-test',
      name: 'Test savings account',
      subtitle: 'Added in a test',
      assetClass: AssetClass.cash,
      value: 100000,
      invested: 100000,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.instant,
      lastPriced: kToday,
    );

void main() {
  group('DemoRepository', () {
    test('loads the demo dataset', () async {
      final r = DemoRepository();
      expect((await r.loadHoldings()).length, demoHoldings.length);
      expect((await r.loadLiabilities()).length, demoLiabilities.length);
      expect((await r.loadGoals()).map((g) => g.id), demoGoals.map((g) => g.id));
      expect((await r.loadCommittees()).single.id, demoCommittee.id);
      expect(await r.loadActivity(), isEmpty);
      expect((await r.loadProfile()).riskProfile, isNull);
      expect((await r.loadProfile()).isFiler, Persona.isFiler);
    });

    test('writes never touch the global demo lists', () async {
      final r = DemoRepository();
      final original = demoHoldings.first;
      await r.saveHolding(original.copyWith(value: 1));
      await r.saveHolding(_manualHolding());
      await r.saveGoal(Goal(
        id: 'goal-test',
        name: 'Test goal',
        icon: '•',
        targetToday: 1,
        saved: 0,
        targetDate: DateTime(2030),
        monthly: 0,
        inflationPct: 0,
      ));

      expect(demoHoldings.first.value, original.value);
      expect(demoHoldings.any((h) => h.id == 'manual-test'), isFalse);
      expect(demoGoals.any((g) => g.id == 'goal-test'), isFalse);

      await r.saveLiability(Liability(
        id: 'lia-test',
        name: 'Test loan',
        institution: 'Test bank',
        outstanding: 1,
        monthlyPayment: 1,
        ratePct: 1,
        endsOn: DateTime(2030),
      ));
      await r.saveCommittee(Committee(
        id: demoCommittee.id,
        name: demoCommittee.name,
        monthlyAmount: demoCommittee.monthlyAmount,
        members: demoCommittee.members,
        currentMonth: demoCommittee.currentMonth + 1,
        myPayoutMonth: demoCommittee.myPayoutMonth,
        organiser: demoCommittee.organiser,
        startedOn: demoCommittee.startedOn,
      ));
      expect(demoLiabilities.any((l) => l.id == 'lia-test'), isFalse);
      expect((await r.loadLiabilities()).any((l) => l.id == 'lia-test'), isTrue);
      expect(demoCommittee.currentMonth, 9);
      expect((await r.loadCommittees()).single.currentMonth, 10);
    });

    test('save replaces by id and otherwise appends', () async {
      final r = DemoRepository();
      final first = demoHoldings.first;
      await r.saveHolding(first.copyWith(value: 42));
      await r.saveHolding(_manualHolding());

      final holdings = await r.loadHoldings();
      expect(holdings.length, demoHoldings.length + 1);
      expect(holdings.where((h) => h.id == first.id).single.value, 42);
    });

    test('activity is newest first', () async {
      final r = DemoRepository();
      await r.addActivity(ActivityEntry(message: 'first', createdAt: DateTime(2026)));
      await r.addActivity(ActivityEntry(message: 'second', createdAt: DateTime(2026)));
      expect((await r.loadActivity()).map((e) => e.message), ['second', 'first']);
    });

    test('loaded lists are copies', () async {
      final r = DemoRepository();
      final holdings = await r.loadHoldings();
      holdings.clear();
      expect(await r.loadHoldings(), isNotEmpty);
    });

    test('reset restores the portfolio and keeps settings', () async {
      final r = DemoRepository();
      await r.saveProfile(DemoRepository.demoProfile.copyWith(nisabBasis: NisabBasis.gold));
      await r.saveHolding(_manualHolding());
      await r.addActivity(ActivityEntry(message: 'x', createdAt: DateTime(2026)));

      r.resetPortfolio();

      expect((await r.loadHoldings()).length, demoHoldings.length);
      expect(await r.loadActivity(), isEmpty);
      expect((await r.loadProfile()).nisabBasis, NisabBasis.gold);
    });
  });

  group('DemoRepository add, update and delete', () {
    Liability liability(String id, {double outstanding = 1}) => Liability(
          id: id,
          name: 'Test loan',
          institution: 'Test bank',
          outstanding: outstanding,
          monthlyPayment: 1,
          ratePct: 1,
          endsOn: DateTime(2030),
        );
    Goal goal(String id, {double saved = 0}) => Goal(
          id: id,
          name: 'Test goal',
          icon: '•',
          targetToday: 1,
          saved: saved,
          targetDate: DateTime(2030),
          monthly: 0,
          inflationPct: 0,
        );
    Committee committee(String id, {int currentMonth = 1}) => Committee(
          id: id,
          name: 'Test committee',
          monthlyAmount: 1000,
          members: 10,
          currentMonth: currentMonth,
          myPayoutMonth: 5,
          organiser: 'Test',
          startedOn: DateTime(2026),
        );

    test('holdings: add returns the stored copy, update replaces, delete removes', () async {
      final r = DemoRepository();
      final added = await r.addHolding(_manualHolding());
      expect(added.id, 'manual-test');
      expect((await r.loadHoldings()).where((h) => h.id == 'manual-test'), hasLength(1));

      final updated = await r.updateHolding(added.copyWith(value: 5));
      expect(updated.value, 5);
      expect((await r.loadHoldings()).singleWhere((h) => h.id == 'manual-test').value, 5);

      await r.deleteHolding('manual-test');
      expect((await r.loadHoldings()).any((h) => h.id == 'manual-test'), isFalse);
      expect((await r.loadHoldings()).length, demoHoldings.length);
    });

    test('liabilities, goals and committees: add, update, delete', () async {
      final r = DemoRepository();

      await r.addLiability(liability('lia-test'));
      await r.updateLiability(liability('lia-test', outstanding: 9));
      expect((await r.loadLiabilities()).singleWhere((l) => l.id == 'lia-test').outstanding, 9);
      await r.deleteLiability('lia-test');
      expect((await r.loadLiabilities()).length, demoLiabilities.length);

      await r.addGoal(goal('goal-test'));
      await r.updateGoal(goal('goal-test', saved: 7));
      expect((await r.loadGoals()).singleWhere((g) => g.id == 'goal-test').saved, 7);
      await r.deleteGoal('goal-test');
      expect((await r.loadGoals()).length, demoGoals.length);

      await r.addCommittee(committee('bc-test'));
      await r.updateCommittee(committee('bc-test', currentMonth: 3));
      expect((await r.loadCommittees()).singleWhere((c) => c.id == 'bc-test').currentMonth, 3);
      await r.deleteCommittee('bc-test');
      expect((await r.loadCommittees()).single.id, demoCommittee.id);
    });

    test('update and delete of a missing id fail with a readable message', () async {
      final r = DemoRepository();
      await expectLater(
          r.updateHolding(_manualHolding()),
          throwsA(isA<RepositoryException>()
              .having((e) => e.message, 'message', contains('no longer exists'))));
      await expectLater(r.deleteHolding('nope'), throwsA(isA<RepositoryException>()));
      await expectLater(r.updateLiability(liability('nope')), throwsA(isA<RepositoryException>()));
      await expectLater(r.deleteLiability('nope'), throwsA(isA<RepositoryException>()));
      await expectLater(r.updateGoal(goal('nope')), throwsA(isA<RepositoryException>()));
      await expectLater(r.deleteGoal('nope'), throwsA(isA<RepositoryException>()));
      await expectLater(r.updateCommittee(committee('nope')), throwsA(isA<RepositoryException>()));
      await expectLater(r.deleteCommittee('nope'), throwsA(isA<RepositoryException>()));
    });

    test('seed only fills an empty portfolio', () async {
      final r = DemoRepository();
      expect(await r.seedDemoPortfolio(), isFalse);

      for (final h in await r.loadHoldings()) {
        await r.deleteHolding(h.id);
      }
      expect(await r.seedDemoPortfolio(), isTrue);
      expect((await r.loadHoldings()).length, demoHoldings.length);
      expect((await r.loadActivity()).first.message, 'Loaded the demo portfolio');
      expect(await r.seedDemoPortfolio(), isFalse);
    });
  });

  group('AppState.load', () {
    test('the default demo repository is ready without awaiting', () {
      final s = AppState();
      expect(s.isDemoMode, isTrue);
      expect(s.loadState, LoadState.ready);
      expect(s.holdings, isNotEmpty);
      expect(s.goals.length, demoGoals.length);
      expect(s.committees, isNotEmpty);
      expect(s.liabilities.length, demoLiabilities.length);
    });

    test('another repository starts loading and is ready after load()', () async {
      final repo = _FakeRepository(holdLoads: true);
      final s = AppState(repository: repo);
      expect(s.isDemoMode, isFalse);
      expect(s.loadState, LoadState.loading);
      expect(s.holdings, isEmpty);

      final pending = s.load();
      expect(s.loadState, LoadState.loading);
      repo.release();
      await pending;

      expect(s.loadState, LoadState.ready);
      expect(s.loadError, isNull);
      expect(s.holdings.length, demoHoldings.length);
      expect(s.goals.length, demoGoals.length);
      expect(s.committees.single.id, demoCommittee.id);
      expect(s.liabilities.length, demoLiabilities.length);
      expect(s.netWorth, greaterThan(0));
    });

    test('a failed load sets an error, and a retry recovers', () async {
      final repo = _FakeRepository(failLoads: true);
      final s = AppState(repository: repo);

      await s.load();
      expect(s.loadState, LoadState.error);
      expect(s.loadError, contains('network down'));
      expect(s.holdings, isEmpty);

      repo.failLoads = false;
      await s.load();
      expect(s.loadState, LoadState.ready);
      expect(s.loadError, isNull);
      expect(s.holdings, isNotEmpty);
    });

    test('concurrent load() calls share one fetch', () async {
      final repo = _FakeRepository(holdLoads: true);
      final s = AppState(repository: repo);
      final a = s.load();
      final b = s.load();
      repo.release();
      await Future.wait([a, b]);
      expect(repo.loadCalls, 1);
    });

    test('reloading picks up saved writes', () async {
      final s = AppState();
      await s.setNisabBasis(NisabBasis.gold);
      await s.addManualHolding(_manualHolding());
      await s.load();

      expect(s.nisabBasis, NisabBasis.gold);
      expect(s.holdingById('manual-test'), isNotNull);
      expect(s.activity.first, contains('Test savings account'));
    });

    test('an added holding is swapped for the stored copy with its new id', () async {
      final repo = _RenamingRepository();
      final s = AppState(repository: repo);
      await s.load();

      await s.addManualHolding(_manualHolding());

      expect(s.holdingById('manual-test'), isNull);
      expect(s.holdingById('db-1')?.name, 'Test savings account');
      expect(s.saveError, isNull);
    });

    test('a revaluation outside demo mode is stamped with the real clock', () async {
      final repo = _FakeRepository();
      final s = AppState(repository: repo);
      await s.load();
      final before = DateTime.now();

      await s.revalue('prop-gulberg', 1);

      expect(s.holdingById('prop-gulberg')!.lastPriced.isBefore(before), isFalse);
      expect((await repo.loadHoldings()).singleWhere((h) => h.id == 'prop-gulberg').value, 1);
    });

    test('onboarding saves the risk profile and the Shariah choice in one write', () async {
      final repo = _CountingProfileRepository();
      final s = AppState(repository: repo);
      await s.completeOnboarding(RiskProfile.growth, islamicOnly: false);

      expect(repo.profileSaves, 1);
      final saved = await repo.loadProfile();
      expect(saved.riskProfile, RiskProfile.growth);
      expect(saved.islamicOnly, isFalse);
    });

    test('loading the demo portfolio seeds and shows it without a loading screen', () async {
      final repo = _FakeRepository();
      final s = AppState(repository: repo);
      await s.load();
      for (final h in s.holdings) {
        await repo.deleteHolding(h.id);
      }
      await s.load();
      expect(s.holdings, isEmpty);

      final states = <LoadState>[];
      s.addListener(() => states.add(s.loadState));
      final pending = s.loadDemoPortfolio();
      expect(s.isSeeding, isTrue);
      expect(await pending, isTrue);

      expect(states, everyElement(LoadState.ready));
      expect(s.isSeeding, isFalse);
      expect(s.seedError, isNull);
      expect(s.holdings.length, demoHoldings.length);
      expect(s.activity.first, 'Loaded the demo portfolio');
    });

    test('a failed seed is reported and changes nothing', () async {
      final repo = _FakeRepository()..failSeed = true;
      final s = AppState(repository: repo);
      await s.load();

      expect(await s.loadDemoPortfolio(), isFalse);
      expect(s.seedError, contains('Could not load the demo portfolio'));
      expect(s.seedError, contains('seed rejected'));
      expect(s.isSeeding, isFalse);
      expect(s.loadState, LoadState.ready);
    });

    test('reset is ignored outside demo mode', () async {
      final repo = _FakeRepository();
      final s = AppState(repository: repo);
      await s.load();
      await s.addManualHolding(_manualHolding());
      s.resetDemo();
      expect(s.holdingById('manual-test'), isNotNull);
    });
  });

  group('rollback when a write fails', () {
    test('a setting goes back and the error is visible', () async {
      final s = AppState(repository: _FailingWritesRepository());
      var notified = 0;
      s.addListener(() => notified++);

      final pending = s.setNisabBasis(NisabBasis.gold);
      // Optimistic: the change is visible before the save finishes.
      expect(s.nisabBasis, NisabBasis.gold);
      await pending;

      expect(s.nisabBasis, NisabBasis.silver);
      expect(s.saveError, contains('nisab'));
      expect(s.saveError, contains('save rejected'));
      expect(notified, 2);

      s.clearSaveError();
      expect(s.saveError, isNull);
    });

    test('every profile setter rolls back', () async {
      final s = AppState(repository: _FailingWritesRepository());
      await s.setExplanationMode(ExplanationMode.reasoning);
      await s.setCaptureMode(CaptureMode.manual);
      await s.setIslamicOnly(false);
      await s.setFiler(!Persona.isFiler);
      await s.setViewDensity(ViewDensity.detailed);
      await s.completeOnboarding(RiskProfile.growth);

      expect(s.explanationMode, ExplanationMode.answer);
      expect(s.captureMode, CaptureMode.review);
      expect(s.islamicOnly, isTrue);
      expect(s.isFiler, Persona.isFiler);
      expect(s.viewDensity, ViewDensity.simple);
      expect(s.riskProfile, isNull);
      expect(s.saveError, isNotNull);
    });

    test('a manual holding is removed again', () async {
      final s = AppState(repository: _FailingWritesRepository());
      final before = s.totalAssets;

      final pending = s.addManualHolding(_manualHolding());
      expect(s.holdingById('manual-test'), isNotNull);
      await pending;

      expect(s.holdingById('manual-test'), isNull);
      expect(s.totalAssets, closeTo(before, 0.01));
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('Test savings account'));
    });

    test('a revaluation goes back to the old value and source', () async {
      final s = AppState(repository: _FailingWritesRepository());
      final original = s.holdingById('prop-gulberg')!;

      await s.revalue('prop-gulberg', 1);

      final after = s.holdingById('prop-gulberg')!;
      expect(after.value, original.value);
      expect(after.lastPriced, original.lastPriced);
      expect(after.valuationSource, original.valuationSource);
      expect(s.activity, isEmpty);
      expect(s.saveError, isNotNull);
    });

    test('if only the log write fails, the saved change stays', () async {
      final repo = _FailingWritesRepository(onlyActivityFails: true);
      final s = AppState(repository: repo);

      await s.addManualHolding(_manualHolding());

      expect(s.holdingById('manual-test'), isNotNull);
      expect((await repo.loadHoldings()).any((h) => h.id == 'manual-test'), isTrue);
      expect(s.activity, isEmpty);
      expect(s.saveError, contains('activity log'));
    });
  });

  group('load and save states on screen', () {
    Future<void> pumpGate(WidgetTester tester, AppState state,
        {Widget child = const LoadGate(child: Text('portfolio ready'))}) async {
      await tester.pumpWidget(
        AppTheme(
          palette: AppPalette.light,
          prefs: const AppPrefs(),
          setPrefs: (_) {},
          child: AppScope(
            state: state,
            child: MaterialApp(
              theme: buildMaterialTheme(AppPalette.light),
              home: Scaffold(body: child),
            ),
          ),
        ),
      );
    }

    testWidgets('shows loading, then the child', (tester) async {
      final repo = _FakeRepository(holdLoads: true);
      final state = AppState(repository: repo);
      await pumpGate(tester, state);

      unawaited(state.load());
      await tester.pump();
      expect(find.text('Loading your portfolio'), findsOneWidget);
      expect(find.text('portfolio ready'), findsNothing);

      repo.release();
      await tester.pumpAndSettle();
      expect(find.text('portfolio ready'), findsOneWidget);
    });

    testWidgets('shows the error and retries', (tester) async {
      final repo = _FakeRepository(failLoads: true);
      final state = AppState(repository: repo);
      await pumpGate(tester, state);

      await tester.runAsync(state.load);
      await tester.pump();
      expect(find.text('Your portfolio could not be loaded'), findsOneWidget);
      expect(find.textContaining('network down'), findsOneWidget);

      repo.failLoads = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('portfolio ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed save shows a dismissible notice', (tester) async {
      final state = AppState(repository: _FailingWritesRepository());
      await pumpGate(tester, state, child: const SaveErrorBanner());
      expect(find.text('Not saved'), findsNothing);

      await tester.runAsync(() => state.setNisabBasis(NisabBasis.gold));
      await tester.pump();
      expect(find.text('Not saved'), findsOneWidget);
      expect(find.textContaining('The change was undone'), findsOneWidget);

      await tester.tap(find.text('Dismiss'));
      await tester.pump();
      expect(find.text('Not saved'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
