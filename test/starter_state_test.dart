import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/data/validation.dart' show validateTicker;
import 'package:portfolio_app/models/models.dart';

import 'support/fake_mizan_api.dart';
import 'support/fake_supabase_gateway.dart';

/// Plan F1 in AppState: the investor answers, the starter request and its
/// job (on recorded replies), accepting a plan into the account (all or
/// none, rolled back on failure), the stored proposal, and the PSX demo
/// stocks. No network: a fake API and fake repositories.

StarterRequest _request({RiskProfile risk = RiskProfile.balanced}) => StarterRequest(
      amountPkr: 1000000,
      risk: risk,
      goal: InvestGoal.growth,
      horizon: InvestHorizon.oneToThree,
      experience: InvestExperience.beginner,
    );

AppState _state(FakeMizanApi api, {PortfolioRepository? repository}) => AppState(
      repository: repository,
      agentApi: api,
      starterPollInterval: Duration.zero,
      clock: () => DateTime(2026, 12, 9, 10),
    );

/// A recorded reply with one change made to its JSON.
StarterReply _edited(String name, void Function(Map<String, dynamic> body) edit) {
  final body = jsonDecode(jsonEncode(recordedAdvisorFile(name)['body'])) as Map<String, dynamic>;
  edit(body);
  return StarterReply.fromJson(body);
}

/// Every holding write fails, as an offline repository would.
class _FailingHoldings extends DemoRepository {
  @override
  Future<void> saveHolding(Holding holding) async => throw const RepositoryException('offline');
}

class _FailingInvestor extends DemoRepository {
  @override
  Future<void> saveInvestor(InvestorProfile investor) async => throw const RepositoryException('offline');
}

class _FailingProposals extends DemoRepository {
  @override
  Future<SavedProposal> saveProposal(SavedProposal proposal) async => throw const RepositoryException('offline');
}

FakeSupabaseGateway _onboarded() => FakeSupabaseGateway()..profile!['risk_profile'] = 'balanced';

