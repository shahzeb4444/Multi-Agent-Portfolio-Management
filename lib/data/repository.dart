import '../models/advisor.dart' show SavedProposal;
import '../models/model_backend.dart';
import '../models/models.dart';
import '../models/profile.dart';
import 'demo_data.dart';

/// A repository failure with a message that can be shown to the user as it
/// is. [code] keeps the underlying error code (for example a Postgres
/// SQLSTATE) for tests and logs.
class RepositoryException implements Exception {
  const RepositoryException(this.message, {this.code});

  final String message;
  final String? code;

  /// The server no longer accepts the session (expired, revoked, or signed
  /// out elsewhere): the user has to sign in again.
  bool get isSessionExpired => code == sessionExpiredCode || code == 'signed_out';

  static const String sessionExpiredCode = 'session_expired';

  /// A call that got no answer in time ([SupabaseRepository]'s timeout).
  static const String timeoutCode = 'timeout';

  @override
  String toString() => message;
}

/// Where `AppState` loads from and saves to. Pages never talk to this
/// directly (CLAUDE.md rule 4): they read `AppState`, and `AppState` calls the
/// repository.
///
/// Every write returns a Future so a networked implementation can fail; the
/// caller is expected to roll back its optimistic change when it does.
/// Implementations throw [RepositoryException] with a readable message.
abstract class PortfolioRepository {
  Future<UserProfile> loadProfile();

  /// Saves the settings in [profile]. The rates are not part of this write.
  Future<void> saveProfile(UserProfile profile);

  /// Saves only "My rates" from [profile] (D10): the four rates and
  /// `ratesUpdatedAt`. Settings are not part of this write.
  Future<void> saveRates(UserProfile profile);

  /// Saves only the investor answers (D18): goal, horizon, amount to invest,
  /// monthly top-up and experience. Settings and rates are not part of it.
  Future<void> saveInvestor(InvestorProfile investor);

  Future<List<Holding>> loadHoldings();

  /// Inserts the holding, or replaces the one with the same id.
  Future<void> saveHolding(Holding holding);

  /// Inserts a new holding and returns it as stored. The stored id may differ
  /// from [holding]'s (a database assigns its own), so use the returned one.
  Future<Holding> addHolding(Holding holding);

  /// Inserts several holdings in one go, all or none (one statement in
  /// Supabase), and returns them as stored, in the same order. Used for an
  /// accepted starter portfolio and the PSX demo stocks (D19, D21).
  Future<List<Holding>> addHoldings(List<Holding> holdings);

  /// Replaces the stored holding with the same id and returns it as stored.
  /// Throws if there is no such holding.
  Future<Holding> updateHolding(Holding holding);

  /// Throws if there is no holding with [id].
  Future<void> deleteHolding(String id);

  Future<List<Liability>> loadLiabilities();

  /// Inserts the liability, or replaces the one with the same id.
  Future<void> saveLiability(Liability liability);
  Future<Liability> addLiability(Liability liability);
  Future<Liability> updateLiability(Liability liability);
  Future<void> deleteLiability(String id);

  Future<List<Goal>> loadGoals();

  /// Inserts the goal, or replaces the one with the same id.
  Future<void> saveGoal(Goal goal);
  Future<Goal> addGoal(Goal goal);
  Future<Goal> updateGoal(Goal goal);
  Future<void> deleteGoal(String id);

  Future<List<Committee>> loadCommittees();

  /// Inserts the committee, or replaces the one with the same id.
  Future<void> saveCommittee(Committee committee);
  Future<Committee> addCommittee(Committee committee);
  Future<Committee> updateCommittee(Committee committee);
  Future<void> deleteCommittee(String id);

  /// Newest first.
  Future<List<ActivityEntry>> loadActivity();

  /// Append-only: entries are never edited or deleted.
  Future<void> addActivity(ActivityEntry entry);

  /// Copies the demo portfolio into the account when it has no holdings yet.
  /// Returns whether anything was added (false when holdings already exist).
  Future<bool> seedDemoPortfolio();

