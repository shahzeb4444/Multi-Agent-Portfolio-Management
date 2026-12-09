import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/models/models.dart';

import 'support/fake_mizan_api.dart';

/// Plan F2 in AppState: what the advisor routes are sent from the account
/// (D24), the Q2 stock question and the Q3 review followed as jobs on the
/// recorded replies, "check these too", "make this my default", and applying
/// a review as holding changes, rolled back on failure (D26, D27). No
/// network: a fake API and in-memory repositories.

final _clock = DateTime(2026, 12, 9, 10);

AppState _state(FakeMizanApi api, {PortfolioRepository? repository}) => AppState(
      repository: repository,
      agentApi: api,
      starterPollInterval: Duration.zero,
      clock: () => _clock,
    );

Holding _equity(String ticker, double shares, double invested, {String? id, bool withTicker = true}) => Holding(
      id: id ?? 'h-${ticker.toLowerCase()}',
      name: ticker,
      subtitle: '$ticker Ltd',
      assetClass: AssetClass.equity,
      value: shares * 100,
      invested: invested,
      valuationSource: ValuationSource.manual,
      liquidity: Liquidity.days,
      lastPriced: DateTime(2026, 12, 1),
      quantity: shares,
      unit: 'shares',
      unitPrice: 100,
      notes: 'Bought through my broker.',
      ticker: withTicker ? ticker : null,
    );

/// The four stocks of the recorded portfolio requests (lots and average cost).
final _recordedStocks = [
  _equity('OGDC', 800, 96000),
  _equity('HUBC', 300, 27000),
  _equity('LUCK', 100, 60000),
  _equity('KEL', 2000, 10000),
];

/// A demo account plus the recorded stocks, with their tickers.
Future<AppState> _withStocks(FakeMizanApi api, {DemoRepository? repository}) async {
  final s = _state(api, repository: repository ?? DemoRepository());
  for (final h in _recordedStocks) {
    expect(await s.addManualHolding(h), isTrue);
  }
  return s;
}

/// The review request as the screen builds it from the account.
PortfolioAdviceRequest _review(AppState s, {String? risk = 'Balanced', String? goal = 'balanced'}) =>
    PortfolioAdviceRequest(
      holdings: s.advisorHoldings.request,
      cashPkr: 50000,
      newCashPkr: 2000000,
      riskLevel: risk,
      goal: goal,
      horizon: '1_3y',
    );

class _FailingUpdates extends DemoRepository {
  bool fail = false;

  @override
  Future<Holding> updateHolding(Holding holding) async {
    if (fail) throw const RepositoryException('offline');
    return super.updateHolding(holding);
  }
}

/// Updates work, the insert of new stocks fails.
class _FailingInserts extends DemoRepository {
  bool fail = false;
  final List<String> updated = [];

  @override
  Future<Holding> updateHolding(Holding holding) async {
    updated.add('${holding.ticker}:${holding.quantity}');
    return super.updateHolding(holding);
  }

  @override
  Future<List<Holding>> addHoldings(List<Holding> holdings) async {
    if (fail) throw const RepositoryException('offline');
    return super.addHoldings(holdings);
  }
}

class _FailingProfile extends DemoRepository {
  @override
  Future<void> saveProfile(UserProfile profile) async => throw const RepositoryException('offline');
}

