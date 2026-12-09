import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/demo_data.dart';
import '../data/repository.dart';
import '../data/validation.dart';
import '../models/models.dart';
import '../models/profile.dart';
import '../services/mizan_api.dart';
import '../theme/formatters.dart';
import 'effective_rates.dart';

export 'effective_rates.dart';
// Pages read the live agent state through AppState, never the client.
export '../models/advisor.dart';
export '../models/ask.dart';
export '../services/mizan_api.dart' show BackendHealth, MizanApiFailure, MizanFailureKind;
export '../models/debate.dart';
export '../models/model_backend.dart';
export '../models/search.dart';

// The settings enums moved to models/profile.dart; re-exported so every file
// that imports this one keeps compiling.
export '../models/profile.dart';

/// Whether the data behind [AppState] has arrived.
enum LoadState { loading, ready, error }

/// Where the market-data search is (D16). [redirected] means the question
/// reads as an analysis, so nothing was looked up.
enum SearchStatus { idle, running, done, redirected, failed }

/// Where the live agent question is (plan step 9).
enum AskStatus { idle, running, answered, failed }

/// Where the live debate is (`POST /debate`).
enum DebateStatus { idle, running, done, failed }

/// Where a backend lookup (`/tickers`, `/health`) is.
enum LookupState { idle, loading, ready, error }

/// Where the starter-portfolio request is (plan F1). [running]: the request
/// is out or its job is being followed. [done]: the job finished (done, or
/// failed with its advice kept). [failed]: a call failed or following was
/// stopped; any advice received so far is still kept.
enum StarterStatus { idle, running, done, failed }

class AppState extends ChangeNotifier {
  /// [repository] defaults to [DemoRepository], so `AppState()` behaves as it
  /// always has (D9). The demo repository is in memory, so its data is copied
  /// in synchronously and the state starts [LoadState.ready]; any other
  /// repository starts [LoadState.loading] until [load] completes.
  ///
  /// [clock] is the real time outside demo mode (see [today]); tests pass a
  /// fixed one.
  ///
  /// [agentApi] defaults to [DemoMizanApi] the same way: no backend, nothing
  /// sent, the Agents page keeps its pre-run sessions (D13).
  ///
  /// [starterPollInterval] is how often a starter job is checked; tests pass
  /// a short one.
  AppState({
    PortfolioRepository? repository,
    DateTime Function()? clock,
    MizanApi? agentApi,
    this.starterPollInterval = const Duration(seconds: 2),
  })  : _repository = repository ?? DemoRepository(),
        _clock = clock ?? DateTime.now,
        _agentApi = agentApi ?? const DemoMizanApi() {
    final repo = _repository;
    if (repo is DemoRepository) {
      _apply(repo.snapshot);
      _loadState = LoadState.ready;
      // The Inbox's detected messages are demo content (D2). On saved data
      // they would act on holdings the user never had, so there are none.
      _signals = List.of(demoSignals);
    }
  }

  final PortfolioRepository _repository;
  final DateTime Function() _clock;
  final MizanApi _agentApi;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _starterRun++;
    final cancel = _askCancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    _askCancel = null;
    final debateCancel = _debateCancel;
    if (debateCancel != null && !debateCancel.isCompleted) debateCancel.complete();
    _debateCancel = null;
    final lookupCancel = _lookupCancel;
    if (lookupCancel != null && !lookupCancel.isCompleted) lookupCancel.complete();
    _lookupCancel = null;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  List<Holding> _holdings = [];
  List<Liability> _liabilities = [];
  List<Goal> _goals = [];
  List<Committee> _committees = [];
  List<Signal> _signals = [];
  UserProfile _profile = const UserProfile();

  /// Newest first.
  List<ActivityEntry> _activity = [];

  /// Oldest first. Loaded and written outside demo mode only (D11).
  List<NetWorthSnapshot> _snapshots = [];
  String? _snapshotsError;

  bool _autoLogPromptPending = false;
  bool _authenticated = false;

  LoadState _loadState = LoadState.loading;
  String? _loadError;
  String? _saveError;
  Future<void>? _inFlightLoad;

  List<Holding> get holdings => List.unmodifiable(_holdings);
  List<Signal> get signals => List.unmodifiable(_signals);
  List<Liability> get liabilities => List.unmodifiable(_liabilities);
  List<Goal> get goals => List.unmodifiable(_goals);
  List<Committee> get committees => List.unmodifiable(_committees);

  ExplanationMode get explanationMode => _profile.explanationMode;
  CaptureMode get captureMode => _profile.captureMode;
  NisabBasis get nisabBasis => _profile.nisabBasis;
  bool get islamicOnly => _profile.islamicOnly;
  bool get isFiler => _profile.isFiler;

  /// Activity messages, newest first.
  List<String> get activity => List.unmodifiable(_activity.map((e) => e.message));
  List<ActivityEntry> get activityEntries => List.unmodifiable(_activity);

  /// The rates every page uses: the user's own from "My rates" where set,
  /// otherwise the sample in `Rates`, each flagged (D10). Demo mode has no
  /// user rates, so it uses the samples exactly as before.
  EffectiveRates get effectiveRates => EffectiveRates.of(_profile);

  /// Daily net-worth readings, oldest first (D11). Always empty in demo
  /// mode, which draws the demo series instead.
  List<NetWorthSnapshot> get netWorthHistory => List.unmodifiable(_snapshots);

  /// Why the history could not be loaded, or null. The rest of the app
  /// still loads when only this fails.
  String? get netWorthHistoryError => _snapshotsError;

  /// Null until onboarding (or a retake) has run at least once.
  RiskProfile? get riskProfile => _profile.riskProfile;
  ViewDensity get viewDensity => _profile.viewDensity;

  /// True when running on the in-memory demo data. Demo-only controls such as
  /// "Reset the demo" are hidden otherwise (D8).
  bool get isDemoMode => _repository is DemoRepository;

  /// "Now" for everything measured against the present: staleness, the zakat
  /// countdown, goal projections, the date in the heading, revalue and form
  /// defaults. Demo mode keeps the fixed date the demo data is written
  /// around; saved data uses the real clock.
  DateTime get today => isDemoMode ? kToday : _clock();

  /// Who the activity log says made a change: the demo persona's initials in
  /// demo mode, and "You" on a real account.
  String get _who => isDemoMode ? Persona.initials : 'You';

  /// Set when the server refused the session (expired or revoked) during a
  /// load or a save. The gate in main.dart then signs out and asks for a
  /// fresh sign-in, with a message.
  bool get sessionExpired => _sessionExpired;
  bool _sessionExpired = false;

  void _noteFailure(Object e) {
    if (e is RepositoryException && e.isSessionExpired) _sessionExpired = true;
  }

  LoadState get loadState => _loadState;

  /// Set when [loadState] is [LoadState.error].
  String? get loadError => _loadError;

  /// The last write that failed and was rolled back, for the UI to show.
  String? get saveError => _saveError;

  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  // --- loading ------------------------------------------------------------

  /// Fetches everything from the repository. On failure the previous data is
  /// kept, [loadState] becomes [LoadState.error] and [loadError] says why;
  /// calling [load] again retries. Concurrent calls share one fetch.
  Future<void> load() => _inFlightLoad ??= _load().whenComplete(() => _inFlightLoad = null);

  Future<void> _load() async {
    _loadState = LoadState.loading;
    _loadError = null;
    notifyListeners();
    try {
      final fetch = _fetch();
      final history = _fetchHistory();
      _apply(await fetch);
      await history;
      // After the main load, so a load that fails or never answers leaves nothing behind.
      await _fetchAgentData();
      _loadState = LoadState.ready;
      _saveSnapshotSoon();
    } catch (e) {
      _noteFailure(e);
      _loadError = e.toString();
      _loadState = LoadState.error;
    }
    notifyListeners();
  }

  Future<PortfolioSnapshot> _fetch() async {
    final r = _repository;
    final results = await Future.wait<Object>([
      r.loadProfile(),
      r.loadHoldings(),
      r.loadLiabilities(),
      r.loadGoals(),
      r.loadCommittees(),
      r.loadActivity(),
    ], eagerError: true);
    return PortfolioSnapshot(
      profile: results[0] as UserProfile,
      holdings: results[1] as List<Holding>,
      liabilities: results[2] as List<Liability>,
      goals: results[3] as List<Goal>,
      committees: results[4] as List<Committee>,
      activity: results[5] as List<ActivityEntry>,
    );
  }

  /// Loads the snapshots alongside everything else. A failure here only
  /// sets [netWorthHistoryError]: the chart says so, the rest still loads.
  Future<void> _fetchHistory() async {
    if (isDemoMode) return;
    try {
      _snapshots = List.of(await _repository.loadSnapshots());
      _snapshotsError = null;
    } catch (e) {
      _snapshotsError = e.toString();
    }
  }

  // --- net-worth snapshots (D11) ---------------------------------------------

  Future<void>? _snapshotRun;
  bool _snapshotAgain = false;

  /// Finishes once every snapshot save asked for so far has run (for tests).
  @visibleForTesting
  Future<void> get pendingSnapshotSaves => _snapshotRun ?? Future<void>.value();

  /// Outside demo mode, saves today's totals after a load or a saved holding
  /// or liability change, when there is at least one holding. Saves run one
  /// after another and read the totals when they run, so the last one of
  /// the day holds the latest totals. A failure never touches the user's
  /// change or [saveError]: it only goes to the debug log.
  void _saveSnapshotSoon() {
    if (isDemoMode) return;
    if (_snapshotRun != null) {
      _snapshotAgain = true;
      return;
    }
    // Started at once (not on a later tick), so the request goes out in the
    // same order as the change that asked for it.
    _snapshotRun = _runSnapshotSaves();
  }

  Future<void> _runSnapshotSaves() async {
    do {
      _snapshotAgain = false;
      await _saveSnapshot();
    } while (_snapshotAgain);
    _snapshotRun = null;
  }