  /// Daily net-worth readings (D11), oldest first.
  Future<List<NetWorthSnapshot>> loadSnapshots();

  /// Stores the totals for the calendar day of [today], replacing that day's
  /// earlier reading if there is one, and returns the stored snapshot.
  Future<NetWorthSnapshot> saveTodaySnapshot(
    double totalAssets,
    double totalLiabilities,
    double netWorth, {
    required DateTime today,
  });

  /// The user's model backend for debates (Local, Claude or Codex; D15).
  Future<ModelBackend> loadModelBackend();
  Future<void> saveModelBackend(ModelBackend backend);

  /// The user's saved debates, newest first (D15).
  Future<List<SavedDebate>> loadDebates();

  /// Stores [debate] and returns it with its id and time.
  Future<SavedDebate> saveDebate(SavedDebate debate);
  Future<void> deleteDebate(String id);

  /// Stores an accepted starter portfolio (`portfolio_proposals`, D20) and
  /// returns it with its id and time.
  Future<SavedProposal> saveProposal(SavedProposal proposal);
}

/// Everything `AppState` loads in one go.
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.profile,
    required this.holdings,
    required this.liabilities,
    required this.goals,
    required this.committees,
    required this.activity,
  });

  final UserProfile profile;
  final List<Holding> holdings;
  final List<Liability> liabilities;
  final List<Goal> goals;
  final List<Committee> committees;

  /// Newest first.
  final List<ActivityEntry> activity;
}

/// The demo dataset held in memory. Lists are copied from `demo_data.dart`, so
/// writes here never touch the global demo lists. Nothing survives a restart,
/// which is the point of demo mode.
///
/// The add and update methods go through the save methods, so a test that
/// overrides a save method to fail also makes add and update fail.
class DemoRepository implements PortfolioRepository {
  DemoRepository() {
    resetPortfolio();
  }

  /// The demo persona's settings. Risk profile starts unset so onboarding runs.
  static const UserProfile demoProfile = UserProfile(isFiler: Persona.isFiler);

  UserProfile _profile = demoProfile;
  late List<Holding> _holdings;
  late List<Liability> _liabilities;
  late List<Goal> _goals;
  late List<Committee> _committees;
  late List<ActivityEntry> _activity;
  List<NetWorthSnapshot> _snapshots = [];

  /// Read synchronously, so `AppState()` has data on its first frame and the
  /// existing tests can use it without awaiting a load.
  PortfolioSnapshot get snapshot => PortfolioSnapshot(
        profile: _profile,
        holdings: List.of(_holdings),
        liabilities: List.of(_liabilities),
        goals: List.of(_goals),
        committees: List.of(_committees),
        activity: List.of(_activity),
      );

  /// Puts holdings, liabilities, goals and committees back to the demo
  /// dataset and clears the activity log. Settings are kept.
  void resetPortfolio() {
    _holdings = List.of(demoHoldings);
    _liabilities = List.of(demoLiabilities);
    _goals = List.of(demoGoals);
    _committees = [demoCommittee];
    _activity = [];
  }

  @override
  Future<UserProfile> loadProfile() async => _profile;

  @override
  Future<void> saveProfile(UserProfile profile) async => _profile = profile
      .withRates(
        goldPerTola: _profile.goldPerTola,
        silverPerTola: _profile.silverPerTola,
        usdPkr: _profile.usdPkr,
        policyRate: _profile.policyRate,
        ratesUpdatedAt: _profile.ratesUpdatedAt,
      )
      .withInvestor(_profile.investor);

  @override
  Future<void> saveRates(UserProfile profile) async => _profile = _profile.withRates(
        goldPerTola: profile.goldPerTola,
        silverPerTola: profile.silverPerTola,
        usdPkr: profile.usdPkr,
        policyRate: profile.policyRate,
        ratesUpdatedAt: profile.ratesUpdatedAt,
      );

