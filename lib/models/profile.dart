import 'package:flutter/foundation.dart';

/// ---------------------------------------------------------------------------
/// Profile and preferences
///
/// One row per user in the `profiles` table (see docs/data-model.md, D6, D7).
/// The enums live here rather than in `app_state.dart` so the repository layer
/// can use them without importing the state holder; `app_state.dart` re-exports
/// this file, so existing imports keep working.
/// ---------------------------------------------------------------------------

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

/// The investor answers asked after the risk questions (plan F1, D18). Each
/// enum's [id] is the value stored in `profiles` and sent to the backend's
/// `POST /advise/starter` (trader D49).
enum InvestGoal {
  growth('growth', 'Growth', 'Grow the money over time; I accept bigger swings.'),
  income('income', 'Income', 'Regular dividends matter more to me than growth.'),
  stability('stability', 'Stability', 'Small swings; a steady ride matters most.'),
  preserve('preserve', 'Preserve', 'Keep what I have; avoid big losses first.');

  const InvestGoal(this.id, this.label, this.blurb);

  final String id;
  final String label;
  final String blurb;

  static InvestGoal? fromId(Object? id) {
    for (final g in values) {
      if (g.id == id) return g;
    }
    return null;
  }
}

enum InvestHorizon {
  underOneYear('under_1y', 'Under 1 year', 'I may need this money within a year.'),
  oneToThree('1_3y', '1 to 3 years', 'A plan for the next few years.'),
  threePlus('3y_plus', '3 years or more', 'Money I can leave invested for a while.');

  const InvestHorizon(this.id, this.label, this.blurb);

  final String id;
  final String label;
  final String blurb;

  static InvestHorizon? fromId(Object? id) {
    for (final h in values) {
      if (h.id == id) return h;
    }
    return null;
  }
}

enum InvestExperience {
  beginner('beginner', 'Beginner', 'New to buying shares myself.'),
  intermediate('intermediate', 'Intermediate', 'I have bought shares and follow the market a little.'),
  expert('expert', 'Expert', 'I trade regularly and know PSX lots, fees and settlement.');

  const InvestExperience(this.id, this.label, this.blurb);

  final String id;
  final String label;
  final String blurb;

  static InvestExperience? fromId(Object? id) {
    for (final e in values) {
      if (e.id == id) return e;
    }
    return null;
  }
}

/// The investor answers on `profiles` (migration 000006): goal, horizon,
/// amount to invest, monthly top-up and experience. Every field is optional:
/// null means "not answered" (skipped, or onboarding finished before F1).
@immutable
class InvestorProfile {
  const InvestorProfile({this.goal, this.horizon, this.investableAmount, this.monthlyTopup, this.experience});

  final InvestGoal? goal;
  final InvestHorizon? horizon;

  /// PKR to invest now; `> 0` when set.
  final double? investableAmount;

  /// PKR added each month; `>= 0` when set.
  final double? monthlyTopup;
  final InvestExperience? experience;

  bool get isEmpty =>
      goal == null && horizon == null && investableAmount == null && monthlyTopup == null && experience == null;

  /// What a starter request needs: every answer except the top-up.
  bool get readyForStarter =>
      goal != null && horizon != null && experience != null && (investableAmount ?? 0) > 0;

  @override
  bool operator ==(Object other) =>
      other is InvestorProfile &&
      other.goal == goal &&
      other.horizon == horizon &&
      other.investableAmount == investableAmount &&
      other.monthlyTopup == monthlyTopup &&
      other.experience == experience;

  @override
  int get hashCode => Object.hash(goal, horizon, investableAmount, monthlyTopup, experience);
}

/// The saved settings for one user. Display name and city are not here yet:
/// nothing in the app edits them, and the demo persona stays in `Persona`.
///
/// The four rates are the user's own "My rates" (D10). Null means not set:
/// the app then uses the sample value from `Rates` and labels it so.
@immutable
class UserProfile {
  const UserProfile({
    this.explanationMode = ExplanationMode.answer,
    this.captureMode = CaptureMode.review,
    this.nisabBasis = NisabBasis.silver,
    this.islamicOnly = true,
    this.isFiler = false,
    this.riskProfile,
    this.viewDensity = ViewDensity.simple,
    this.goldPerTola,
    this.silverPerTola,
    this.usdPkr,
    this.policyRate,
    this.ratesUpdatedAt,
    this.investor = const InvestorProfile(),
  });