  Future<void> _saveSnapshot() async {
    if (_holdings.isEmpty) return;
    final assets = totalAssets, owed = totalLiabilities;
    try {
      final s = await _repository.saveTodaySnapshot(assets, owed, assets - owed, today: today);
      _snapshots = [for (final x in _snapshots) if (x.date != s.date) x, s]
        ..sort((a, b) => a.date.compareTo(b.date));
      notifyListeners();
    } catch (e) {
      debugPrint('Net-worth snapshot not saved: $e');
    }
  }

  // --- demo portfolio seed --------------------------------------------------

  bool _seeding = false;
  String? _seedError;

  /// True while [loadDemoPortfolio] runs.
  bool get isSeeding => _seeding;

  /// Why the last [loadDemoPortfolio] failed, for the empty state to show.
  String? get seedError => _seedError;

  /// Copies the demo portfolio into an empty account (`seed_demo_portfolio()`
  /// in Supabase mode), then fetches everything again. The screen stays as it
  /// is while this runs; [isSeeding] drives the button's busy state. Returns
  /// whether anything was added: false when the account already had holdings
  /// (the fresh data is still shown) or when it failed ([seedError]).
  Future<bool> loadDemoPortfolio() async {
    if (_seeding) return false;
    _seeding = true;
    _seedError = null;
    notifyListeners();
    var seeded = false;
    try {
      seeded = await _repository.seedDemoPortfolio();
    } catch (e) {
      _noteFailure(e);
      _seedError = 'Could not load the demo portfolio. $e';
    }
    if (_seedError == null) {
      try {
        final fetch = _fetch();
        final history = _fetchHistory();
        _apply(await fetch);
        await history;
        _saveSnapshotSoon();
      } catch (e) {
        _noteFailure(e);
        _seedError = seeded
            ? 'The demo portfolio was added but could not be shown. Reload to see it. ($e)'
            : 'Could not reload your portfolio. $e';
      }
    }
    _seeding = false;
    notifyListeners();
    return seeded;
  }

  void _apply(PortfolioSnapshot s) {
    _profile = s.profile;
    _holdings = List.of(s.holdings);
    _liabilities = List.of(s.liabilities);
    _goals = List.of(s.goals);
    _committees = List.of(s.committees);
    _activity = List.of(s.activity);
  }

  // --- saving -------------------------------------------------------------

  /// The second half of an optimistic write: the caller has already changed
  /// state and notified. If [write] throws, [rollback] undoes the change, the
  /// failure becomes [saveError], and listeners hear about both. Returns
  /// whether the write succeeded.
  Future<bool> _persist(
    Future<void> Function() write, {
    required VoidCallback rollback,
    required String failure,
  }) async {
    try {
      await write();
      return true;
    } catch (e) {
      rollback();
      _noteFailure(e);
      _saveError = '$failure The change was undone. ($e)';
      notifyListeners();
      return false;
    }
  }

  ActivityEntry _entry(String message) =>
      ActivityEntry(message: message, createdAt: DateTime.now());

  /// Appends to the audit trail after the change it describes has been saved.
  /// If only the log write fails, the change stays (it is saved) and the
  /// missing entry is reported rather than silently dropped.
  Future<void> _persistActivity(ActivityEntry entry) async {
    try {
      await _repository.addActivity(entry);
    } catch (e) {
      _noteFailure(e);
      _activity.remove(entry);
      _saveError = 'The change was saved, but its activity log entry was not. ($e)';
      notifyListeners();
    }
  }

  Future<bool> _saveProfile(UserProfile next, String what) async {
    final previous = _profile;
    if (next == previous) return true;
    _profile = next;
    notifyListeners();
    return _persist(
      () => _repository.saveProfile(next),
      // A later setting change may already have replaced this one; that write
      // carries this field too, so only undo if nothing has moved since.
      rollback: () {
        if (identical(_profile, next)) _profile = previous;
      },
      failure: 'Could not save $what.',
    );
  }

  /// False until the MFA step has been cleared once this session.
  bool get isAuthenticated => _authenticated;

  void completeAuthentication() {
    if (_authenticated) return;
    _authenticated = true;
    notifyListeners();
  }

  // --- live agent session (plan step 9, D12, D13) ---------------------------
  //
  // Pages read these and call the methods; only [MizanApi] does HTTP. Dates
  // here use the real clock even in demo mode: the backend's data is real,
  // and a request is stamped with when it was really made.

  /// True when `MIZAN_API_URL` is set. False keeps the pre-run sessions.
  bool get hasLiveAgents => _agentApi.isLive;

  /// The backend's base URL, for messages; null when not live.
  Uri? get agentApiUrl => _agentApi.baseUrl;