  @override
  Future<void> saveInvestor(InvestorProfile investor) async => _profile = _profile.withInvestor(investor);

  // --- holdings -------------------------------------------------------------

  @override
  Future<List<Holding>> loadHoldings() async => List.of(_holdings);

  @override
  Future<void> saveHolding(Holding holding) async =>
      _holdings = _upsert(_holdings, holding, (h) => h.id == holding.id);

  @override
  Future<Holding> addHolding(Holding holding) async {
    await saveHolding(holding);
    return holding;
  }

  /// Through [saveHolding], so a test that makes it fail fails this too; on
  /// a failure the holdings added so far are taken out again (all or none).
  @override
  Future<List<Holding>> addHoldings(List<Holding> holdings) async {
    final before = _holdings;
    try {
      for (final h in holdings) {
        await saveHolding(h);
      }
    } catch (_) {
      _holdings = before;
      rethrow;
    }
    return List.of(holdings);
  }

  @override
  Future<Holding> updateHolding(Holding holding) async {
    _requireId(_holdings.any((h) => h.id == holding.id), 'holding');
    await saveHolding(holding);
    return holding;
  }

  @override
  Future<void> deleteHolding(String id) async {
    _requireId(_holdings.any((h) => h.id == id), 'holding');
    _holdings = [for (final h in _holdings) if (h.id != id) h];
  }

  // --- liabilities ----------------------------------------------------------

  @override
  Future<List<Liability>> loadLiabilities() async => List.of(_liabilities);

  @override
  Future<void> saveLiability(Liability liability) async =>
      _liabilities = _upsert(_liabilities, liability, (l) => l.id == liability.id);

  @override
  Future<Liability> addLiability(Liability liability) async {
    await saveLiability(liability);
    return liability;
  }

  @override
  Future<Liability> updateLiability(Liability liability) async {
    _requireId(_liabilities.any((l) => l.id == liability.id), 'liability');
    await saveLiability(liability);
    return liability;
  }

  @override
  Future<void> deleteLiability(String id) async {
    _requireId(_liabilities.any((l) => l.id == id), 'liability');
    _liabilities = [for (final l in _liabilities) if (l.id != id) l];
  }

  // --- goals ----------------------------------------------------------------

  @override
  Future<List<Goal>> loadGoals() async => List.of(_goals);

  @override
  Future<void> saveGoal(Goal goal) async => _goals = _upsert(_goals, goal, (g) => g.id == goal.id);

  @override
  Future<Goal> addGoal(Goal goal) async {
    await saveGoal(goal);
    return goal;
  }

  @override
  Future<Goal> updateGoal(Goal goal) async {
    _requireId(_goals.any((g) => g.id == goal.id), 'goal');
    await saveGoal(goal);
    return goal;
  }

  @override
  Future<void> deleteGoal(String id) async {
    _requireId(_goals.any((g) => g.id == id), 'goal');
    _goals = [for (final g in _goals) if (g.id != id) g];
  }

  // --- committees -----------------------------------------------------------

  @override
  Future<List<Committee>> loadCommittees() async => List.of(_committees);

  @override
  Future<void> saveCommittee(Committee committee) async =>
      _committees = _upsert(_committees, committee, (c) => c.id == committee.id);

  @override
  Future<Committee> addCommittee(Committee committee) async {
    await saveCommittee(committee);
    return committee;
  }

  @override
  Future<Committee> updateCommittee(Committee committee) async {
    _requireId(_committees.any((c) => c.id == committee.id), 'committee');
    await saveCommittee(committee);
    return committee;
  }

  @override
  Future<void> deleteCommittee(String id) async {
    _requireId(_committees.any((c) => c.id == id), 'committee');
    _committees = [for (final c in _committees) if (c.id != id) c];
  }

  // --- activity and seed ----------------------------------------------------

  @override
  Future<List<ActivityEntry>> loadActivity() async => List.of(_activity);

  @override
  Future<void> addActivity(ActivityEntry entry) async => _activity = [entry, ..._activity];