  final ExplanationMode explanationMode;
  final CaptureMode captureMode;
  final NisabBasis nisabBasis;
  final bool islamicOnly;
  final bool isFiler;

  /// Null until onboarding has run at least once.
  final RiskProfile? riskProfile;
  final ViewDensity viewDensity;

  /// PKR per tola.
  final double? goldPerTola;
  final double? silverPerTola;
  final double? usdPkr;

  /// SBP policy rate, percent.
  final double? policyRate;

  /// When the user last saved "My rates"; null if never.
  final DateTime? ratesUpdatedAt;

  /// The investor answers (D18), saved on their own like the rates.
  final InvestorProfile investor;

  /// The profile with the investor answers replaced as a whole.
  UserProfile withInvestor(InvestorProfile investor) => UserProfile(
        explanationMode: explanationMode,
        captureMode: captureMode,
        nisabBasis: nisabBasis,
        islamicOnly: islamicOnly,
        isFiler: isFiler,
        riskProfile: riskProfile,
        viewDensity: viewDensity,
        goldPerTola: goldPerTola,
        silverPerTola: silverPerTola,
        usdPkr: usdPkr,
        policyRate: policyRate,
        ratesUpdatedAt: ratesUpdatedAt,
        investor: investor,
      );

  /// The profile with "My rates" replaced as a whole (a null clears a rate).
  UserProfile withRates({
    required double? goldPerTola,
    required double? silverPerTola,
    required double? usdPkr,
    required double? policyRate,
    required DateTime? ratesUpdatedAt,
  }) =>
      UserProfile(
        explanationMode: explanationMode,
        captureMode: captureMode,
        nisabBasis: nisabBasis,
        islamicOnly: islamicOnly,
        isFiler: isFiler,
        riskProfile: riskProfile,
        viewDensity: viewDensity,
        goldPerTola: goldPerTola,
        silverPerTola: silverPerTola,
        usdPkr: usdPkr,
        policyRate: policyRate,
        ratesUpdatedAt: ratesUpdatedAt,
        investor: investor,
      );

  UserProfile copyWith({
    ExplanationMode? explanationMode,
    CaptureMode? captureMode,
    NisabBasis? nisabBasis,
    bool? islamicOnly,
    bool? isFiler,
    RiskProfile? riskProfile,
    bool clearRiskProfile = false,
    ViewDensity? viewDensity,
  }) =>
      UserProfile(
        explanationMode: explanationMode ?? this.explanationMode,
        captureMode: captureMode ?? this.captureMode,
        nisabBasis: nisabBasis ?? this.nisabBasis,
        islamicOnly: islamicOnly ?? this.islamicOnly,
        isFiler: isFiler ?? this.isFiler,
        riskProfile: clearRiskProfile ? null : (riskProfile ?? this.riskProfile),
        viewDensity: viewDensity ?? this.viewDensity,
        goldPerTola: goldPerTola,
        silverPerTola: silverPerTola,
        usdPkr: usdPkr,
        policyRate: policyRate,
        ratesUpdatedAt: ratesUpdatedAt,
        investor: investor,
      );

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.explanationMode == explanationMode &&
      other.captureMode == captureMode &&
      other.nisabBasis == nisabBasis &&
      other.islamicOnly == islamicOnly &&
      other.isFiler == isFiler &&
      other.riskProfile == riskProfile &&
      other.viewDensity == viewDensity &&
      other.goldPerTola == goldPerTola &&
      other.silverPerTola == silverPerTola &&
      other.usdPkr == usdPkr &&
      other.policyRate == policyRate &&
      other.ratesUpdatedAt == ratesUpdatedAt &&
      other.investor == investor;

  @override
  int get hashCode => Object.hash(explanationMode, captureMode, nisabBasis, islamicOnly, isFiler,
      riskProfile, viewDensity, goldPerTola, silverPerTola, usdPkr, policyRate, ratesUpdatedAt, investor);
}

/// One line of the audit trail (`activity_log`: message, created_at).
@immutable
class ActivityEntry {
  const ActivityEntry({required this.message, required this.createdAt});

  final String message;
  final DateTime createdAt;
}

/// One day's totals (`net_worth_snapshots`, D11), for the history chart.
@immutable
class NetWorthSnapshot {
  const NetWorthSnapshot({
    required this.date,
    required this.totalAssets,
    required this.totalLiabilities,
    required this.netWorth,
  });

  /// A calendar day (local midnight).
  final DateTime date;
  final double totalAssets;
  final double totalLiabilities;
  final double netWorth;
}
