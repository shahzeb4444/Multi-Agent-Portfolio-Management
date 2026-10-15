import 'package:flutter/widgets.dart';

import '../data/demo_data.dart';
import '../models/models.dart';

/// How much of the machinery the user wants to see.
///
/// This is the product answer to the faithfulness question. Most people want an
/// answer. Some people — and every auditor — want to see what produced it. We
/// refuse to make that a hidden developer setting: it is a first-class toggle
/// that persists across the whole app.
enum ExplanationMode {
  answer('Answer', 'Just the decision and the reasons behind it'),
  reasoning('Show working', 'Full agent transcript, evidence and the audit trail');

  const ExplanationMode(this.label, this.blurb);

  final String label;
  final String blurb;
}

enum CaptureMode {
  manual('Manual only', 'Nothing is read automatically. You enter every entry yourself.'),
  review('Auto-capture, always review', 'We parse and propose; nothing changes until you confirm.'),
  trusted('Auto-confirm trusted sources', 'High-confidence entries from senders you have '
      'confirmed before are applied automatically.');

  const CaptureMode(this.label, this.blurb);

  final String label;
  final String blurb;
}

/// Nisab basis — silver captures more people, gold is the more lenient reading.
enum NisabBasis { silver, gold }

/// How much risk a person can actually stomach, set once at onboarding and
/// retakeable from Settings. This is a framing lens for the agents' reasoning,
/// not a rewrite of it — the demo debate content stays what it is, but the
/// app is honest with the user about which lens it was written from.
enum RiskProfile {
  conservative(
    'Conservative',
    'Capital protection first. Expect the agents to lean toward hold and trim, '
        'and to flag concentration and illiquidity harder than they would for '
        'someone chasing growth.',
  ),
  balanced(
    'Balanced',
    'Growth with guardrails — the default lens most of this demo is written from.',
  ),
  growth(
    'Growth-seeking',
    'Comfortable riding out volatility for a higher expected return. The agents '
        'will still flag real risk — Shariah, liquidity, zakat — but won\'t soften '
        'a buy call just because it\'s a big swing.',
  );

  const RiskProfile(this.label, this.blurb);

  final String label;
  final String blurb;
}

/// How much of the dashboard shows up unasked. Simple is the right default for
/// someone who just met the product; Detailed is one tap away and nothing is
/// ever deleted, only deferred.
enum ViewDensity {
  simple('Simple', 'Just what needs a decision — net worth, allocation, the top few things to look at.'),
  detailed('Detailed', 'Every panel: liquidity, the market rail, the full insight grid, session activity.');

  const ViewDensity(this.label, this.blurb);

  final String label;
  final String blurb;
}

class AppState extends ChangeNotifier {
  AppState()
      : _holdings = List.of(demoHoldings),
        _signals = List.of(demoSignals);

  List<Holding> _holdings;
  List<Signal> _signals;

  ExplanationMode _explanationMode = ExplanationMode.answer;
  CaptureMode _captureMode = CaptureMode.review;
  NisabBasis _nisabBasis = NisabBasis.silver;
  bool _islamicOnly = true;
  bool _isFiler = Persona.isFiler;

  RiskProfile? _riskProfile;
  ViewDensity _viewDensity = ViewDensity.simple;
  bool _autoLogPromptPending = false;
  bool _authenticated = false;

  final List<String> _activity = [];

  List<Holding> get holdings => List.unmodifiable(_holdings);
  List<Signal> get signals => List.unmodifiable(_signals);
  List<Liability> get liabilities => demoLiabilities;

  ExplanationMode get explanationMode => _explanationMode;
  CaptureMode get captureMode => _captureMode;
  NisabBasis get nisabBasis => _nisabBasis;
  bool get islamicOnly => _islamicOnly;
  bool get isFiler => _isFiler;
  List<String> get activity => List.unmodifiable(_activity);

  /// Null until onboarding (or a retake) has run at least once this session.
  RiskProfile? get riskProfile => _riskProfile;
  ViewDensity get viewDensity => _viewDensity;

  /// False until the MFA step has been cleared once this session.
  bool get isAuthenticated => _authenticated;

  void completeAuthentication() {
    if (_authenticated) return;
    _authenticated = true;
    notifyListeners();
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
          h.stalenessDays(kToday) >= days)
      .toList()
    ..sort((a, b) => b.stalenessDays(kToday).compareTo(a.stalenessDays(kToday)));

  List<Holding> get screenFailures => _holdings
      .where((h) =>
          h.shariah == ShariahStatus.nonCompliant || h.shariah == ShariahStatus.review)
      .toList();

