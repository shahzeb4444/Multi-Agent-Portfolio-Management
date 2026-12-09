import '../models/models.dart';
import '../models/profile.dart';

/// ---------------------------------------------------------------------------
/// The rules behind the check constraints in `supabase/migrations/`, in two
/// shapes:
/// - field validators for the entry forms, which return the inline message
///   for one text field (or null when it is fine);
/// - model checks (`holdingProblem` and friends), which `AppState` and
///   `SupabaseRepository` run before sending, so a bad value gets a sentence
///   instead of a constraint name.
/// Pure functions, no Flutter, so they can be unit tested on their own.
/// ---------------------------------------------------------------------------

// --- parsing ----------------------------------------------------------------

/// Reads an amount as typed: grouping commas (`1,50,000`), spaces and a
/// leading `PKR` or `Rs` are ignored. Null when empty or not a finite number.
double? parseAmount(String? raw) {
  var s = (raw ?? '').trim();
  s = s.replaceFirst(RegExp(r'^(pkr|rs\.?)\s*', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'[,\s]'), '');
  if (s.isEmpty) return null;
  final v = double.tryParse(s);
  return v != null && v.isFinite ? v : null;
}

/// A whole number, or null.
int? parseWhole(String? raw) {
  final s = (raw ?? '').trim();
  return RegExp(r'^-?\d+$').hasMatch(s) ? int.tryParse(s) : null;
}

/// A calendar day typed as `YYYY-MM-DD`, or null when it is not a real date
/// (`2027-02-30` is refused rather than rolled over to March).
DateTime? parseDay(String? raw) {
  final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch((raw ?? '').trim());
  if (m == null) return null;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  final day = DateTime(y, mo, d);
  return day.year == y && day.month == mo && day.day == d ? day : null;
}