  /// Mirrors `seed_demo_portfolio()`: only when there are no holdings, adds
  /// the demo holdings, liabilities, goals and committee next to whatever is
  /// there, plus one activity entry.
  @override
  Future<bool> seedDemoPortfolio() async {
    if (_holdings.isNotEmpty) return false;
    _holdings = List.of(demoHoldings);
    _liabilities = [..._liabilities, ...demoLiabilities];
    _goals = [..._goals, ...demoGoals];
    _committees = [..._committees, demoCommittee];
    await addActivity(ActivityEntry(message: 'Loaded the demo portfolio', createdAt: DateTime.now()));
    return true;
  }

  // --- net-worth snapshots (in memory) ----------------------------------------

  @override
  Future<List<NetWorthSnapshot>> loadSnapshots() async => List.of(_snapshots);

  @override
  Future<NetWorthSnapshot> saveTodaySnapshot(
    double totalAssets,
    double totalLiabilities,
    double netWorth, {
    required DateTime today,
  }) async {
    final s = NetWorthSnapshot(
      date: DateTime(today.year, today.month, today.day),
      totalAssets: totalAssets,
      totalLiabilities: totalLiabilities,
      netWorth: netWorth,
    );
    _snapshots = [for (final x in _snapshots) if (x.date != s.date) x, s]
      ..sort((a, b) => a.date.compareTo(b.date));
    return s;
  }

  // --- model backend and saved debates (in memory) -----------------------------

  ModelBackend _backend = ModelBackend.local;
  List<SavedDebate> _debates = [];
  int _debateIds = 0;

  @override
  Future<ModelBackend> loadModelBackend() async => _backend;

  @override
  Future<void> saveModelBackend(ModelBackend backend) async => _backend = backend;

  @override
  Future<List<SavedDebate>> loadDebates() async => List.of(_debates);

  @override
  Future<SavedDebate> saveDebate(SavedDebate debate) async {
    final saved = SavedDebate(
      id: 'debate-${++_debateIds}',
      runId: debate.runId,
      ticker: debate.ticker,
      asOf: debate.asOf,
      horizonDays: debate.horizonDays,
      level: debate.level,
      backend: debate.backend,
      provider: debate.provider,
      model: debate.model,
      plainDirection: debate.plainDirection,
      finalDirection: debate.finalDirection,
      finalConfidence: debate.finalConfidence,
      abstained: debate.abstained,
      faithComposite: debate.faithComposite,
      payload: debate.payload,
      createdAt: DateTime.now(),
    );
    _debates = [saved, for (final d in _debates) if (d.runId != saved.runId) d];
    return saved;
  }

  @override
  Future<void> deleteDebate(String id) async {
    final before = _debates.length;
    _debates = [for (final d in _debates) if (d.id != id) d];
    _requireId(_debates.length < before, 'debate');
  }

  // --- accepted proposals (in memory) -------------------------------------------

  List<SavedProposal> _proposals = [];
  int _proposalIds = 0;

  /// What [saveProposal] stored, newest first (for tests).
  List<SavedProposal> get proposals => List.unmodifiable(_proposals);

  @override
  Future<SavedProposal> saveProposal(SavedProposal proposal) async {
    final saved = SavedProposal(
      id: 'proposal-${++_proposalIds}',
      request: proposal.request,
      reply: proposal.reply,
      accepted: proposal.accepted,
      acceptedAt: proposal.acceptedAt,
      createdAt: DateTime.now(),
    );
    _proposals = [saved, ..._proposals];
    return saved;
  }

  static void _requireId(bool found, String what) {
    if (!found) {
      throw RepositoryException('This $what no longer exists. Reload and try again.',
          code: 'not_found');
    }
  }

  static List<T> _upsert<T>(List<T> list, T item, bool Function(T) sameId) {
    final i = list.indexWhere(sameId);
    if (i == -1) return [...list, item];
    return [...list]..[i] = item;
  }
}