  // --- zakat --------------------------------------------------------------

  double get nisab => _nisabBasis == NisabBasis.silver ? Rates.nisabSilver : Rates.nisabGold;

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
  DateTime get zakatDate => DateTime(2026, 10, 21);
  int get daysToZakat => zakatDate.difference(kToday).inDays;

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
    _activity.insert(0, '${Persona.initials} confirmed "${sig.title}" · ${sig.sender}');
    notifyListeners();
  }

  void ignoreSignal(String id) {
    final i = _signals.indexWhere((s) => s.id == id);
    if (i == -1) return;
    _signals[i] = _signals[i].copyWith(status: SignalStatus.ignored);
    _activity.insert(0, '${Persona.initials} dismissed "${_signals[i].title}"');
    notifyListeners();
  }

  /// The "not now" path for an auto-log prompt: we didn't apply it anywhere,
  /// because declining means "don't guess where this goes," not "guess wrong."
  /// It stays visible in the Inbox under Miscellaneous rather than vanishing.
  void logAsMiscellaneous(String id) {
    final i = _signals.indexWhere((s) => s.id == id);
    if (i == -1) return;
    _signals[i] = _signals[i].copyWith(status: SignalStatus.miscellaneous);
    _activity.insert(0, '${Persona.initials} filed "${_signals[i].title}" under Miscellaneous');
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
          lastPriced: kToday,
        );
      case SignalKind.valuation:
        // A valuation restates rather than adds, and it downgrades the holding
        // to an explicit estimate so the UI can keep saying so.
        _holdings[i] = h.copyWith(
          value: direction == 1 ? 17900000 : h.value,
          lastPriced: direction == 1 ? kToday : h.lastPriced,
          valuationSource: ValuationSource.estimated,
        );
      case SignalKind.income:
        // Income lands in the account it was credited to, which for most
        // signals is the holding itself.
        _holdings[i] = h.copyWith(
          value: h.value + sig.amount * direction,
          lastPriced: kToday,
        );
      case SignalKind.sell:
        _holdings[i] = h.copyWith(value: h.value - sig.amount * direction, lastPriced: kToday);
      case SignalKind.transfer:
      case SignalKind.expense:
        break;
    }
  }

  /// Manual entry — the base option, not the fallback. A user who never grants
  /// SMS access must still be able to run their whole financial life here.
  void addManualHolding(Holding h) {
    _holdings = [..._holdings, h];
    _activity.insert(0, '${Persona.initials} added "${h.name}" manually');
    notifyListeners();
  }

  void revalue(String holdingId, double newValue) {
    final i = _holdings.indexWhere((h) => h.id == holdingId);
    if (i == -1) return;
    _holdings[i] = _holdings[i].copyWith(
      value: newValue,
      lastPriced: kToday,
      valuationSource: ValuationSource.manual,
    );
    _activity.insert(0, '${Persona.initials} revalued "${_holdings[i].name}"');
    notifyListeners();
  }

  // --- settings -----------------------------------------------------------

  void setExplanationMode(ExplanationMode m) {
    if (_explanationMode == m) return;
    _explanationMode = m;
    notifyListeners();
  }

  void setCaptureMode(CaptureMode m) {
    _captureMode = m;
    notifyListeners();
  }

  void setNisabBasis(NisabBasis b) {
    _nisabBasis = b;
    notifyListeners();
  }

  void setIslamicOnly(bool v) {
    _islamicOnly = v;
    notifyListeners();
  }

  void setFiler(bool v) {
    _isFiler = v;
    notifyListeners();
  }

  void setViewDensity(ViewDensity d) {
    if (_viewDensity == d) return;
    _viewDensity = d;
    notifyListeners();
  }

  /// Called once onboarding (or a retake) finishes. The auto-log prompt only
  /// arms on the *first* completion — a retake shouldn't re-surface a popup
  /// for signals the user has likely already dealt with.
  void completeOnboarding(RiskProfile profile) {
    final first = _riskProfile == null;
    _riskProfile = profile;
    if (first) _autoLogPromptPending = true;
    notifyListeners();
  }

  /// Consumes the one-shot flag that tells the dashboard to show the auto-log
  /// popups. Returns true at most once per session.
  bool consumeAutoLogPrompt() {
    if (!_autoLogPromptPending) return false;
    _autoLogPromptPending = false;
    return true;
  }

  void resetDemo() {
    _holdings = List.of(demoHoldings);
    _signals = List.of(demoSignals);
    _activity.clear();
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
