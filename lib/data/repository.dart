import '../models/models.dart';
import '../models/profile.dart';
import 'demo_data.dart';

/// Where `AppState` loads from and saves to. Pages never talk to this
/// directly (CLAUDE.md rule 4): they read `AppState`, and `AppState` calls the
/// repository.
///
/// Every write returns a Future so a networked implementation can fail; the
/// caller is expected to roll back its optimistic change when it does.
abstract class PortfolioRepository {
  Future<UserProfile> loadProfile();
  Future<void> saveProfile(UserProfile profile);

  Future<List<Holding>> loadHoldings();

  /// Inserts the holding, or replaces the one with the same id.
  Future<void> saveHolding(Holding holding);

  Future<List<Liability>> loadLiabilities();

  /// Inserts the liability, or replaces the one with the same id.
  Future<void> saveLiability(Liability liability);

  Future<List<Goal>> loadGoals();

  /// Inserts the goal, or replaces the one with the same id.
  Future<void> saveGoal(Goal goal);

  Future<List<Committee>> loadCommittees();

  /// Inserts the committee, or replaces the one with the same id.
  Future<void> saveCommittee(Committee committee);

  /// Newest first.
  Future<List<ActivityEntry>> loadActivity();

  /// Append-only: entries are never edited or deleted.
  Future<void> addActivity(ActivityEntry entry);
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
  Future<void> saveProfile(UserProfile profile) async => _profile = profile;

  @override
  Future<List<Holding>> loadHoldings() async => List.of(_holdings);

  @override
  Future<void> saveHolding(Holding holding) async =>
      _holdings = _upsert(_holdings, holding, (h) => h.id == holding.id);

  @override
  Future<List<Liability>> loadLiabilities() async => List.of(_liabilities);

  @override
  Future<void> saveLiability(Liability liability) async =>
      _liabilities = _upsert(_liabilities, liability, (l) => l.id == liability.id);

  @override
  Future<List<Goal>> loadGoals() async => List.of(_goals);

  @override
  Future<void> saveGoal(Goal goal) async => _goals = _upsert(_goals, goal, (g) => g.id == goal.id);

  @override
  Future<List<Committee>> loadCommittees() async => List.of(_committees);

  @override
  Future<void> saveCommittee(Committee committee) async =>
      _committees = _upsert(_committees, committee, (c) => c.id == committee.id);

  @override
  Future<List<ActivityEntry>> loadActivity() async => List.of(_activity);

  @override
  Future<void> addActivity(ActivityEntry entry) async => _activity = [entry, ..._activity];

  static List<T> _upsert<T>(List<T> list, T item, bool Function(T) sameId) {
    final i = list.indexWhere(sameId);
    if (i == -1) return [...list, item];
    return [...list]..[i] = item;
  }
}