  /// The real date, for the as-of default and the date picker's last day.
  DateTime get agentToday {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  List<AgentTicker> _agentTickers = const [];
  LookupState _tickersState = LookupState.idle;
  MizanApiFailure? _tickersError;

  /// From `GET /tickers` when live, the demo list otherwise.
  List<AgentTicker> get agentTickers => _agentTickers;
  LookupState get agentTickersState => _tickersState;
  MizanApiFailure? get agentTickersError => _tickersError;

  /// Loads [agentTickers]. A failure keeps any list already loaded.
  Future<void> loadAgentTickers() async {
    if (_tickersState == LookupState.loading) return;
    _tickersState = LookupState.loading;
    _tickersError = null;
    _notify();
    try {
      _agentTickers = List.unmodifiable(await _agentApi.tickers());
      _tickersState = LookupState.ready;
    } on MizanApiFailure catch (e) {
      _tickersError = e;
      _tickersState = LookupState.error;
    }
    _notify();
  }

  LookupState _healthState = LookupState.idle;
  BackendHealth? _health;
  MizanApiFailure? _healthError;
  DateTime? _healthCheckedAt;

  LookupState get agentHealthState => _healthState;
  BackendHealth? get agentHealth => _health;
  MizanApiFailure? get agentHealthError => _healthError;
  DateTime? get agentHealthCheckedAt => _healthCheckedAt;

  /// Calls `GET /health`, so the page can say whether the backend is up
  /// before anyone waits 40 seconds to find out.
  Future<void> checkAgentBackend() async {
    if (_healthState == LookupState.loading) return;
    _healthState = LookupState.loading;
    _healthError = null;
    _notify();
    try {
      _health = await _agentApi.health();
      _healthState = LookupState.ready;
    } on MizanApiFailure catch (e) {
      _health = null;
      _healthError = e;
      _healthState = LookupState.error;
    }
    _healthCheckedAt = _clock();
    _notify();
  }

  AskStatus _askStatus = AskStatus.idle;
  AskRequest? _askRequest;
  AskResult? _askResult;
  MizanApiFailure? _askFailure;
  DateTime? _askStartedAt;
  DateTime? _askFinishedAt;
  Completer<void>? _askCancel;
  int _askRun = 0;

  AskStatus get askStatus => _askStatus;
  bool get isAsking => _askStatus == AskStatus.running;

  /// The question being run, or the last one run.
  AskRequest? get askRequest => _askRequest;

  /// Set when [askStatus] is [AskStatus.answered].
  AskResult? get askResult => _askResult;

  /// Set when [askStatus] is [AskStatus.failed].
  MizanApiFailure? get askFailure => _askFailure;

  /// When the request was sent and when its reply (or failure) came back.
  DateTime? get askStartedAt => _askStartedAt;
  DateTime? get askFinishedAt => _askFinishedAt;

  /// Sends [request] to the backend. Ignored while another ask runs. A
  /// request with a [AskRequest.problem] is not sent; the problem becomes
  /// [askFailure]. Every backend failure is caught and shown, never thrown.
  Future<void> ask(AskRequest request) async {
    if (isAsking) return;
    final run = ++_askRun;
    _askRequest = request;
    _askResult = null;
    _askFailure = null;
    _askStartedAt = _clock();
    _askFinishedAt = null;
    final problem = request.problem;
    if (problem != null) {
      _finishAsk(run, failure: MizanApiFailure(
          MizanFailureKind.badRequest, 'Question not sent', problem));
      return;
    }
    final cancel = _askCancel = Completer<void>();
    _askStatus = AskStatus.running;
    _notify();
    try {
      final result = await _agentApi.ask(request, cancel: cancel.future);
      _finishAsk(run, result: result);
    } on MizanApiFailure catch (e) {
      _finishAsk(run, failure: e);
    } catch (e) {
      // Not expected from MizanApi; still shown rather than lost.
      _finishAsk(run, failure: MizanApiFailure(
          MizanFailureKind.server, 'Something went wrong', 'The question failed.', detail: '$e'));
    }
  }

  /// Stops the running ask at once; a reply that still arrives is dropped.
  void cancelAsk() {
    if (!isAsking) return;
    final cancel = _askCancel;
    _finishAsk(_askRun, failure: MizanApiFailure.cancelled());
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  /// Back to the empty state (keeps nothing of the last ask).
  void clearAsk() {
    if (isAsking) return;
    _askStatus = AskStatus.idle;
    _askRequest = null;
    _askResult = null;
    _askFailure = null;
    _askStartedAt = null;
    _askFinishedAt = null;
    _notify();
  }

  /// Records how [run] ended, unless a cancel or a newer ask has replaced it.
  void _finishAsk(int run, {AskResult? result, MizanApiFailure? failure}) {
    if (run != _askRun || _disposed) return;
    if (_askStatus != AskStatus.running && _askFinishedAt != null) return;
    _askCancel = null;
    _askResult = result;
    _askFailure = failure;
    _askFinishedAt = _clock();
    _askStatus = result != null ? AskStatus.answered : AskStatus.failed;
    _notify();
  }

  // --- live debate (bull / bear / judge with the faithfulness layer) --------
  //
  // The same rules as the ask above: pages read these and call the methods,
  // only [MizanApi] does HTTP, and every failure is kept and shown.

  /// Where debates are sent; null when not live.
  Uri? get debateApiUrl => _agentApi.debateUrl;

  DebateStatus _debateStatus = DebateStatus.idle;
  DebateRequest? _debateRequest;
  DebateResult? _debateResult;
  MizanApiFailure? _debateFailure;
  DateTime? _debateStartedAt;
  DateTime? _debateFinishedAt;
  Completer<void>? _debateCancel;
  int _debateRun = 0;

  DebateStatus get debateStatus => _debateStatus;
  bool get isDebating => _debateStatus == DebateStatus.running;
  DebateRequest? get debateRequest => _debateRequest;

  /// Set when [debateStatus] is [DebateStatus.done].
  DebateResult? get debateResult => _debateResult;

  /// Set when [debateStatus] is [DebateStatus.failed].
  MizanApiFailure? get debateFailure => _debateFailure;
  DateTime? get debateStartedAt => _debateStartedAt;
  DateTime? get debateFinishedAt => _debateFinishedAt;

  /// Runs [request] on the debate service. Ignored while another debate
  /// runs. A request with a [DebateRequest.problem] is not sent.
  Future<void> runDebate(DebateRequest request) async {
    if (isDebating) return;
    // The menu switch decides which models debate, unless the request names a backend itself.
    if (request.backend == null) {
      request = DebateRequest(
        ticker: request.ticker,
        asOf: request.asOf,
        horizonDays: request.horizonDays,
        question: request.question,
        level: request.level,
        backend: _modelBackend.id,
        effort: request.effort ?? _effortFor(_modelBackend.id),
      );
    }
    _debateSaveError = null;
    final run = ++_debateRun;
    _debateRequest = request;
    _debateResult = null;
    _debateFailure = null;
    _debateStartedAt = _clock();
    _debateFinishedAt = null;
    _resetStoredReport();
    final problem = request.problem;
    if (problem != null) {
      _finishDebate(run, failure: MizanApiFailure(MizanFailureKind.badRequest, 'Debate not sent', problem));
      return;
    }
    final cancel = _debateCancel = Completer<void>();
    _debateStatus = DebateStatus.running;
    _notify();
    try {
      final result = await _agentApi.debate(request, cancel: cancel.future);
      _finishDebate(run, result: result);
    } on MizanApiFailure catch (e) {
      _finishDebate(run, failure: e);
    } catch (e) {
      _finishDebate(run, failure: MizanApiFailure(
          MizanFailureKind.server, 'Something went wrong', 'The debate failed.', detail: '$e'));
    }
  }

  /// Stops the running debate at once; a reply that still arrives is
  /// dropped. The backend may still finish and store the run.
  void cancelDebate() {
    if (!isDebating) return;
    final cancel = _debateCancel;
    _finishDebate(_debateRun, failure: MizanApiFailure.cancelled());
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  /// Back to the empty state.
  void clearDebate() {
    if (isDebating) return;
    _debateStatus = DebateStatus.idle;
    _debateRequest = null;
    _debateResult = null;
    _debateFailure = null;
    _debateStartedAt = null;
    _debateFinishedAt = null;
    _resetStoredReport();
    _notify();
  }

  void _finishDebate(int run, {DebateResult? result, MizanApiFailure? failure}) {
    if (run != _debateRun || _disposed) return;
    if (_debateStatus != DebateStatus.running && _debateFinishedAt != null) return;
    _debateCancel = null;
    _debateResult = result;
    _debateFailure = failure;
    _debateFinishedAt = _clock();
    _debateStatus = result != null ? DebateStatus.done : DebateStatus.failed;
    _notify();
    final request = _debateRequest;
    if (result != null && request != null) _saveDebate(result, request);
  }

  // --- the two search bars (D16) ---------------------------------------------
  //
  // Market data: dated facts from the debate service's snapshot plus a short
  // model answer (`POST /lookup`), cheap. Analysis: the debate with the
  // faithfulness layer. The debate service decides with rules which one a
  // question needs (`POST /route`), so typing in either bar ends up in the
  // right place: an analysis typed in Market data is offered to the debate
  // (one click, because a debate costs several model calls), and a data
  // question typed in Analysis is answered as market data at once.

  SearchStatus _lookupStatus = SearchStatus.idle;
  LookupRequest? _lookupRequest;
  LookupResult? _lookupResult;
  MizanApiFailure? _lookupFailure;
  DateTime? _lookupStartedAt;
  Completer<void>? _lookupCancel;
  int _lookupRun = 0;
  String? _lookupNotice;

  SearchStatus get lookupStatus => _lookupStatus;
  bool get isLookingUp => _lookupStatus == SearchStatus.running;
  LookupRequest? get lookupRequest => _lookupRequest;

  /// Set when [lookupStatus] is done or redirected.
  LookupResult? get lookupResult => _lookupResult;
  MizanApiFailure? get lookupFailure => _lookupFailure;
  DateTime? get lookupStartedAt => _lookupStartedAt;

  /// Why the question landed in Market data when it was typed in the
  /// analysis bar; null otherwise.
  String? get lookupNotice => _lookupNotice;

  /// Runs [request] on the debate service with the menu's model backend.
  Future<void> runLookup(LookupRequest request, {String? notice}) async {
    if (isLookingUp) return;
    request = LookupRequest(
      text: request.text,
      ticker: request.ticker,
      asOf: request.asOf,
      backend: request.backend ?? _modelBackend.id,
      effort: request.effort ?? _effortFor(request.backend ?? _modelBackend.id),
      force: request.force,
    );
    final run = ++_lookupRun;
    _lookupRequest = request;
    _lookupResult = null;
    _lookupFailure = null;
    _lookupNotice = notice;
    _lookupStartedAt = _clock();
    final problem = request.problem;
    if (problem != null) {
      _lookupStatus = SearchStatus.running;
      _finishLookup(run, failure: MizanApiFailure(MizanFailureKind.badRequest, 'Search not sent', problem));
      return;
    }
    final cancel = _lookupCancel = Completer<void>();
    _lookupStatus = SearchStatus.running;
    _notify();
    try {
      _finishLookup(run, result: await _agentApi.lookup(request, cancel: cancel.future));
    } on MizanApiFailure catch (e) {
      _finishLookup(run, failure: e);
    } catch (e) {
      _finishLookup(run, failure: MizanApiFailure(
          MizanFailureKind.server, 'Something went wrong', 'The search failed.', detail: '$e'));
    }
  }

  void _finishLookup(int run, {LookupResult? result, MizanApiFailure? failure}) {
    if (run != _lookupRun || _disposed || _lookupStatus != SearchStatus.running) return;
    _lookupCancel = null;
    _lookupResult = result;
    _lookupFailure = failure;
    _lookupStatus = result == null
        ? SearchStatus.failed
        : result.redirectToAnalysis
            ? SearchStatus.redirected
            : SearchStatus.done;
    _notify();
  }

  void cancelLookup() {
    if (!isLookingUp) return;
    final cancel = _lookupCancel;
    _finishLookup(_lookupRun, failure: MizanApiFailure.cancelled());
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  void clearLookup() {
    if (isLookingUp) return;
    _lookupStatus = SearchStatus.idle;
    _lookupRequest = null;
    _lookupResult = null;
    _lookupFailure = null;
    _lookupNotice = null;
    _lookupStartedAt = null;
    _notify();
  }

  /// The redirect card's "Answer from data anyway": the same question with
  /// `force`, so the backend looks it up instead of redirecting.
  Future<void> answerLookupAnyway() async {
    final r = _lookupRequest;
    if (r == null || isLookingUp) return;
    await runLookup(LookupRequest(text: r.text, ticker: r.ticker, asOf: r.asOf, force: true));
  }

  // The analysis bar.

  bool _routing = false;
  MizanApiFailure? _analysisFailure;
  String? _analysisNotice;
  List<String> _analysisChoices = const [];
  AnalysisDraft? _analysisDraft;
  int _analysisDraftCount = 0;

  /// True while `POST /route` is deciding where an analysis question goes.
  bool get isRouting => _routing;

  /// Why the analysis bar did not start a debate (no stock named, route
  /// call failed); null otherwise.
  MizanApiFailure? get analysisFailure => _analysisFailure;

  /// A note under the analysis bar: where the question went and why.
  String? get analysisNotice => _analysisNotice;

  /// Stocks the user can pick when the question named none (their own
  /// equities first, then the backend's list).
  List<String> get analysisChoices => _analysisChoices;

  /// The question the market-data bar sent over, for the analysis bar to
  /// show; [analysisDraftCount] changes each time one arrives.
  AnalysisDraft? get analysisDraft => _analysisDraft;
  int get analysisDraftCount => _analysisDraftCount;

  /// The tickers of the user's own equity holdings.
  List<String> get myStockTickers => [
        for (final h in _holdings)
          if (h.assetClass == AssetClass.equity) h.name.trim().toUpperCase(),
      ];

  /// The analysis bar: asks `POST /route` where [text] goes. A data
  /// question runs as market data; an analysis runs the debate on the stock
  /// the question names, else on [ticker] (the form's), else asks which.
  Future<void> askAnalysis(
    String text, {
    String? ticker,
    DateTime? asOf,
    int horizonDays = 2,
    String level = 'L1',
  }) async {
    final question = text.trim();
    if (_routing || isDebating) return;
    _analysisFailure = null;
    _analysisNotice = null;
    _analysisChoices = const [];
    if (question.isEmpty) {
      _analysisFailure = const MizanApiFailure(MizanFailureKind.badRequest, 'No question',
          'Type a question, for example "Should I keep holding OGDC?".');
      _notify();
      return;
    }
    _routing = true;
    _notify();
    final RouteResult route;
    try {
      route = await _agentApi.route(question);
    } on MizanApiFailure catch (e) {
      _routing = false;
      _analysisFailure = e;
      _notify();
      return;
    }
    _routing = false;
    if (_disposed) return;
    if (route.route == SearchRoute.lookup) {
      _analysisNotice = 'Answered under Market data instead: ${route.reason}';
      _notify();
      await runLookup(
        LookupRequest(text: question, ticker: route.tickers.isEmpty ? ticker : null, asOf: asOf),
        notice: 'Moved here from the analysis bar. ${route.reason}',
      );
      return;
    }
    final named = route.tickers;
    final stock = named.isNotEmpty ? named.first : (ticker ?? '').trim().toUpperCase();
    if (stock.isEmpty) {
      final mine = myStockTickers;
      _analysisChoices = [
        ...mine,
        for (final t in _agentTickers)
          if (!mine.contains(t.symbol)) t.symbol,
      ].take(8).toList();
      _analysisFailure = MizanApiFailure(
        MizanFailureKind.badRequest,
        'Which stock?',
        'A debate is about one stock. ${mine.isEmpty ? 'Name one in the question or pick one below.' : 'Your stocks are listed first: pick one, and the debate runs on it with your question.'}',
      );
      _analysisDraft = AnalysisDraft(text: question);
      _notify();
      return;
    }
    _analysisNotice = named.length > 1
        ? 'The debate covers one stock at a time: running ${named.first}. Ask again for ${named.skip(1).join(', ')}.'
        : null;
    await runDebate(DebateRequest(ticker: stock, asOf: asOf, horizonDays: horizonDays, question: question, level: level));
  }

  /// The redirect card's "Send to analysis": hands the question to the
  /// analysis bar, which runs it (with its own horizon and level).
  void sendLookupToAnalysis() {
    final r = _lookupRequest;
    final res = _lookupResult;
    if (r == null) return;
    final named = res?.route.tickers ?? const <String>[];
    _analysisDraft = AnalysisDraft(
      text: r.text,
      ticker: r.ticker ?? (named.isEmpty ? null : named.first),
      asOf: r.asOf,
      run: true,
    );
    _analysisDraftCount++;
    _lookupStatus = SearchStatus.idle;
    _lookupResult = null;
    _lookupNotice = null;
    _notify();
  }

  void clearAnalysisNotice() {
    _analysisFailure = null;
    _analysisNotice = null;
    _analysisChoices = const [];
    _notify();
  }

  // --- model backend (Local / Claude / Codex) and saved debates (D15) -------

  ModelBackend _modelBackend = ModelBackend.local;
  String? _modelBackendError;

  /// Which models run the debate agents. Saved per user; sent with every
  /// debate as `backend`.
  ModelBackend get modelBackend => _modelBackend;

  /// Set when the last change of [modelBackend] could not be saved (it was
  /// rolled back).
  String? get modelBackendError => _modelBackendError;

  /// Switches the backend at once and saves it; on failure the previous one
  /// comes back and [modelBackendError] says why.
  Future<void> setModelBackend(ModelBackend backend) async {
    if (backend == _modelBackend) return;
    final before = _modelBackend;
    _modelBackend = backend;
    _modelBackendError = null;
    _notify();
    try {
      await _repository.saveModelBackend(backend);
    } catch (e) {
      _noteFailure(e);
      if (_modelBackend == backend) _modelBackend = before;
      _modelBackendError = 'Not saved: $e';
      _notify();
    }
  }

  ReasoningEffort _reasoningEffort = ReasoningEffort.standard;

  /// Codex's reasoning effort for the next debates and lookups. Kept for this
  /// session only (not saved to the account); it is sent only with the Codex
  /// backend.
  ReasoningEffort get reasoningEffort => _reasoningEffort;

  void setReasoningEffort(ReasoningEffort effort) {
    if (effort == _reasoningEffort) return;
    _reasoningEffort = effort;
    _notify();
  }

  String? _effortFor(String backendId) => backendId == ModelBackend.codex.id ? _reasoningEffort.id : null;

  LookupState _backendsState = LookupState.idle;
  List<BackendStatus> _backendStatuses = const [];
  MizanApiFailure? _backendsError;

  /// `GET /model/backends`: which backends the debate service has set up.
  LookupState get backendsState => _backendsState;
  List<BackendStatus> get backendStatuses => _backendStatuses;
  MizanApiFailure? get backendsError => _backendsError;

  /// What the debate service said about [backend], or null if not checked.
  BackendStatus? statusOf(ModelBackend backend) {
    for (final s in _backendStatuses) {
      if (s.backend == backend) return s;
    }
    return null;
  }

  Future<void> checkBackends() async {
    if (!_agentApi.isLive || _backendsState == LookupState.loading) return;
    _backendsState = LookupState.loading;
    _backendsError = null;
    _notify();
    try {
      _backendStatuses = List.unmodifiable(await _agentApi.backends());
      _backendsState = LookupState.ready;
    } on MizanApiFailure catch (e) {
      _backendsError = e;
      _backendsState = LookupState.error;
    }
    _notify();
  }

  List<SavedDebate> _savedDebates = [];
  String? _savedDebatesError;
  String? _debateSaveError;

  /// The user's saved debates, newest first.
  List<SavedDebate> get savedDebates => List.unmodifiable(_savedDebates);

  /// Why the saved debates could not be loaded (the rest of the app still loads).
  String? get savedDebatesError => _savedDebatesError;

  /// Why the debate on screen was not saved; null when it was (or none ran).
  String? get debateSaveError => _debateSaveError;

  Future<void> _fetchAgentData() async {
    try {
      _modelBackend = await _repository.loadModelBackend();
    } catch (e) {
      _noteFailure(e);
      _modelBackendError = 'Your model choice could not be loaded: $e';
    }
    try {
      _savedDebates = List.of(await _repository.loadDebates());
      _savedDebatesError = null;
    } catch (e) {
      _noteFailure(e);
      _savedDebatesError = e.toString();
    }
  }

  Future<void> _saveDebate(DebateResult result, DebateRequest request) async {
    final debate = SavedDebate.fromResult(result, request, ModelBackend.fromId(request.backend));
    if (debate == null) return;
    try {
      final saved = await _repository.saveDebate(debate);
      _savedDebates = [saved, for (final d in _savedDebates) if (d.runId != saved.runId) d];
      _debateSaveError = null;
    } catch (e) {
      _noteFailure(e);
      _debateSaveError = 'This debate was not saved to your account: $e';
    }
    _notify();
  }

  /// Shows a saved debate as the current result (no network call).
  void showSavedDebate(SavedDebate debate) {
    if (isDebating) return;
    final DebateResult result;
    try {
      result = debate.result;
    } on FormatException catch (e) {
      _debateFailure = MizanApiFailure(MizanFailureKind.badResponse, 'Saved debate unreadable',
          'This saved debate no longer matches the app.', detail: e.message);
      _debateStatus = DebateStatus.failed;
      _notify();
      return;
    }
    _debateRun++;
    _resetStoredReport();
    _debateRequest = DebateRequest(
      ticker: debate.ticker,
      asOf: debate.asOf,
      horizonDays: debate.horizonDays,
      level: debate.level,
      backend: debate.backend.id,
    );
    _debateResult = result;
    _debateFailure = null;
    _debateSaveError = null;
    _debateStartedAt = debate.createdAt;
    _debateFinishedAt = debate.createdAt;
    _debateStatus = DebateStatus.done;
    _notify();
  }

  /// Deletes a saved debate; on failure it stays and [savedDebatesError] says why.
  Future<void> deleteSavedDebate(SavedDebate debate) async {
    final id = debate.id;
    if (id == null) return;
    final before = _savedDebates;
    _savedDebates = [for (final d in _savedDebates) if (d.id != id) d];
    _notify();
    try {
      await _repository.deleteDebate(id);
      _savedDebatesError = null;
    } catch (e) {
      _noteFailure(e);
      _savedDebates = before;
      _savedDebatesError = 'Not deleted: $e';
    }
    _notify();
  }

  LookupState _reportState = LookupState.idle;
  FaithfulnessResult? _storedReport;
  MizanApiFailure? _reportError;
  DateTime? _reportCheckedAt;

  /// `GET /debate/{id}/faithfulness` for the shown run: whether the backend
  /// stored the same report it sent back.
  LookupState get storedReportState => _reportState;
  FaithfulnessResult? get storedReport => _storedReport;
  MizanApiFailure? get storedReportError => _reportError;
  DateTime? get storedReportCheckedAt => _reportCheckedAt;

  void _resetStoredReport() {
    _reportState = LookupState.idle;
    _storedReport = null;
    _reportError = null;
    _reportCheckedAt = null;
  }

  /// Fetches the stored report of the debate on screen.
  Future<void> loadStoredReport() async {
    final runId = _debateResult?.run.runId;
    if (runId == null || _reportState == LookupState.loading) return;
    final run = _debateRun;
    _reportState = LookupState.loading;
    _reportError = null;
    _notify();
    try {
      final r = await _agentApi.faithfulness(runId);
      if (run != _debateRun || _disposed) return;
      _storedReport = r;
      _reportState = LookupState.ready;
    } on MizanApiFailure catch (e) {
      if (run != _debateRun || _disposed) return;
      _reportError = e;
      _reportState = LookupState.error;
    }
    _reportCheckedAt = _clock();
    _notify();
  }

  // --- investor answers, starter portfolio, PSX demo stocks (plan F1) --------
  //
  // The investor answers (D18) are saved on the profile on their own. The
  // starter portfolio comes from the debate service (`POST /advise/starter`,
  // then its job, D19); only [MizanApi] does HTTP. Accepting writes one
  // equity holding per pick in one all-or-none write, plus the proposal and
  // an activity entry (D20). "Load PSX demo stocks" adds fixed quantities of
  // seven debate-universe stocks at dated backend prices, or at the demo
  // data's prices labelled as demo (D21).

  /// How often a running starter job is checked.
  final Duration starterPollInterval;

  /// How long a starter job is followed before the app stops waiting (the
  /// job itself keeps running on the backend; "Check again" resumes).
  static const Duration starterFollowLimit = Duration(minutes: 20);

  /// The onboarding answers; empty until answered.
  InvestorProfile get investor => _profile.investor;

  /// Saves the investor answers as a whole. Optimistic like the settings: a
  /// failed save puts the previous answers back and sets [saveError].
  /// Refused (with [saveError]) when an answer breaks the database rules.
  Future<bool> saveInvestor(InvestorProfile next) async {
    const failure = 'Could not save your investing answers.';
    if (_refuse(investorProblem(next), failure)) return false;
    final previous = _profile.investor;
    if (previous == next) return true;
    _profile = _profile.withInvestor(next);
    notifyListeners();
    return _persist(
      () => _repository.saveInvestor(next),
      // Only the answers go back, and only if nothing has replaced them since.
      rollback: () {
        if (_profile.investor == next) _profile = _profile.withInvestor(previous);
      },
      failure: failure,
    );
  }

  /// True when a starter portfolio can be asked for: the debate service is
  /// set (`MIZAN_API_URL`, and `MIZAN_DEBATE_URL` or its fallback).
  bool get canSuggestStarter => _agentApi.isLive && _agentApi.debateUrl != null;

  StarterStatus _starterStatus = StarterStatus.idle;
  StarterRequest? _starterRequest;
  StarterReply? _starterReply;
  MizanApiFailure? _starterFailure;
  DateTime? _starterStartedAt;
  DateTime? _starterUpdatedAt;
  int _starterRun = 0;
  String? _starterAcceptedPlanId;

  StarterStatus get starterStatus => _starterStatus;
  bool get isStarterRunning => _starterStatus == StarterStatus.running;
  StarterRequest? get starterRequest => _starterRequest;

  /// The newest reply: the job and the advice (code answer, then final).
  StarterReply? get starterReply => _starterReply;
  StarterAdvice? get starterAdvice => _starterReply?.advice;
  AdviceJob? get starterJob => _starterReply?.job;

  /// Why the last call failed, or why following stopped.
  MizanApiFailure? get starterFailure => _starterFailure;
  DateTime? get starterStartedAt => _starterStartedAt;

  /// When the last reply arrived.
  DateTime? get starterUpdatedAt => _starterUpdatedAt;

  /// The plan id accepted from the current reply, if any (so it is not
  /// accepted twice).
  String? get starterAcceptedPlanId => _starterAcceptedPlanId;

  /// Accept is offered once the job has finished (done, or failed with its
  /// advice kept): the code answer can still change when its picks are
  /// debated (D19).
  bool get starterFinished => _starterReply?.job.finished ?? false;

  /// Sends [request] and follows its job until it finishes. Ignored while
  /// another request runs. A request with a [StarterRequest.problem] is not
  /// sent.
  Future<void> requestStarter(StarterRequest request) async {
    if (isStarterRunning) return;
    final run = ++_starterRun;
    _starterRequest = request;
    _starterReply = null;
    _starterFailure = null;
    _starterAcceptedPlanId = null;
    _starterStartedAt = _clock();
    _starterUpdatedAt = null;
    final problem = request.problem;
    if (problem != null) {
      _starterFailure = MizanApiFailure(MizanFailureKind.badRequest, 'Request not sent', problem);
      _starterStatus = StarterStatus.failed;
      _notify();
      return;
    }
    _starterStatus = StarterStatus.running;
    _notify();
    final StarterReply reply;
    try {
      reply = await _agentApi.adviseStarter(request);
    } on MizanApiFailure catch (e) {
      _stopStarter(run, e);
      return;
    } catch (e) {
      _stopStarter(run, MizanApiFailure(MizanFailureKind.server, 'Something went wrong',
          'The starter portfolio request failed.', detail: '$e'));
      return;
    }
    if (!_takeStarterReply(run, reply)) return;
    await _followStarter(run);
  }

  /// After a failed check or a stop, follows the same job again.
  Future<void> resumeStarter() async {
    final job = _starterReply?.job;
    if (isStarterRunning || job == null || job.finished) return;
    final run = ++_starterRun;
    _starterFailure = null;
    _starterStatus = StarterStatus.running;
    _notify();
    await _followStarter(run);
  }

  /// Stops following the job. The code answer stays on screen; the job keeps
  /// running on the backend, and [resumeStarter] picks it up again.
  void stopStarter() {
    if (!isStarterRunning) return;
    _stopStarter(_starterRun, const MizanApiFailure(MizanFailureKind.cancelled, 'Stopped',
        'You stopped waiting for the checks. The plan from code is still shown; it is not final.'));
    _starterRun++;
  }

  /// Back to nothing: the preview is closed and nothing is kept.
  void clearStarter() {
    _starterRun++;
    _starterStatus = StarterStatus.idle;
    _starterRequest = null;
    _starterReply = null;
    _starterFailure = null;
    _starterStartedAt = null;
    _starterUpdatedAt = null;
    _starterAcceptedPlanId = null;
    _notify();
  }

  /// Keeps [reply]; true when the job still needs following.
  bool _takeStarterReply(int run, StarterReply reply) {
    if (run != _starterRun || _disposed) return false;
    _starterReply = reply;
    _starterUpdatedAt = _clock();
    if (reply.job.finished) {
      _starterStatus = StarterStatus.done;
      _notify();
      return false;
    }
    _notify();
    return true;
  }

  void _stopStarter(int run, MizanApiFailure failure) {
    if (run != _starterRun || _disposed) return;
    _starterFailure = failure;
    _starterStatus = StarterStatus.failed;
    _notify();
  }

  Future<void> _followStarter(int run) async {
    final jobId = _starterReply?.job.jobId;
    if (jobId == null) return;
    final deadline = _clock().add(starterFollowLimit);
    while (true) {
      await Future<void>.delayed(starterPollInterval);
      if (run != _starterRun || _disposed) return;
      final StarterReply reply;
      try {
        reply = await _agentApi.adviceJob(jobId);
      } on MizanApiFailure catch (e) {
        _stopStarter(run, e);
        return;
      } catch (e) {
        _stopStarter(run, MizanApiFailure(MizanFailureKind.server, 'Something went wrong',
            'Checking the starter portfolio job failed.', detail: '$e'));
        return;
      }
      if (!_takeStarterReply(run, reply)) return;
      if (_clock().isAfter(deadline)) {
        _stopStarter(run, MizanApiFailure(
          MizanFailureKind.timeout,
          'Still running after ${starterFollowLimit.inMinutes} minutes',
          'The debates for the picks are taking longer than expected, so the app stopped waiting. The plan '
              'from code is shown; press "Check again" to see whether the job has finished.',
        ));
        return;
      }
    }
  }

  /// The holding a pick becomes when accepted (D20): an equity at the pick's
  /// dated close, valued as a market price with the debate service named as
  /// the source.
  Holding _holdingFromPick(StarterPick p, StarterPlan plan, StarterAdvice advice, int i) {
    final quantity = p.quantity.toDouble();
    final value = (quantity * p.pricePkr * 100).roundToDouble() / 100;
    final invested = ((value + p.fees.totalPkr) * 100).roundToDouble() / 100;
    final day = DateTime.parse(p.priceDate);
    final url = _agentApi.debateUrl;
    return Holding(
      id: 'local-holding-${DateTime.now().microsecondsSinceEpoch}-$i',
      name: p.ticker,
      subtitle: p.name,
      assetClass: AssetClass.equity,
      value: value,
      invested: invested,
      valuationSource: ValuationSource.market,
      liquidity: Liquidity.days,
      lastPriced: DateTime(day.year, day.month, day.day),
      quantity: quantity,
      unit: 'shares',
      unitPrice: p.pricePkr,
      shariah: ShariahStatus.review,
      notes: 'From the starter plan ${_shortId(advice.adviceId)} (${riskLevelLabel(plan.riskLevel)}, as of '
          '${plan.asOf}), accepted ${Dates.long(_clock())}. Price PKR ${Money.group(p.pricePkr)} is the close '
          'of ${p.priceDate} from ${p.priceSource}, via the debate service${url == null ? '' : ' at $url'}. '
          '${p.lots} lot(s) of ${p.lotSize} share(s)'
          '${p.lotSizeAssumed ? ' (lot size assumed, not checked per ticker)' : ''}. '
          'Amount invested includes estimated fees of PKR ${Money.group(p.fees.totalPkr)}. '
          'Not bought yet: edit this holding with your real fills once you buy.',
      tags: [
        'Starter plan',
        if (p.lotSizeAssumed) 'Lot size assumed',
        if (!p.debated) 'Not yet debated',
      ],
      ticker: p.ticker,
    );
  }

  static String _shortId(String id) => id.length > 8 ? id.substring(0, 8) : id;

  /// Why [plan] cannot be accepted now, or null when it can.
  String? starterAcceptProblem(StarterPlan plan) {
    if (!starterFinished) return 'Wait for the checks to finish: the picks can still change.';
    if (_starterAcceptedPlanId != null) return 'You already accepted this plan.';
    if (!plan.recommended) {
      final why = plan.notRecommendedReason;
      return 'This plan is not recommended${why == null ? '' : ': $why'}.';
    }
    if (plan.picks.isEmpty) return 'This plan has no stocks to add.';
    return null;
  }

  /// Writes [plan] (the main plan or a variant of the current reply) to the
  /// account: one equity holding per pick, all or none, then the proposal
  /// and an activity entry. Optimistic: the holdings appear at once and are
  /// removed again, with [saveError] set, if the write fails. [variant] is
  /// `main`, `safer` or `riskier`, stored with the proposal.
  Future<bool> acceptStarterPlan(StarterPlan plan, {String variant = 'main'}) async {
    const failure = 'Could not add the starter portfolio.';
    final reply = _starterReply, request = _starterRequest, advice = _starterReply?.advice;
    if (reply == null || request == null || advice == null) return false;
    if (_refuse(starterAcceptProblem(plan), failure)) return false;
    final items = [for (final (i, p) in plan.picks.indexed) _holdingFromPick(p, plan, advice, i)];
    for (final h in items) {
      if (_refuse(holdingProblem(h), failure)) return false;
    }
    final total = items.fold<double>(0, (a, h) => a + h.value);
    final entry = _entry('$_who accepted a starter portfolio: ${items.length} PSX stocks worth '
        '${Money.pkr(total, compactStyle: false)} at the closes of ${plan.picks.first.priceDate} '
        '(${riskLevelLabel(plan.riskLevel)}${variant == 'main' ? '' : ', the $variant variant'})');
    _starterAcceptedPlanId = plan.planId;
    _holdings = [..._holdings, ...items];
    _activity.insert(0, entry);
    notifyListeners();
    late List<Holding> stored;
    final saved = await _persist(
      () async => stored = await _repository.addHoldings(items),
      rollback: () {
        _holdings = [for (final h in _holdings) if (!items.any((x) => identical(x, h))) h];
        _activity.remove(entry);
        if (_starterAcceptedPlanId == plan.planId) _starterAcceptedPlanId = null;
      },
      failure: failure,
    );
    if (!saved) return false;
    _swapStoredAll(items, stored);
    _saveSnapshotSoon();
    try {
      await _repository.saveProposal(SavedProposal(
        request: {...request.toJson(), 'accepted_variant': variant, 'accepted_plan_id': plan.planId},
        reply: reply.raw,
        accepted: true,
        acceptedAt: _clock(),
      ));
    } catch (e) {
      _noteFailure(e);
      _saveError = 'The starter portfolio was added, but the record of the proposal was not saved. ($e)';
      notifyListeners();
    }
    await _persistActivity(entry);
    return true;
  }

  /// After an all-or-none write, shows the stored copies in place of the
  /// optimistic ones.
  void _swapStoredAll(List<Holding> optimistic, List<Holding> stored) {
    if (stored.length != optimistic.length) return;
    _holdings = [
      for (final h in _holdings)
        if (optimistic.indexWhere((x) => identical(x, h)) case final i when i != -1) stored[i] else h,
    ];
    notifyListeners();
  }

  // PSX demo stocks (D21).

  LookupState _psxState = LookupState.idle;
  List<PsxDemoStock> _psxStocks = const [];
  int _psxRun = 0;

  LookupState get psxDemoState => _psxState;

  /// What "Load PSX demo stocks" would add, priced; empty until prepared.
  List<PsxDemoStock> get psxDemoStocks => List.unmodifiable(_psxStocks);

  /// How far back a backend close may be and still be used.
  static const Duration psxPriceWindow = Duration(days: 45);

  bool _holdsTicker(String ticker) => _holdings.any((h) =>
      h.assetClass == AssetClass.equity && (h.ticker == ticker || h.name.trim().toUpperCase() == ticker));

  /// The PSX demo stocks the account does not hold yet.
  List<Holding> get psxDemoCandidates => [
        for (final h in psxDemoHoldings)
          if (!_holdsTicker(h.name)) h,
      ];

  /// Prices every candidate: the newest close from the debate service when
  /// it answers (within [psxPriceWindow]), otherwise the demo data's value,
  /// labelled as demo and dated with the demo date.
  Future<void> preparePsxDemoStocks() async {
    final run = ++_psxRun;
    _psxState = LookupState.loading;
    _psxStocks = const [];
    _notify();
    final live = _agentApi.isLive && _agentApi.debateUrl != null;
    final start = _clock().subtract(psxPriceWindow);
    final stocks = await Future.wait([
      for (final h in psxDemoCandidates) _pricePsxStock(h, live: live, start: start),
    ]);
    if (run != _psxRun || _disposed) return;
    _psxStocks = stocks;
    _psxState = LookupState.ready;
    _notify();
  }

  Future<PsxDemoStock> _pricePsxStock(Holding h, {required bool live, required DateTime start}) async {
    PsxDemoStock demo(String reason) => PsxDemoStock(
          ticker: h.name,
          name: h.subtitle,
          quantity: h.quantity!,
          price: h.unitPrice!,
          priceDate: DateTime(kToday.year, kToday.month, kToday.day),
          source: 'Mizan demo data (a sample price, not a market quote)',
          fromBackend: false,
          fallbackReason: reason,
        );
    if (!live) return demo('No debate service is configured, so no market price was asked for.');
    try {
      final prices = await _agentApi.prices(h.name, start: start);
      final last = prices.latest;
      if (last == null || last.close <= 0) {
        return demo('The debate service has no close for ${h.name} since ${Dates.long(start)}.');
      }
      final day = DateTime.parse(last.date);
      return PsxDemoStock(
        ticker: h.name,
        name: h.subtitle,
        quantity: h.quantity!,
        price: last.close,
        priceDate: DateTime(day.year, day.month, day.day),
        source: [prices.source, if (prices.snapshot.isNotEmpty) 'snapshot ${prices.snapshot}'].join(', '),
        fromBackend: true,
      );
    } on MizanApiFailure catch (e) {
      return demo('The price could not be fetched: ${e.title}.');
    } catch (e) {
      return demo('The price could not be fetched ($e).');
    }
  }

  /// Adds the prepared PSX demo stocks to the account, all or none, with one
  /// activity entry. Optimistic with rollback, like every other write.
  Future<bool> addPsxDemoStocks() async {
    const failure = 'Could not add the PSX demo stocks.';
    final stocks = [for (final s in _psxStocks) if (!_holdsTicker(s.ticker)) s];
    if (_psxState != LookupState.ready || stocks.isEmpty) {
      _refuse('There are no PSX demo stocks left to add.', failure);
      return false;
    }
    final url = _agentApi.debateUrl;
    final items = [
      for (final (i, s) in stocks.indexed)
        Holding(
          id: 'local-holding-${DateTime.now().microsecondsSinceEpoch}-$i',
          name: s.ticker,
          subtitle: s.name,
          assetClass: AssetClass.equity,
          value: s.value,
          invested: s.value,
          valuationSource: s.fromBackend ? ValuationSource.market : ValuationSource.manual,
          liquidity: Liquidity.days,
          lastPriced: s.priceDate,
          quantity: s.quantity,
          unit: 'shares',
          unitPrice: s.price,
          shariah: ShariahStatus.review,
          notes: s.fromBackend
              ? 'PSX demo stock: a fixed quantity, priced at the close of ${formatDay(s.priceDate)} from '
                  '${s.source}, via the debate service${url == null ? '' : ' at $url'}. Not bought: a demo holding.'
              : 'PSX demo stock at a DEMO price from Mizan\'s sample data (dated ${formatDay(s.priceDate)}), '
                  'not a market quote. ${s.fallbackReason ?? ''} Not bought: a demo holding.',
          tags: ['PSX demo', if (!s.fromBackend) 'Demo price'],
          ticker: s.ticker,
        ),
    ];
    final priced = stocks.where((s) => s.fromBackend).length;
    final entry = _entry('$_who loaded ${items.length} PSX demo stocks ($priced priced by the debate '
        'service, ${items.length - priced} at demo prices)');
    _holdings = [..._holdings, ...items];
    _activity.insert(0, entry);
    notifyListeners();
    late List<Holding> stored;
    final saved = await _persist(
      () async => stored = await _repository.addHoldings(items),
      rollback: () {
        _holdings = [for (final h in _holdings) if (!items.any((x) => identical(x, h))) h];
        _activity.remove(entry);
      },
      failure: failure,
    );
    if (!saved) return false;
    _swapStoredAll(items, stored);
    _saveSnapshotSoon();
    await _persistActivity(entry);
    return true;
  }

  // --- totals -------------------------------------------------------------

  double get totalAssets => _holdings.fold(0.0, (s, h) => s + h.value);
  double get totalLiabilities => liabilities.fold(0.0, (s, l) => s + l.outstanding);
  double get netWorth => totalAssets - totalLiabilities;
  double get totalInvested => _holdings.fold(0.0, (s, h) => s + h.invested);
  double get totalGain => totalAssets - totalInvested;

  double get monthlyIncome => _holdings.fold(0.0, (s, h) => s + h.incomePerMonth);

  Map<AssetClass, double> get byAssetClass {
    final map = <AssetClass, double>{};
    for (final h in _holdings) {
      map[h.assetClass] = (map[h.assetClass] ?? 0) + h.value;
    }
    return map;
  }

  List<Holding> ofClass(AssetClass c) =>
      _holdings.where((h) => h.assetClass == c).toList()
        ..sort((a, b) => b.value.compareTo(a.value));

  Holding? holdingById(String id) {
    for (final h in _holdings) {
      if (h.id == id) return h;
    }
    return null;
  }

  /// Value reachable within a working week without a penalty. The number that
  /// actually matters in an emergency, and the one a plot-heavy Pakistani
  /// balance sheet quietly fails.
  double get liquidWithinAWeek => _holdings
      .where((h) => h.liquidity == Liquidity.instant || h.liquidity == Liquidity.days)
      .fold(0.0, (s, h) => s + h.value);

  double get propertyShare {
    final p = byAssetClass[AssetClass.property] ?? 0;
    return totalAssets == 0 ? 0 : p / totalAssets * 100;
  }

  /// Holdings whose recorded value is old enough to distort everything
  /// downstream. Property is the usual culprit.
  List<Holding> stale({int days = 60}) => _holdings
      .where((h) =>
          (h.valuationSource == ValuationSource.manual ||
              h.valuationSource == ValuationSource.estimated) &&
          h.stalenessDays(today) >= days)
      .toList()
    ..sort((a, b) => b.stalenessDays(today).compareTo(a.stalenessDays(today)));

  List<Holding> get screenFailures => _holdings
      .where((h) =>
          h.shariah == ShariahStatus.nonCompliant || h.shariah == ShariahStatus.review)
      .toList();

  // --- zakat --------------------------------------------------------------

  double get nisab {
    final r = effectiveRates;
    return nisabBasis == NisabBasis.silver ? r.nisabSilver : r.nisabGold;
  }

  /// Whether [nisab] comes from a sample metal price rather than the user's.
  bool get nisabIsSample => effectiveRates.metalFor(nisabBasis).isSample;

  /// One sentence on whose price [nisab] uses, for the zakat page and the
  /// Overview outside demo mode.
  String get nisabSourceNote {
    final metal = nisabBasis == NisabBasis.silver ? 'silver' : 'gold';
    if (nisabIsSample) return 'Nisab from a sample $metal rate, not yours.';
    final when = effectiveRates.updatedAt;
    return 'Nisab from your $metal rate${when == null ? '' : ' of ${Dates.long(when)}'}.';
  }

  /// Zakatable assets less debts falling due inside the year.
  double get zakatBase {
    final assets = _holdings.where((h) => h.zakatable).fold(0.0, (s, h) => s + h.value);
    final deductible =
        liabilities.where((l) => l.zakatDeductible).fold(0.0, (s, l) => s + l.outstanding);
    return (assets - deductible).clamp(0, double.infinity);
  }

  bool get zakatDue => zakatBase >= nisab;
  double get zakatPayable => zakatDue ? zakatBase * 0.025 : 0;

  /// Zakat is owed on a lunar year, so the Gregorian date drifts ~11 days
  /// earlier each year. Hard-coded for the demo.
  ///
  /// The user's own hawl date cannot be entered yet, so outside demo mode
  /// this is the demo date carried forward a lunar year (354 days) at a time
  /// until it is not in the past, and pages label it a sample date
  /// ([zakatDateIsSample]).
  DateTime get zakatDate {
    var d = DateTime(2026, 10, 21);
    if (isDemoMode) return d;
    final t = today;
    final start = DateTime(t.year, t.month, t.day);
    while (d.isBefore(start)) {
      d = d.add(const Duration(days: 354));
    }
    return d;
  }

  bool get zakatDateIsSample => !isDemoMode;

  /// Demo mode counts from the demo clock exactly as before; saved data
  /// counts whole days from the start of today.
  int get daysToZakat {
    final t = today;
    return zakatDate.difference(isDemoMode ? t : DateTime(t.year, t.month, t.day)).inDays;
  }

  // --- signals ------------------------------------------------------------

  List<Signal> get pendingSignals => _signals
      .where((s) => s.status == SignalStatus.pending || s.status == SignalStatus.needsInput)
      .toList();

  int get pendingCount => pendingSignals.length;

  double get portfolioAffectingPending => pendingSignals
      .where((s) => s.kind != SignalKind.expense)
      .fold(0.0, (s, sig) => s + sig.amount);

  /// Confirming a signal is the one place the demo genuinely mutates state:
  /// the holding moves, the totals move, and the entry lands in the audit log.
  void confirmSignal(String id) {
    final i = _signals.indexWhere((s) => s.id == id);
    if (i == -1) return;
    final sig = _signals[i];
    if (sig.status == SignalStatus.confirmed) return;

    _signals[i] = sig.copyWith(status: SignalStatus.confirmed);
    _applyToPortfolio(sig);
    _logSessionOnly('$_who confirmed "${sig.title}" · ${sig.sender}');
    notifyListeners();
  }

  void ignoreSignal(String id) {
    final i = _signals.indexWhere((s) => s.id == id);
    if (i == -1) return;
    _signals[i] = _signals[i].copyWith(status: SignalStatus.ignored);
    _logSessionOnly('$_who dismissed "${_signals[i].title}"');
    notifyListeners();
  }

  /// The "not now" path for an auto-log prompt: we didn't apply it anywhere,
  /// because declining means "don't guess where this goes," not "guess wrong."
  /// It stays visible in the Inbox under Miscellaneous rather than vanishing.
  void logAsMiscellaneous(String id) {
    final i = _signals.indexWhere((s) => s.id == id);
    if (i == -1) return;
    _signals[i] = _signals[i].copyWith(status: SignalStatus.miscellaneous);
    _logSessionOnly('$_who filed "${_signals[i].title}" under Miscellaneous');
    notifyListeners();
  }

  void resetSignal(String id) {
    final i = _signals.indexWhere((s) => s.id == id);
    if (i == -1) return;
    final original = demoSignals.firstWhere((s) => s.id == id);
    final wasConfirmed = _signals[i].status == SignalStatus.confirmed;
    if (wasConfirmed) _reverseFromPortfolio(_signals[i]);
    _signals[i] = original;
    notifyListeners();
  }

  void confirmAllHighConfidence() {
    for (final s in pendingSignals.toList()) {
      if (s.confidence >= 0.9 && s.kind != SignalKind.expense) confirmSignal(s.id);
    }
  }

  void _applyToPortfolio(Signal sig) => _adjust(sig, 1);
  void _reverseFromPortfolio(Signal sig) => _adjust(sig, -1);

  void _adjust(Signal sig, int direction) {
    final targetId = sig.targetHoldingId;
    if (targetId == null) return;
    final i = _holdings.indexWhere((h) => h.id == targetId);
    if (i == -1) return;
    final h = _holdings[i];

    switch (sig.kind) {
      case SignalKind.buy:
      case SignalKind.contribution:
        _holdings[i] = h.copyWith(
          value: h.value + sig.amount * direction,
          lastPriced: today,
        );
      case SignalKind.valuation:
        // A valuation restates rather than adds, and it downgrades the holding
        // to an explicit estimate so the UI can keep saying so.
        _holdings[i] = h.copyWith(
          value: direction == 1 ? 17900000 : h.value,
          lastPriced: direction == 1 ? today : h.lastPriced,
          valuationSource: ValuationSource.estimated,
        );
      case SignalKind.income:
        // Income lands in the account it was credited to, which for most
        // signals is the holding itself.
        _holdings[i] = h.copyWith(
          value: h.value + sig.amount * direction,
          lastPriced: today,
        );
      case SignalKind.sell:
        _holdings[i] = h.copyWith(value: h.value - sig.amount * direction, lastPriced: today);
      case SignalKind.transfer:
      case SignalKind.expense:
        break;
    }
  }

  /// Inbox signals are demo data (D2), so what they do to the portfolio is
  /// not saved, and neither is their audit line: the saved log should only
  /// describe changes that were saved.
  void _logSessionOnly(String message) => _activity.insert(0, _entry(message));

  /// Manual entry — the base option, not the fallback. A user who never grants
  /// SMS access must still be able to run their whole financial life here.
  ///
  /// Optimistic: the holding appears at once and is removed again, with
  /// [saveError] set, if the save fails. Once saved it is swapped for the
  /// stored copy, whose id is the one the database assigned. Returns whether
  /// it was saved.
  Future<bool> addManualHolding(Holding h) => _addItem(
        item: h,
        list: () => _holdings,
        setList: (l) => _holdings = l,
        save: _repository.addHolding,
        affectsTotals: true,
        problem: holdingProblem(h),
        message: '$_who added "${h.name}" manually',
        failure: 'Could not save "${h.name}".',
      );

  /// Replaces the holding with the same id (an edit from the holding form).
  Future<bool> updateHolding(Holding h) => _updateItem(
        next: h,
        idOf: (x) => x.id,
        list: () => _holdings,
        setList: (l) => _holdings = l,
        save: _repository.updateHolding,
        affectsTotals: true,
        problem: holdingProblem(h),
        message: '$_who edited "${h.name}"',
        failure: 'Could not save your changes to "${h.name}".',
      );

  Future<bool> deleteHolding(String id) => _deleteItem(
        id: id,
        idOf: (x) => x.id,
        list: () => _holdings,
        setList: (l) => _holdings = l,
        delete: _repository.deleteHolding,
        affectsTotals: true,
        message: (h) => '$_who deleted "${h.name}"',
        failure: (h) => 'Could not delete "${h.name}".',
      );

  Future<bool> addLiability(Liability l) => _addItem(
        item: l,
        list: () => _liabilities,
        setList: (x) => _liabilities = x,
        save: _repository.addLiability,
        affectsTotals: true,
        problem: liabilityProblem(l),
        message: '$_who added the liability "${l.name}"',
        failure: 'Could not save "${l.name}".',
      );

  Future<bool> updateLiability(Liability l) => _updateItem(
        next: l,
        idOf: (x) => x.id,
        list: () => _liabilities,
        setList: (x) => _liabilities = x,
        save: _repository.updateLiability,
        affectsTotals: true,
        problem: liabilityProblem(l),
        message: '$_who edited the liability "${l.name}"',
        failure: 'Could not save your changes to "${l.name}".',
      );

  Future<bool> deleteLiability(String id) => _deleteItem(
        id: id,
        idOf: (x) => x.id,
        list: () => _liabilities,
        setList: (x) => _liabilities = x,
        delete: _repository.deleteLiability,
        affectsTotals: true,
        message: (l) => '$_who deleted the liability "${l.name}"',
        failure: (l) => 'Could not delete "${l.name}".',
      );

  Future<bool> addGoal(Goal g) => _addItem(
        item: g,
        list: () => _goals,
        setList: (x) => _goals = x,
        save: _repository.addGoal,
        problem: goalProblem(g),
        message: '$_who added the goal "${g.name}"',
        failure: 'Could not save "${g.name}".',
      );

  Future<bool> updateGoal(Goal g) => _updateItem(
        next: g,
        idOf: (x) => x.id,
        list: () => _goals,
        setList: (x) => _goals = x,
        save: _repository.updateGoal,
        problem: goalProblem(g),
        message: '$_who edited the goal "${g.name}"',
        failure: 'Could not save your changes to "${g.name}".',
      );

  Future<bool> deleteGoal(String id) => _deleteItem(
        id: id,
        idOf: (x) => x.id,
        list: () => _goals,
        setList: (x) => _goals = x,
        delete: _repository.deleteGoal,
        message: (g) => '$_who deleted the goal "${g.name}"',
        failure: (g) => 'Could not delete "${g.name}".',
      );

  Future<bool> addCommittee(Committee c) => _addItem(
        item: c,
        list: () => _committees,
        setList: (x) => _committees = x,
        save: _repository.addCommittee,
        problem: committeeProblem(c),
        message: '$_who added the committee "${c.name}"',
        failure: 'Could not save "${c.name}".',
      );

  Future<bool> updateCommittee(Committee c) => _updateItem(
        next: c,
        idOf: (x) => x.id,
        list: () => _committees,
        setList: (x) => _committees = x,
        save: _repository.updateCommittee,
        problem: committeeProblem(c),
        message: '$_who edited the committee "${c.name}"',
        failure: 'Could not save your changes to "${c.name}".',
      );

  Future<bool> deleteCommittee(String id) => _deleteItem(
        id: id,
        idOf: (x) => x.id,
        list: () => _committees,
        setList: (x) => _committees = x,
        delete: _repository.deleteCommittee,
        message: (c) => '$_who deleted the committee "${c.name}"',
        failure: (c) => 'Could not delete "${c.name}".',
      );

  // The three shapes of an optimistic list write. Each changes the list and
  // the activity log at once, saves, and on failure undoes both and sets
  // [saveError]. A model that breaks a database rule (`problem`) is refused
  // before anything changes. The activity entry is saved after the change.

  Future<bool> _addItem<T>({
    required T item,
    required List<T> Function() list,
    required void Function(List<T>) setList,
    required Future<T> Function(T) save,
    required String? problem,
    required String message,
    required String failure,
    bool affectsTotals = false,
  }) async {
    if (_refuse(problem, failure)) return false;
    final entry = _entry(message);
    setList([...list(), item]);
    _activity.insert(0, entry);
    notifyListeners();
    late T stored;
    final saved = await _persist(
      () async => stored = await save(item),
      rollback: () {
        setList([for (final x in list()) if (!identical(x, item)) x]);
        _activity.remove(entry);
      },
      failure: failure,
    );
    if (!saved) return false;
    _swapStored(item, stored, list, setList);
    if (affectsTotals) _saveSnapshotSoon();
    await _persistActivity(entry);
    return true;
  }

  Future<bool> _updateItem<T>({
    required T next,
    required String Function(T) idOf,
    required List<T> Function() list,
    required void Function(List<T>) setList,
    required Future<T> Function(T) save,
    required String? problem,
    required String message,
    required String failure,
    bool affectsTotals = false,
  }) async {
    if (_refuse(problem, failure)) return false;
    final i = list().indexWhere((x) => idOf(x) == idOf(next));
    if (i == -1) {
      _refuse('It is no longer in your portfolio.', failure);
      return false;
    }
    final previous = list()[i];
    final entry = _entry(message);
    setList([...list()]..[i] = next);
    _activity.insert(0, entry);
    notifyListeners();
    late T stored;
    final saved = await _persist(
      () async => stored = await save(next),
      rollback: () {
        final j = list().indexWhere((x) => identical(x, next));
        if (j != -1) setList([...list()]..[j] = previous);
        _activity.remove(entry);
      },
      failure: failure,
    );
    if (!saved) return false;
    _swapStored(next, stored, list, setList);
    if (affectsTotals) _saveSnapshotSoon();
    await _persistActivity(entry);
    return true;
  }

  Future<bool> _deleteItem<T>({
    required String id,
    required String Function(T) idOf,
    required List<T> Function() list,
    required void Function(List<T>) setList,
    required Future<void> Function(String) delete,
    required String Function(T) message,
    required String Function(T) failure,
    bool affectsTotals = false,
  }) async {
    final i = list().indexWhere((x) => idOf(x) == id);
    if (i == -1) return false;
    final removed = list()[i];
    final entry = _entry(message(removed));
    setList([for (final x in list()) if (!identical(x, removed)) x]);
    _activity.insert(0, entry);
    notifyListeners();
    final saved = await _persist(
      () => delete(id),
      rollback: () {
        // Back where it was, unless something already put it back.
        if (!list().any((x) => idOf(x) == id)) {
          setList([...list()]..insert(i.clamp(0, list().length), removed));
        }
        _activity.remove(entry);
      },
      failure: failure(removed),
    );
    if (saved) {
      if (affectsTotals) _saveSnapshotSoon();
      await _persistActivity(entry);
    }
    return saved;
  }

  /// Sets [saveError] for a change that cannot be saved; true when refused.
  bool _refuse(String? problem, String failure) {
    if (problem == null) return false;
    _saveError = '$failure $problem';
    notifyListeners();
    return true;
  }

  /// After a save, shows the stored copy (with the database id) in place of
  /// the optimistic one.
  void _swapStored<T>(
      T optimistic, T stored, List<T> Function() list, void Function(List<T>) setList) {
    if (identical(stored, optimistic)) return;
    setList([for (final x in list()) identical(x, optimistic) ? stored : x]);
    notifyListeners();
  }

  Future<void> revalue(String holdingId, double newValue) async {
    final i = _holdings.indexWhere((h) => h.id == holdingId);
    if (i == -1) return;
    final previous = _holdings[i];
    final next = previous.copyWith(
      value: newValue,
      lastPriced: today,
      valuationSource: ValuationSource.manual,
    );
    final entry = _entry('$_who revalued "${previous.name}"');
    _holdings[i] = next;
    _activity.insert(0, entry);
    notifyListeners();
    final saved = await _persist(
      () => _repository.updateHolding(next),
      rollback: () {
        final j = _holdings.indexWhere((h) => identical(h, next));
        if (j != -1) _holdings[j] = previous;
        _activity.remove(entry);
      },
      failure: 'Could not save the new value of "${previous.name}".',
    );
    if (saved) {
      _saveSnapshotSoon();
      await _persistActivity(entry);
    }
  }

  // --- settings -----------------------------------------------------------
  //
  // Each setter changes state at once and saves the whole profile; a failed
  // save puts the old value back and sets [saveError].

  Future<void> setExplanationMode(ExplanationMode m) =>
      _saveProfile(_profile.copyWith(explanationMode: m), 'the explanation setting');

  Future<void> setCaptureMode(CaptureMode m) =>
      _saveProfile(_profile.copyWith(captureMode: m), 'the capture setting');

  Future<void> setNisabBasis(NisabBasis b) =>
      _saveProfile(_profile.copyWith(nisabBasis: b), 'the nisab basis');

  Future<void> setIslamicOnly(bool v) =>
      _saveProfile(_profile.copyWith(islamicOnly: v), 'the Islamic-only setting');

  Future<void> setFiler(bool v) => _saveProfile(_profile.copyWith(isFiler: v), 'your filer status');

  Future<void> setViewDensity(ViewDensity d) =>
      _saveProfile(_profile.copyWith(viewDensity: d), 'the view density');

  /// Saves "My rates" (D10) as a whole: a null clears that rate, so the
  /// sample is used again. Dated with [today] unless every rate is cleared.
  /// Optimistic like the other settings: a failed save puts the previous
  /// rates back and sets [saveError]. Refused (with [saveError]) when a rate
  /// breaks the database rules. Returns whether it was saved.
  Future<bool> saveRates({
    required double? goldPerTola,
    required double? silverPerTola,
    required double? usdPkr,
    required double? policyRate,
  }) async {
    const failure = 'Could not save your rates.';
    final none = [goldPerTola, silverPerTola, usdPkr, policyRate].every((r) => r == null);
    final next = _profile.withRates(
      goldPerTola: goldPerTola,
      silverPerTola: silverPerTola,
      usdPkr: usdPkr,
      policyRate: policyRate,
      ratesUpdatedAt: none ? null : today,
    );
    if (_refuse(profileProblem(next), failure)) return false;
    final previous = _profile;
    _profile = next;
    notifyListeners();
    return _persist(
      () => _repository.saveRates(next),
      // Put the old rates back without undoing a setting changed meanwhile,
      // unless the rates have been changed again since.
      rollback: () {
        if (_sameRates(_profile, next)) {
          _profile = _profile.withRates(
            goldPerTola: previous.goldPerTola,
            silverPerTola: previous.silverPerTola,
            usdPkr: previous.usdPkr,
            policyRate: previous.policyRate,
            ratesUpdatedAt: previous.ratesUpdatedAt,
          );
        }
      },
      failure: failure,
    );
  }

  static bool _sameRates(UserProfile a, UserProfile b) =>
      a.goldPerTola == b.goldPerTola &&
      a.silverPerTola == b.silverPerTola &&
      a.usdPkr == b.usdPkr &&
      a.policyRate == b.policyRate &&
      a.ratesUpdatedAt == b.ratesUpdatedAt;

  /// Called once onboarding (or a retake) finishes. The auto-log prompt only
  /// arms on the *first* completion — a retake shouldn't re-surface a popup
  /// for signals the user has likely already dealt with.
  ///
  /// [islamicOnly] is the onboarding Shariah answer; passing it here saves
  /// both in one profile write, so two writes cannot land out of order.
  ///
  /// The prompts offer demo Inbox signals (D2), so they only arm in demo
  /// mode: on saved data they would claim to add entries that are not saved.
  ///
  /// [investor] (the answers after the risk questions, D18) is saved with its
  /// own write right after, so the risk profile reaches the server first.
  Future<void> completeOnboarding(RiskProfile profile, {bool? islamicOnly, InvestorProfile? investor}) async {
    if (_profile.riskProfile == null && isDemoMode) _autoLogPromptPending = true;
    final first = _saveProfile(
      _profile.copyWith(riskProfile: profile, islamicOnly: islamicOnly),
      'your risk profile',
    );
    final second = investor == null ? null : saveInvestor(investor);
    await first;
    if (second != null) await second;
  }

  /// Consumes the one-shot flag that tells the dashboard to show the auto-log
  /// popups. Returns true at most once per session.
  bool consumeAutoLogPrompt() {
    if (!_autoLogPromptPending) return false;
    _autoLogPromptPending = false;
    return true;
  }

  /// Demo mode only (D8): puts the portfolio back to the demo dataset and
  /// every signal back in the inbox. Settings are kept. Does nothing against
  /// a real repository.
  void resetDemo() {
    final repo = _repository;
    if (repo is! DemoRepository) return;
    repo.resetPortfolio();
    _apply(repo.snapshot);
    _signals = List.of(demoSignals);
    notifyListeners();
  }
}

/// Plain InheritedNotifier — no package dependency, one rebuild path, and it
/// keeps the web bundle small.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing from the widget tree');
    return scope!.notifier!;
  }

  /// Read without subscribing — for callbacks that only write.
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing from the widget tree');
    return scope!.notifier!;
  }
}

extension AppStateContext on BuildContext {
  AppState get app => AppScope.of(this);
}

/// A question for the analysis bar, sent over from Market data. [run] means
/// the bar should start it at once (the user pressed "Send to analysis").
class AnalysisDraft {
  const AnalysisDraft({required this.text, this.ticker, this.asOf, this.run = false});

  final String text;
  final String? ticker;
  final DateTime? asOf;
  final bool run;
}