void main() {
  group('investor answers', () {
    const answers = InvestorProfile(
      goal: InvestGoal.income,
      horizon: InvestHorizon.threePlus,
      investableAmount: 750000,
      monthlyTopup: 25000,
      experience: InvestExperience.intermediate,
    );

    test('onboarding saves the risk profile and then the answers', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);
      await s.completeOnboarding(RiskProfile.growth, islamicOnly: false, investor: answers);
      expect(s.riskProfile, RiskProfile.growth);
      expect(s.investor, answers);
      final stored = await repo.loadProfile();
      expect(stored.riskProfile, RiskProfile.growth);
      expect(stored.investor, answers);
      // A later settings write does not wipe them.
      await s.setViewDensity(ViewDensity.detailed);
      expect((await repo.loadProfile()).investor, answers);
    });

    test('a failed save puts the previous answers back and says so', () async {
      final s = AppState(repository: _FailingInvestor());
      expect(await s.saveInvestor(answers), isFalse);
      expect(s.investor.isEmpty, isTrue);
      expect(s.saveError, contains('Could not save your investing answers'));
    });

    test('an answer the database would refuse is not sent', () async {
      final s = AppState();
      expect(await s.saveInvestor(const InvestorProfile(investableAmount: 0)), isFalse);
      expect(s.saveError, contains('more than zero'));
      expect(s.investor.isEmpty, isTrue);
    });

    test('Supabase: only the five investor columns are sent, and they load back', () async {
      final db = _onboarded();
      final s = AppState(repository: SupabaseRepository(db));
      await s.load();
      db.sent.clear();
      expect(await s.saveInvestor(answers), isTrue);
      expect(db.sent.single.$1, 'profiles');
      expect(db.sent.single.$2, {
        'goal': 'income',
        'horizon': '3y_plus',
        'investable_amount': 750000.0,
        'monthly_topup': 25000.0,
        'experience': 'intermediate',
      });
      final again = AppState(repository: SupabaseRepository(db));
      await again.load();
      expect(again.investor, answers);
    });

    test('a profile row from before migration 000006 reads as not answered; an unknown goal is refused', () {
      final row = Map<String, dynamic>.of(_onboarded().profile!);
      expect(profileFromRow(row).investor.isEmpty, isTrue);
      expect(() => profileFromRow({...row, 'goal': 'yolo'}), throwsFormatException);
      expect(profileToRow(profileFromRow(row)).containsKey('goal'), isFalse);
    });
  });

  group('holding ticker', () {
    Holding equity({String? ticker, AssetClass c = AssetClass.equity}) => Holding(
          id: 'x',
          name: 'OGDC',
          subtitle: '',
          assetClass: c,
          value: 100,
          invested: 0,
          valuationSource: ValuationSource.manual,
          liquidity: Liquidity.days,
          lastPriced: DateTime(2026, 12, 8),
          ticker: ticker,
        );

    test('an equity round trips its ticker; other classes never send the column', () {
      final row = holdingToRow(equity(ticker: 'OGDC'));
      expect(row['ticker'], 'OGDC');
      final back = holdingFromRow({...row, 'id': '00000000-0000-4000-8000-000000000001'});
      expect(back.ticker, 'OGDC');
      expect(holdingToRow(equity(c: AssetClass.cash)).containsKey('ticker'), isFalse);
      expect(holdingToRow(equity()).containsKey('ticker'), isTrue);
    });

    test('a ticker is refused on a non-equity and in the wrong shape', () {
      expect(holdingProblem(equity(ticker: 'OGDC', c: AssetClass.cash)), contains('Only an equity'));
      expect(holdingProblem(equity(ticker: 'og dc')), contains('not a PSX symbol'));
      expect(holdingProblem(equity(ticker: 'ENGROH')), isNull);
      expect(validateTicker(' ogdc '), isNull);
      expect(validateTicker('TOOLONGTICKER1'), isNotNull);
    });
  });

  group('starter request and its job', () {
    test('shows the code answer at once, then follows the job to the final answer', () async {
      final api = FakeMizanApi()..jobReplies = [recordedStarter('starter_running'), recordedStarter('starter_finished')];
      final s = _state(api);
      final seen = <(StarterStatus, String?)>[];
      s.addListener(() => seen.add((s.starterStatus, s.starterAdvice?.stage)));

      await s.requestStarter(_request());

      expect(api.starters.single.toJson()['risk_level'], 'Balanced');
      expect(seen, contains((StarterStatus.running, 'code')));
      expect(api.jobChecks, ['c51d199ddc244480b7207501c4fac40d', 'c51d199ddc244480b7207501c4fac40d']);
      expect(s.starterStatus, StarterStatus.done);
      expect(s.starterFinished, isTrue);
      expect(s.starterAdvice!.isFinal, isTrue);
      expect(s.starterAdvice!.explanationSource, 'model');
      expect(s.starterFailure, isNull);
    });

    test('a request with a problem is not sent', () async {
      final api = FakeMizanApi();
      final s = _state(api);
      await s.requestStarter(StarterRequest(
        amountPkr: -5,
        risk: RiskProfile.balanced,
        goal: InvestGoal.growth,
        horizon: InvestHorizon.oneToThree,
        experience: InvestExperience.beginner,
      ));
      expect(api.starters, isEmpty);
      expect(s.starterStatus, StarterStatus.failed);
      expect(s.starterFailure!.title, 'Request not sent');
    });

    test('a refused request keeps the backend\'s message and shows no plan', () async {
      final api = FakeMizanApi()
        ..starterFailure = MizanApiFailure.fromAdviceStatus(422, "unknown risk level 'reckless'");
      final s = _state(api);
      await s.requestStarter(_request());
      expect(s.starterStatus, StarterStatus.failed);
      expect(s.starterAdvice, isNull);
      expect(s.starterFailure!.detail, contains('reckless'));
    });

    test('a failed check keeps the code answer; "Check again" follows the same job to the end', () async {
      final api = FakeMizanApi()
        ..jobReplies = [MizanApiFailure.unreachable(Uri.parse('http://fake-debate.test'))];
      final s = _state(api);
      await s.requestStarter(_request());
      expect(s.starterStatus, StarterStatus.failed);
      expect(s.starterFailure!.kind, MizanFailureKind.unreachable);
      expect(s.starterAdvice!.stage, 'code');
      expect(s.starterFinished, isFalse);

      api.jobReplies = [recordedStarter('starter_finished')];
      api.jobChecks.clear();
      await s.resumeStarter();
      expect(api.jobChecks, hasLength(1));
      expect(s.starterStatus, StarterStatus.done);
      expect(s.starterAdvice!.isFinal, isTrue);
    });

    test('a job the service lost says to ask again', () async {
      final api = FakeMizanApi()
        ..jobReplies = [MizanApiFailure.fromAdviceStatus(404, "no advice job 'x'", job: true)];
      final s = _state(api);
      await s.requestStarter(_request());
      expect(s.starterFailure!.kind, MizanFailureKind.adviceJobMissing);
    });

    test('a job that failed (model quota) finishes with its advice and the reason', () async {
      final api = FakeMizanApi()..jobReplies = [recordedStarter('starter_failed')];
      final s = _state(api);
      await s.requestStarter(_request());
      expect(s.starterStatus, StarterStatus.done);
      expect(s.starterJob!.isFailed, isTrue);
      expect(s.starterJob!.error, contains('quota'));
      expect(s.starterAdvice!.plan.picks, isNotEmpty);
    });

    test('stopping keeps the code answer and stops checking', () async {
      final api = FakeMizanApi()..jobReplies = [recordedStarter('starter_running')];
      final s = AppState(agentApi: api, starterPollInterval: const Duration(milliseconds: 20));
      final run = s.requestStarter(_request());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(s.isStarterRunning, isTrue);
      s.stopStarter();
      await run;
      final checks = api.jobChecks.length;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(api.jobChecks.length, checks);
      expect(s.starterStatus, StarterStatus.failed);
      expect(s.starterFailure!.kind, MizanFailureKind.cancelled);
      expect(s.starterAdvice!.stage, 'code');
      s.clearStarter();
      expect(s.starterReply, isNull);
      expect(s.starterStatus, StarterStatus.idle);
    });

    test('without a debate service the starter is not offered and nothing is sent', () {
      expect(AppState().canSuggestStarter, isFalse);
      expect(_state(FakeMizanApi()).canSuggestStarter, isTrue);
    });
  });

  group('accepting a starter plan', () {
    Future<AppState> finished({PortfolioRepository? repository, StarterReply? job}) async {
      final api = FakeMizanApi()..jobReplies = [job ?? recordedStarter('starter_finished')];
      final s = _state(api, repository: repository);
      if (repository is! DemoRepository && repository != null) await s.load();
      await s.requestStarter(_request());
      return s;
    }

    test('is refused while the job runs: the picks can still change', () async {
      final api = FakeMizanApi()..jobReplies = [MizanApiFailure.unreachable(null)];
      final s = _state(api);
      await s.requestStarter(_request());
      final before = s.holdings.length;
      expect(await s.acceptStarterPlan(s.starterAdvice!.plan), isFalse);
      expect(s.saveError, contains('Wait for the checks to finish'));
      expect(s.holdings.length, before);
    });

    test('writes one dated, sourced equity per pick, the proposal and an activity entry', () async {
      final repo = DemoRepository();
      final s = await finished(repository: repo);
      final plan = s.starterAdvice!.plan;
      final before = s.holdings.length;

      expect(await s.acceptStarterPlan(plan), isTrue);

      final added = s.holdings.skip(before).toList();
      expect(added, hasLength(plan.picks.length));
      final efert = added.firstWhere((h) => h.ticker == 'EFERT');
      expect(efert.name, 'EFERT');
      expect(efert.subtitle, 'Engro Fertilizers Limited');
      expect(efert.assetClass, AssetClass.equity);
      expect(efert.quantity, 115);
      expect(efert.unit, 'shares');
      expect(efert.unitPrice, 1195.24);
      expect(efert.value, 137452.6);
      expect(efert.invested, closeTo(137744.69, 0.01));
      expect(efert.valuationSource, ValuationSource.market);
      expect(efert.lastPriced, DateTime(2026, 12, 8));
      expect(efert.notes, contains('close of 2026-12-08 from mizan:advisor price items'));
      expect(efert.notes, contains('http://fake-debate.test'));
      expect(efert.notes, contains('lot size assumed'));
      expect(efert.tags, containsAll(['Starter plan', 'Lot size assumed']));
      expect(added.firstWhere((h) => h.ticker == 'OGDC').tags, contains('Not yet debated'));
      expect(s.activity.first, contains('accepted a starter portfolio: 8 PSX stocks'));
      expect(s.saveError, isNull);

      final proposal = repo.proposals.single;
      expect(proposal.accepted, isTrue);
      expect(proposal.acceptedAt, DateTime(2026, 12, 9, 10));
      expect(proposal.request['risk_level'], 'Balanced');
      expect(proposal.request['accepted_variant'], 'main');
      expect(proposal.request['accepted_plan_id'], plan.planId);
      expect((proposal.reply['job']! as Map)['status'], 'done');

      // Once only.
      expect(await s.acceptStarterPlan(plan), isFalse);
      expect(s.holdings.length, before + plan.picks.length);
    });

    test('a variant can be accepted, and the proposal says which', () async {
      final repo = DemoRepository();
      final s = await finished(repository: repo);
      final safer = s.starterAdvice!.plan.safer!;
      expect(await s.acceptStarterPlan(safer, variant: 'safer'), isTrue);
      expect(repo.proposals.single.request['accepted_variant'], 'safer');
      expect(s.activity.first, contains('the safer variant'));
      expect(s.activity.first, contains('Conservative'));
    });

    test('a failed write rolls every pick back and says so; nothing is recorded', () async {
      final repo = _FailingHoldings();
      final s = await finished(repository: repo);
      final before = s.holdings.length;
      final activity = s.activity.length;
      expect(await s.acceptStarterPlan(s.starterAdvice!.plan), isFalse);
      expect(s.holdings.length, before);
      expect(s.activity.length, activity);
      expect(s.saveError, contains('Could not add the starter portfolio'));
      expect(s.saveError, contains('undone'));
      expect(repo.proposals, isEmpty);
      expect(s.starterAcceptedPlanId, isNull);
    });

    test('if only the proposal record fails, the holdings stay and the message says so', () async {
      final s = await finished(repository: _FailingProposals());
      final before = s.holdings.length;
      expect(await s.acceptStarterPlan(s.starterAdvice!.plan), isTrue);
      expect(s.holdings.length, before + 8);
      expect(s.saveError, contains('record of the proposal was not saved'));
    });

    test('a plan the backend does not recommend cannot be accepted', () async {
      final notRecommended = _edited('starter_finished', (b) {
        b['advice']['plan']['recommended'] = false;
        b['advice']['plan']['not_recommended_reason'] = 'the amount is too small for one lot of any pick';
      });
      final s = await finished(job: notRecommended);
      expect(await s.acceptStarterPlan(s.starterAdvice!.plan), isFalse);
      expect(s.saveError, contains('too small'));
    });

    test('Supabase: one insert of eight equity rows with tickers, then the proposal row', () async {
      final db = _onboarded();
      final s = await finished(repository: SupabaseRepository(db));
      expect(await s.acceptStarterPlan(s.starterAdvice!.plan), isTrue);
      final batch = db.batches.single;
      expect(batch.$1, 'holdings');
      expect(batch.$2, hasLength(8));
      expect(batch.$2.map((r) => r['ticker']), containsAll(['EFERT', 'HUBC', 'OGDC']));
      expect(batch.$2.every((r) => r['asset_class'] == 'equity' && r['valuation_source'] == 'market'), isTrue);
      expect(batch.$2.first['last_priced'], startsWith('2026-12-0'));
      // The stored copies (with database ids) replace the optimistic ones.
      expect(s.holdings.every((h) => isDatabaseId(h.id)), isTrue);
      final proposal = db.tables['portfolio_proposals']!.single;
      expect(proposal['accepted'], isTrue);
      expect(proposal['accepted_at'], isNotNull);
      expect((proposal['request'] as Map)['amount_pkr'], 1000000.0);
      expect(db.tables['activity_log']!.last['message'], contains('starter portfolio'));
    });

    test('Supabase: a refused insert leaves nothing behind', () async {
      final db = _onboarded();
      final s = await finished(repository: SupabaseRepository(db));
      db.nextError = Exception('XMLHttpRequest error');
      expect(await s.acceptStarterPlan(s.starterAdvice!.plan), isFalse);
      expect(db.tables['holdings'], isEmpty);
      expect(db.tables['portfolio_proposals'], isEmpty);
      expect(s.holdings, isEmpty);
      expect(s.saveError, contains('Could not reach the server'));
    });
  });

  group('PSX demo stocks', () {
    test('the seven are the demo equities, all in the debate universe list', () {
      expect(psxDemoHoldings.map((h) => h.name), psxDemoTickers);
      expect(psxDemoHoldings.every((h) => h.quantity != null && h.unitPrice != null), isTrue);
    });

    test('demo mode already holds all seven, so there is nothing to add', () async {
      final s = AppState();
      expect(s.psxDemoCandidates, isEmpty);
      await s.preparePsxDemoStocks();
      expect(s.psxDemoStocks, isEmpty);
      expect(await s.addPsxDemoStocks(), isFalse);
    });

    test('priced from the debate service when it answers, dated and sourced', () async {
      final db = _onboarded();
      final api = FakeMizanApi();
      final s = _state(api, repository: SupabaseRepository(db));
      await s.load();
      await s.preparePsxDemoStocks();
      expect(api.priceCalls, psxDemoTickers);
      expect(s.psxDemoState, LookupState.ready);
      expect(s.psxDemoStocks, hasLength(7));
      final ogdc = s.psxDemoStocks.first;
      expect(ogdc.fromBackend, isTrue);
      expect(ogdc.price, 120.5);
      expect(ogdc.priceDate, DateTime(2026, 12, 8));
      expect(ogdc.source, 'test-feed, snapshot test-snapshot');
      expect(ogdc.quantity, 1500);

      expect(await s.addPsxDemoStocks(), isTrue);
      final rows = db.batches.single.$2;
      expect(rows.map((r) => r['ticker']), psxDemoTickers);
      expect(rows.every((r) => r['valuation_source'] == 'market'), isTrue);
      expect(s.activity.first, contains('loaded 7 PSX demo stocks (7 priced by the debate service, 0 at demo prices)'));
      // Loaded once: nothing left to add.
      expect(s.psxDemoCandidates, isEmpty);
    });

    test('falls back to the demo price, labelled as demo, when a price cannot be fetched', () async {
      final db = _onboarded();
      final api = FakeMizanApi()
        ..onPrices = (t, _) async => t == 'OGDC'
            ? throw MizanApiFailure.unreachable(null)
            : const TickerPrices(ticker: 'X', source: 'psxdata', rows: []);
      final s = _state(api, repository: SupabaseRepository(db));
      await s.load();
      await s.preparePsxDemoStocks();
      final ogdc = s.psxDemoStocks.firstWhere((x) => x.ticker == 'OGDC');
      expect(ogdc.fromBackend, isFalse);
      expect(ogdc.price, 286.40);
      expect(ogdc.priceDate, DateTime(2026, 9, 9));
      expect(ogdc.source, contains('demo data'));
      expect(ogdc.fallbackReason, contains('Backend not reachable'));
      expect(s.psxDemoStocks.firstWhere((x) => x.ticker == 'SYS').fallbackReason, contains('no close'));

      expect(await s.addPsxDemoStocks(), isTrue);
      final h = s.holdings.firstWhere((x) => x.ticker == 'OGDC');
      expect(h.valuationSource, ValuationSource.manual);
      expect(h.tags, containsAll(['PSX demo', 'Demo price']));
      expect(h.notes, contains('DEMO price'));
    });

    test('without a debate service every price is the labelled demo one and nothing is sent', () async {
      final db = _onboarded();
      final s = AppState(repository: SupabaseRepository(db));
      await s.load();
      await s.preparePsxDemoStocks();
      expect(s.psxDemoStocks.every((x) => !x.fromBackend), isTrue);
      expect(s.psxDemoStocks.first.fallbackReason, contains('No debate service'));
    });

    test('a failed write rolls all seven back', () async {
      final db = _onboarded();
      final s = _state(FakeMizanApi(), repository: SupabaseRepository(db));
      await s.load();
      await s.preparePsxDemoStocks();
      db.nextError = Exception('XMLHttpRequest error');
      expect(await s.addPsxDemoStocks(), isFalse);
      expect(s.holdings, isEmpty);
      expect(s.saveError, contains('Could not add the PSX demo stocks'));
    });
  });

  test('DemoRepository.addHoldings is all or none', () async {
    final repo = _FailingHoldings();
    final before = (await repo.loadHoldings()).length;
    await expectLater(repo.addHoldings([psxDemoHoldings.first]), throwsA(isA<RepositoryException>()));
    expect((await repo.loadHoldings()).length, before);
  });
}