void main() {
  group('what is sent (D24)', () {
    test('equities with a ticker go as lots = shares with the average cost; the rest are listed with the reason', () async {
      final s = await _withStocks(FakeMizanApi());
      await s.addManualHolding(_equity('MEBL', 10.5, 1000, id: 'h-half'));
      await s.addManualHolding(_equity('SYS', 50, 5000, id: 'h-sys-1'));
      await s.addManualHolding(_equity('SYS', 20, 2000, id: 'h-sys-2'));
      final a = s.advisorHoldings;
      expect(a.request.map((h) => h.toJson()), [
        {'ticker': 'OGDC', 'lots': 800, 'avg_cost_pkr': 120.0},
        {'ticker': 'HUBC', 'lots': 300, 'avg_cost_pkr': 90.0},
        {'ticker': 'LUCK', 'lots': 100, 'avg_cost_pkr': 600.0},
        {'ticker': 'KEL', 'lots': 2000, 'avg_cost_pkr': 5.0},
      ]);
      // The demo equities have no ticker.
      final reasons = {for (final (h, why) in a.notAnalysed) h.id: why};
      expect(reasons.values.where((r) => r == 'not analysed (no ticker)'), isNotEmpty);
      expect(reasons['h-half'], contains('not a whole number'));
      expect(reasons['h-sys-1'], contains('more than one holding'));
      expect(a.otherCount, greaterThan(0));
      expect(a.matches(a.request), isTrue);
      expect(a.matches(a.request.sublist(1)), isFalse);
    });

    test('the demo account alone sends nothing: none of its stocks has a ticker', () {
      final a = AppState().advisorHoldings;
      expect(a.sent, isEmpty);
      expect(a.notAnalysed, isNotEmpty);
      expect(a.notAnalysed.every((x) => x.$2 == 'not analysed (no ticker)'), isTrue);
    });
  });

  group('Q2 stock advice', () {
    StockAdviceRequest request(AppState s, {RiskProfile risk = RiskProfile.balanced}) => StockAdviceRequest(
          ticker: 'OGDC',
          risk: risk,
          goal: 'balanced',
          horizon: InvestHorizon.oneToThree,
          holdings: s.advisorHoldings.request,
          newCashPkr: 100000,
        );

    test('shows the code answer, then follows the job to the final answer', () async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_running'), recordedStock('stock_finished_down')];
      final s = await _withStocks(api);
      final seen = <String>[];
      s.addListener(() => seen.add('${s.stockAdviceStatus.name}:${s.stockAdvice?.stage}'));
      await s.requestStockAdvice(request(s));
      expect(api.stockRequests.single.ticker, 'OGDC');
      expect(seen, contains('running:code'));
      expect(api.stockJobChecks, ['cb93118caeb14515a4e5aac58fa3e1a8', 'cb93118caeb14515a4e5aac58fa3e1a8']);
      expect(s.stockAdviceStatus, AdviceStatus.done);
      expect(s.stockAdviceFinished, isTrue);
      expect(s.stockAdvice!.isFinal, isTrue);
      expect(s.stockAdvice!.plan.recommended, 'opt-exit_split');
      expect(s.stockAdviceUpdatedAt, _clock);
    });

    test('a request with a problem is not sent', () async {
      final api = FakeMizanApi();
      final s = _state(api);
      await s.requestStockAdvice(const StockAdviceRequest(
          ticker: 'OGDC', risk: RiskProfile.balanced, goal: 'growth', horizon: InvestHorizon.oneToThree));
      expect(api.stockRequests, isEmpty);
      expect(s.stockAdviceStatus, AdviceStatus.failed);
      expect(s.stockAdviceFailure!.title, 'Request not sent');
    });

    test('a refused request shows the backend\'s reason', () async {
      final api = FakeMizanApi()
        ..stockFailure = MizanApiFailure.fromAdviceStatus(422, 'repeated: OGDC', route: AdviceRoute.stock);
      final s = await _withStocks(api);
      await s.requestStockAdvice(request(s));
      expect(s.stockAdviceStatus, AdviceStatus.failed);
      expect(s.stockAdviceFailure!.detail, 'repeated: OGDC');
      expect(s.stockAdvice, isNull);
    });

    test('a failed job (model quota) is finished with its advice kept', () async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_failed')];
      final s = await _withStocks(api);
      await s.requestStockAdvice(request(s));
      expect(s.stockAdviceStatus, AdviceStatus.done);
      expect(s.stockAdviceJob!.isFailed, isTrue);
      expect(s.stockAdviceJob!.errorKind, 'quota_exhausted');
      expect(s.stockAdvice!.plan.recommended, 'opt-trim_to_cap');
    });

    test('a job the service lost stops with a readable failure, keeping the code answer', () async {
      final api = FakeMizanApi()
        ..stockJobReplies = [MizanApiFailure.fromAdviceStatus(404, "no advice job 'x'", job: true, route: AdviceRoute.stock)];
      final s = await _withStocks(api);
      await s.requestStockAdvice(request(s));
      expect(s.stockAdviceStatus, AdviceStatus.failed);
      expect(s.stockAdviceFailure!.kind, MizanFailureKind.adviceJobMissing);
      expect(s.stockAdvice!.stage, 'code');
    });

    test('Stop keeps the code answer; Check again follows the same job', () async {
      final api = FakeMizanApi()..stockJobReplies = [recordedStock('stock_running')];
      final s = AppState(
        repository: DemoRepository(),
        agentApi: api,
        starterPollInterval: const Duration(milliseconds: 1),
        clock: () => _clock,
      );
      for (final h in _recordedStocks) {
        await s.addManualHolding(h);
      }
      final pending = s.requestStockAdvice(request(s));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      s.stopStockAdvice();
      await pending;
      expect(s.stockAdviceStatus, AdviceStatus.failed);
      expect(s.stockAdviceFailure!.kind, MizanFailureKind.cancelled);
      expect(s.stockAdvice!.stage, 'code');
      api.stockJobReplies = [recordedStock('stock_finished_down')];
      api.stockJobChecks.clear();
      await s.resumeStockAdvice();
      expect(s.stockAdviceStatus, AdviceStatus.done);
      expect(s.stockAdvice!.isFinal, isTrue);
    });

    test('demo mode sends nothing and says no backend is configured', () async {
      final s = AppState();
      await s.requestStockAdvice(const StockAdviceRequest(
          ticker: 'OGDC', risk: RiskProfile.balanced, goal: 'growth', horizon: InvestHorizon.oneToThree, newCashPkr: 10));
      expect(s.stockAdviceFailure!.kind, MizanFailureKind.notConfigured);
    });

    test('Clear forgets the answer', () async {
      final api = FakeMizanApi();
      final s = await _withStocks(api);
      await s.requestStockAdvice(request(s));
      s.clearStockAdvice();
      expect(s.stockAdviceStatus, AdviceStatus.idle);
      expect(s.stockAdviceReply, isNull);
    });
  });

  group('make this my default', () {
    test('saves the risk level on the profile', () async {
      final repo = DemoRepository();
      final s = AppState(repository: repo);
      expect(await s.setDefaultRisk(RiskProfile.growth), isTrue);
      expect(s.riskProfile, RiskProfile.growth);
      expect((await repo.loadProfile()).riskProfile, RiskProfile.growth);
    });

    test('a failed save puts the previous level back and says so', () async {
      final s = AppState(repository: _FailingProfile());
      final before = s.riskProfile;
      expect(await s.setDefaultRisk(RiskProfile.conservative), isFalse);
      expect(s.riskProfile, before);
      expect(s.saveError, contains('Could not save your risk profile'));
    });
  });

  group('Q3 portfolio review', () {
    test('missing answers come back as the backend\'s questions; answering sends the review', () async {
      final api = FakeMizanApi()..onPortfolio = (r) async => r.riskLevel == null
          ? recordedPortfolio('portfolio_needs_intake')
          : recordedPortfolio('portfolio_started');
      final s = await _withStocks(api);
      await s.requestPortfolioReview(_review(s, risk: null, goal: null));
      expect(s.portfolioReviewStatus, AdviceStatus.done);
      expect(s.portfolioIntake!.map((q) => q.field), ['risk_level', 'goal']);
      expect(api.portfolioJobChecks, isEmpty);
      await s.requestPortfolioReview(s.portfolioReviewRequest!.withAnswers({'risk_level': 'Growth', 'goal': 'income'}));
      expect(api.portfolioRequests.last.riskLevel, 'Growth');
      expect(api.portfolioRequests.last.goal, 'income');
      expect(s.portfolioIntake, isNull);
      expect(s.portfolioReview!.isFinal, isTrue);
    });

    test('follows the review to the end; nothing is left to check', () async {
      final api = FakeMizanApi()
        ..portfolioJobReplies = [recordedPortfolio('portfolio_running'), recordedPortfolio('portfolio_finished')];
      final s = await _withStocks(api);
      await s.requestPortfolioReview(_review(s));
      expect(api.portfolioRequests.single.holdings, hasLength(4));
      expect(api.portfolioJobChecks, hasLength(2));
      expect(s.portfolioReviewFinished, isTrue);
      expect(s.portfolioReview!.plan.recommended, 'cand-minimal');
      expect(s.canCheckMoreTrades, isFalse);
    });

    test('"Check these too" runs a check job on the finished review and follows it', () async {
      final api = FakeMizanApi()
        ..portfolioJobReplies = [recordedPortfolio('portfolio_not_fully_checked')];
      final s = await _withStocks(api);
      await s.requestPortfolioReview(_review(s));
      expect(s.portfolioReview!.notYetChecked, ['UBL', 'EFERT']);
      expect(s.canCheckMoreTrades, isTrue);
      api
        ..portfolioJobChecks.clear()
        ..portfolioJobReplies = [recordedPortfolio('portfolio_check_finished')];
      await s.checkMoreTrades();
      expect(api.checkCalls, ['af0fba67e6df49a0b277186cd5bbdf2d']);
      expect(api.portfolioJobChecks, ['806bd98dfd8c42d18b58e9aeba4e1a9e']);
      expect(s.portfolioReview!.notYetChecked, isEmpty);
      expect(s.portfolioReview!.checks, 1);
      expect(s.canCheckMoreTrades, isFalse);
      // The holdings that were sent stay the request.
      expect(s.portfolioReviewRequest!.holdings, hasLength(4));
    });

    test('a refused check is shown and the review stays', () async {
      final api = FakeMizanApi()
        ..portfolioJobReplies = [recordedPortfolio('portfolio_not_fully_checked')]
        ..checkReply = MizanApiFailure.fromAdviceStatus(409, 'nothing left to check', route: AdviceRoute.check);
      final s = await _withStocks(api);
      await s.requestPortfolioReview(_review(s));
      await s.checkMoreTrades();
      expect(s.portfolioReviewFailure!.title, 'Nothing to check now');
      expect(s.portfolioReview!.notYetChecked, ['UBL', 'EFERT']);
    });
  });

  group('apply a review (D26, D27)', () {
    test('only the recommended portfolio of a finished review, on unchanged holdings', () async {
      final api = FakeMizanApi()..portfolioJobReplies = [recordedPortfolio('portfolio_running')];
      final s = AppState(
        repository: DemoRepository(),
        agentApi: api,
        starterPollInterval: const Duration(milliseconds: 1),
        clock: () => _clock,
      );
      for (final h in _recordedStocks) {
        await s.addManualHolding(h);
      }
      final started = s.requestPortfolioReview(_review(s));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      s.stopPortfolioReview();
      await started;
      // The code answer, before the job finished.
      expect(s.portfolioApplyProblem(s.portfolioReview!.plan.recommendedCandidate!), contains('Wait for the checks'));
      api.portfolioJobReplies = [recordedPortfolio('portfolio_finished')];
      await s.resumePortfolioReview();
      final plan = s.portfolioReview!.plan;
      expect(s.portfolioApplyProblem(plan.candidates[1]), contains('Only the recommended'));
      expect(s.portfolioApplyProblem(plan.recommendedCandidate!), isNull);
      await s.addManualHolding(_equity('PSO', 10, 1000));
      expect(s.portfolioApplyProblem(plan.recommendedCandidate!), contains('Your stocks changed'));
    });

    test('a sale lowers the shares and re-values them at the dated close, with an activity entry and the proposal', () async {
      final api = FakeMizanApi()..portfolioJobReplies = [recordedPortfolio('portfolio_finished')];
      final repo = DemoRepository();
      final s = await _withStocks(api, repository: repo);
      await s.requestPortfolioReview(_review(s));
      final minimal = s.portfolioReview!.plan.recommendedCandidate!;
      expect(await s.applyPortfolioCandidate(minimal), isTrue);
      final kel = s.holdings.firstWhere((h) => h.ticker == 'KEL');
      expect(kel.quantity, 1401);
      expect(kel.unitPrice, 350.19);
      expect(kel.value, 490616.19);
      expect(kel.invested, 7005); // 10,000 x 1401 / 2000
      expect(kel.lastPriced, DateTime(2026, 12, 8));
      expect(kel.valuationSource, ValuationSource.market);
      expect(kel.notes, startsWith('Bought through my broker.'));
      expect(kel.notes, contains('Sold 599 share(s) of KEL at PKR 350.19, the close of 2026-12-08 from mizan:advisor price items'));
      expect(kel.notes, contains('Not traded yet'));
      expect(kel.tags, contains('Portfolio review'));
      expect((await repo.loadHoldings()).firstWhere((h) => h.id == kel.id).quantity, 1401);
      expect(s.activity.first, contains('sold 599 share(s) of KEL at PKR 350.19 (close of 2026-12-08)'));
      expect(s.appliedPortfolioCandidate, isNotNull);
      expect(s.portfolioApplyProblem(minimal), contains('already applied'));
      expect(s.saveError, isNull);
    });

    test('buys add new equities with their ticker, dated price and fees; sales and buys together', () async {
      final api = FakeMizanApi()
        ..onPortfolio = ((_) async => recordedPortfolio('portfolio_check_started'))
        ..portfolioJobReplies = [recordedPortfolio('portfolio_check_finished')];
      final s = await _withStocks(api);
      await s.requestPortfolioReview(_review(s));
      final balanced = s.portfolioReview!.plan.recommendedCandidate!;
      expect(balanced.kind, 'balanced');
      final before = s.holdings.length;
      expect(await s.applyPortfolioCandidate(balanced), isTrue);
      expect(s.holdings.length, before + 2);
      final ppl = s.holdings.firstWhere((h) => h.ticker == 'PPL');
      expect(ppl.quantity, 532);
      expect(ppl.unitPrice, 922.27);
      expect(ppl.value, 490647.64);
      expect(ppl.invested, greaterThan(ppl.value));
      expect(ppl.lastPriced, DateTime(2026, 12, 7));
      expect(ppl.assetClass, AssetClass.equity);
      expect(ppl.notes, contains('Bought 532 share(s) of PPL'));
      expect(s.holdings.firstWhere((h) => h.ticker == 'KEL').quantity, 1404);
      expect(s.activity.take(3).join('\n'), allOf(contains('KEL'), contains('PPL'), contains('UBL')));
    });

    test('a failed write puts every holding back and says so', () async {
      final api = FakeMizanApi()..portfolioJobReplies = [recordedPortfolio('portfolio_finished')];
      final repo = _FailingUpdates();
      final s = await _withStocks(api, repository: repo);
      await s.requestPortfolioReview(_review(s));
      final before = [for (final h in s.holdings) '${h.id}:${h.quantity}:${h.value}'];
      final activity = s.activity.length;
      repo.fail = true;
      expect(await s.applyPortfolioCandidate(s.portfolioReview!.plan.recommendedCandidate!), isFalse);
      expect([for (final h in s.holdings) '${h.id}:${h.quantity}:${h.value}'], before);
      expect(s.activity.length, activity);
      expect(s.saveError, contains('Could not apply the portfolio. The change was undone.'));
      expect(s.appliedPortfolioCandidate, isNull);
    });

    test('when the new stocks cannot be added, the sales already saved are put back', () async {
      final api = FakeMizanApi()
        ..onPortfolio = ((_) async => recordedPortfolio('portfolio_check_started'))
        ..portfolioJobReplies = [recordedPortfolio('portfolio_check_finished')];
      final repo = _FailingInserts();
      final s = await _withStocks(api, repository: repo);
      await s.requestPortfolioReview(_review(s));
      repo.fail = true;
      expect(await s.applyPortfolioCandidate(s.portfolioReview!.plan.recommendedCandidate!), isFalse);
      expect(repo.updated, ['KEL:1404.0', 'KEL:2000.0']);
      expect((await repo.loadHoldings()).firstWhere((h) => h.ticker == 'KEL').quantity, 2000);
      expect(s.holdings.where((h) => h.ticker == 'PPL'), isEmpty);
      expect(s.holdings.firstWhere((h) => h.ticker == 'KEL').quantity, 2000);
      expect(s.saveError, contains('The change was undone'));
    });
  });
}
