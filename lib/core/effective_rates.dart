import 'package:flutter/foundation.dart';

import '../data/demo_data.dart';
import '../models/profile.dart';

/// One reference rate as the app uses it: the user's own value from
/// "My rates" when set (D10), otherwise the built-in sample from [Rates].
@immutable
class EffectiveRate {
  const EffectiveRate(this.value, {required this.isSample});

  /// The user's value when [mine] is set, else [sample].
  factory EffectiveRate.pick(double? mine, double sample) =>
      mine == null ? EffectiveRate(sample, isSample: true) : EffectiveRate(mine, isSample: false);

  final double value;

  /// True when this is the built-in sample, not a rate the user entered.
  final bool isSample;
}

/// The four rates the user can set, each with its source. Every page reads
/// rates through `AppState.effectiveRates`, never [Rates] directly, so a
/// number always says whether it is the user's or a sample.
@immutable
class EffectiveRates {
  const EffectiveRates({
    required this.goldPerTola,
    required this.silverPerTola,
    required this.usdPkr,
    required this.policyRate,
    this.updatedAt,
  });

  factory EffectiveRates.of(UserProfile p) => EffectiveRates(
        goldPerTola: EffectiveRate.pick(p.goldPerTola, Rates.goldPerTola),
        silverPerTola: EffectiveRate.pick(p.silverPerTola, Rates.silverPerTola),
        usdPkr: EffectiveRate.pick(p.usdPkr, Rates.usdPkr),
        policyRate: EffectiveRate.pick(p.policyRate, Rates.policyRate),
        updatedAt: p.ratesUpdatedAt,
      );

  /// PKR per tola.
  final EffectiveRate goldPerTola;
  final EffectiveRate silverPerTola;
  final EffectiveRate usdPkr;

  /// Percent.
  final EffectiveRate policyRate;

  /// When the user last saved "My rates"; null if never.
  final DateTime? updatedAt;

  double get nisabGold => goldPerTola.value * Rates.nisabGoldTola;
  double get nisabSilver => silverPerTola.value * Rates.nisabSilverTola;

  /// The rate behind the nisab on [basis].
  EffectiveRate metalFor(NisabBasis basis) => basis == NisabBasis.silver ? silverPerTola : goldPerTola;

  List<EffectiveRate> get all => [goldPerTola, silverPerTola, usdPkr, policyRate];
  bool get allSample => all.every((r) => r.isSample);
  bool get anySample => all.any((r) => r.isSample);
}