/// The form a date field shows and [parseDay] reads.
String formatDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// An amount as a form field shows it: no grouping, no trailing `.0`.
String formatAmount(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

// --- field validators -------------------------------------------------------

String? validateName(String? v, String what) =>
    (v ?? '').trim().isEmpty ? 'Give the $what a name.' : null;

/// [required]: an empty field is an error (otherwise it counts as nothing).
/// [positive]: zero is refused too (`> 0` in the database).
String? validateAmount(String? v, {bool required = true, bool positive = false}) {
  if ((v ?? '').trim().isEmpty) return required ? 'Enter an amount.' : null;
  final n = parseAmount(v);
  if (n == null) return 'Enter a number, for example 150000.';
  if (positive && n <= 0) return 'Must be more than zero.';
  if (n < 0) return 'Cannot be negative.';
  return null;
}

/// A percentage. Rates cannot be negative; an inflation assumption can.
String? validatePercent(String? v, {bool allowNegative = false}) {
  if ((v ?? '').trim().isEmpty) return 'Enter a percentage (0 if none).';
  final n = parseAmount(v?.replaceAll('%', ''));
  if (n == null) return 'Enter a number, for example 12.5.';
  if (!allowNegative && n < 0) return 'Cannot be negative.';
  return null;
}

/// A whole number of at least [min]; [tooSmall] is the message below it.
String? validateWhole(String? v, {required int min, required String tooSmall}) {
  if ((v ?? '').trim().isEmpty) return 'Enter a number.';
  final n = parseWhole(v);
  if (n == null) return 'Enter a whole number.';
  if (n < min) return tooSmall;
  return null;
}

String? validateDay(String? v) {
  if ((v ?? '').trim().isEmpty) return 'Enter a date.';
  return parseDay(v) == null ? 'Use the form YYYY-MM-DD, for example 2027-06-30.' : null;
}

/// The high end of an estimated range, checked against the low end.
String? validateRangeHigh(String? low, String? high) {
  final base = validateAmount(high);
  if (base != null) return base;
  final l = parseAmount(low), h = parseAmount(high);
  if (l != null && h != null && l > h) return 'Cannot be below the low estimate.';
  return null;
}

/// The committee payout month, checked against the number of members.
String? validatePayoutMonth(String? payout, String? members) {
  final base = validateWhole(payout, min: 1, tooSmall: 'Months start at 1.');
  if (base != null) return base;
  final p = parseWhole(payout)!, m = parseWhole(members);
  if (m != null && p > m) return 'Cannot be after the last member\'s month ($m).';
  return null;
}

// --- model checks -----------------------------------------------------------
//
// Each returns null when the model can be saved, else the first problem found.

String? holdingProblem(Holding h) {
  if (h.name.trim().isEmpty) return 'Give the holding a name.';
  for (final (label, v) in [
    ('value', h.value),
    ('amount invested', h.invested),
    ('day change', h.dayChangePct),
    ('monthly income', h.incomePerMonth),
    ('quantity', h.quantity),
    ('unit price', h.unitPrice),
    ('low estimate', h.valueLow),
    ('high estimate', h.valueHigh),
  ]) {
    if (v != null && !v.isFinite) return 'The $label is not a number.';
  }
  if (h.value < 0) return 'The value cannot be negative.';
  if (h.invested < 0) return 'The amount invested cannot be negative.';
  final low = h.valueLow, high = h.valueHigh;
  if (low != null && high != null && low > high) {
    return 'The low estimate cannot be above the high estimate.';
  }
  final ticker = h.ticker;
  if (ticker != null) {
    if (h.assetClass != AssetClass.equity) return 'Only an equity can have a ticker.';
    final t = tickerProblem(ticker);
    if (t != null) return t;
  }
  return null;
}

/// A PSX symbol as `holdings.ticker` stores it (migration 000006): 1 to 12
/// capital letters or digits, with `.` or `-` allowed after the first.
final RegExp tickerPattern = RegExp(r'^[A-Z0-9][A-Z0-9.-]{0,11}$');

/// Typed tickers are trimmed and upper-cased before they are checked or saved.
String normalizeTicker(String raw) => raw.trim().toUpperCase();

String? tickerProblem(String ticker) => tickerPattern.hasMatch(ticker)
    ? null
    : 'The ticker "$ticker" is not a PSX symbol: use 1 to 12 letters or digits, for example OGDC.';

/// The ticker field of the holding form: empty is allowed (no ticker).
String? validateTicker(String? v) {
  final t = normalizeTicker(v ?? '');
  if (t.isEmpty) return null;
  return tickerPattern.hasMatch(t) ? null : 'Use the PSX symbol, 1 to 12 letters or digits, for example OGDC.';
}

/// The largest amount the onboarding accepts, a sanity limit well inside
/// `numeric(18,2)`: a bigger number is almost certainly a typing slip.
const double maxInvestAmount = 1e12;

/// The onboarding "amount to invest" field (D18): empty is allowed (not
/// answered); otherwise more than zero and at most [maxInvestAmount].
String? validateInvestAmount(String? v, {bool required = false}) {
  if ((v ?? '').trim().isEmpty) return required ? 'Enter the amount you want to invest.' : null;
  final n = parseAmount(v);
  if (n == null) return 'Enter a number in PKR, for example 500000.';
  if (n <= 0) return 'Must be more than zero.';
  if (n > maxInvestAmount) return 'That is more than PKR 1 trillion; check the number.';
  return null;
}

/// The optional monthly top-up field: empty, or zero up to [maxInvestAmount].
String? validateTopup(String? v) {
  if ((v ?? '').trim().isEmpty) return null;
  final n = parseAmount(v);
  if (n == null) return 'Enter a number in PKR, for example 20000.';
  if (n < 0) return 'Cannot be negative.';
  if (n > maxInvestAmount) return 'That is more than PKR 1 trillion; check the number.';
  return null;
}

/// The investor answers (D18), mirroring the checks in
/// `20261209000006_onboarding_and_proposals.sql`.
String? investorProblem(InvestorProfile p) {
  final amount = p.investableAmount, topup = p.monthlyTopup;
  if (amount != null && (!amount.isFinite || amount <= 0)) return 'The amount to invest must be more than zero.';
  if (amount != null && amount > maxInvestAmount) return 'The amount to invest is too large.';
  if (topup != null && (!topup.isFinite || topup < 0)) return 'The monthly top-up cannot be negative.';
  if (topup != null && topup > maxInvestAmount) return 'The monthly top-up is too large.';
  return null;
}

String? liabilityProblem(Liability l) {
  if (l.name.trim().isEmpty) return 'Give the liability a name.';
  if (!l.outstanding.isFinite || !l.monthlyPayment.isFinite || !l.ratePct.isFinite) {
    return 'Every amount must be a number.';
  }
  if (l.outstanding < 0) return 'The amount outstanding cannot be negative.';
  if (l.monthlyPayment < 0) return 'The monthly payment cannot be negative.';
  if (l.ratePct < 0) return 'The rate cannot be negative.';
  return null;
}

String? goalProblem(Goal g) {
  if (g.name.trim().isEmpty) return 'Give the goal a name.';
  if (!g.targetToday.isFinite || !g.saved.isFinite || !g.monthly.isFinite || !g.inflationPct.isFinite) {
    return 'Every amount must be a number.';
  }
  if (g.targetToday <= 0) return 'The target must be more than zero.';
  if (g.saved < 0) return 'The amount saved cannot be negative.';
  if (g.monthly < 0) return 'The monthly amount cannot be negative.';
  return null;
}

String? committeeProblem(Committee c) {
  if (c.name.trim().isEmpty) return 'Give the committee a name.';
  if (!c.monthlyAmount.isFinite) return 'The monthly amount must be a number.';
  if (c.monthlyAmount <= 0) return 'The monthly amount must be more than zero.';
  if (c.members < 2) return 'A committee needs at least 2 members.';
  if (c.currentMonth < 1) return 'The current month starts at 1.';
  if (c.myPayoutMonth < 1) return 'Your payout month starts at 1.';
  if (c.myPayoutMonth > c.members) {
    return 'Your payout month cannot be after the last member\'s month (${c.members}).';
  }
  return null;
}

String? activityProblem(ActivityEntry e) =>
    e.message.trim().isEmpty ? 'An activity entry needs a message.' : null;

/// "My rates" (D10), mirroring `20261015000003_profile_rates.sql`: each rate
/// is optional; a price must be more than zero and the policy rate 0-100.
String? profileProblem(UserProfile p) {
  for (final (label, v) in [
    ('gold rate', p.goldPerTola),
    ('silver rate', p.silverPerTola),
    ('USD/PKR rate', p.usdPkr),
    ('policy rate', p.policyRate),
  ]) {
    if (v != null && !v.isFinite) return 'The $label is not a number.';
  }
  for (final (label, v) in [
    ('gold rate', p.goldPerTola),
    ('silver rate', p.silverPerTola),
    ('USD/PKR rate', p.usdPkr),
  ]) {
    if (v != null && v <= 0) return 'The $label must be more than zero.';
  }
  final policy = p.policyRate;
  if (policy != null && (policy < 0 || policy > 100)) {
    return 'The policy rate must be between 0 and 100%.';
  }
  return null;
}

/// One "My rates" price field. Empty is allowed: it means "use the sample".
String? validateRatePrice(String? v) {
  if ((v ?? '').trim().isEmpty) return null;
  final n = parseAmount(v);
  if (n == null) return 'Enter a number, for example 250000.';
  if (n <= 0) return 'Must be more than zero.';
  return null;
}

/// The policy rate field: empty, or a percentage from 0 to 100.
String? validatePolicyRate(String? v) {
  if ((v ?? '').trim().isEmpty) return null;
  final n = parseAmount(v?.replaceAll('%', ''));
  if (n == null) return 'Enter a number, for example 11.5.';
  if (n < 0 || n > 100) return 'Must be between 0 and 100.';
  return null;
}

String? snapshotProblem(double totalAssets, double totalLiabilities, double netWorth) {
  if (!totalAssets.isFinite || !totalLiabilities.isFinite || !netWorth.isFinite) {
    return 'The totals are not numbers.';
  }
  if (totalAssets < 0) return 'Total assets cannot be negative.';
  if (totalLiabilities < 0) return 'Total liabilities cannot be negative.';
  return null;
}
