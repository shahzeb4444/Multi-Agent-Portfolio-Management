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
      other.ratesUpdatedAt == ratesUpdatedAt;

  @override
  int get hashCode => Object.hash(explanationMode, captureMode, nisabBasis, islamicOnly, isFiler,
      riskProfile, viewDensity, goldPerTola, silverPerTola, usdPkr, policyRate, ratesUpdatedAt);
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
