import '../models/advisor.dart' show SavedProposal;
import '../models/model_backend.dart';
import '../models/models.dart';
import '../models/profile.dart';

// The model checks moved to validation.dart (shared with the entry forms);
// re-exported so existing imports keep working.
export 'validation.dart'
    show
        holdingProblem,
        liabilityProblem,
        goalProblem,
        committeeProblem,
        activityProblem,
        profileProblem,
        snapshotProblem,
        investorProblem,
        tickerProblem;

/// ---------------------------------------------------------------------------
/// DbRow <-> model mapping for the Supabase tables (docs/data-model.md).
///
/// Pure functions, no network, so they can be tested on their own.
/// - Enums are stored by their Dart `name`; the asset class by its `key`.
/// - `date` columns travel as `YYYY-MM-DD` and become a local midnight
///   `DateTime`; `timestamptz` columns are sent in UTC and read back as local
///   time.
/// - Numeric columns arrive as JSON numbers (a numeric string is accepted too).
/// - The Dart id of a loaded row is the database uuid. Rows sent to the
///   database never carry `id`, `user_id` (it defaults to `auth.uid()`),
///   `demo_key`, `created_at` or `updated_at`.
/// A row that cannot be read throws a [FormatException] naming the column.
/// ---------------------------------------------------------------------------

typedef DbRow = Map<String, dynamic>;

// --- holdings ---------------------------------------------------------------

Holding holdingFromRow(DbRow row) => Holding(
      id: _string(row, 'holdings', 'id'),
      name: _string(row, 'holdings', 'name'),
      subtitle: _stringOr(row, 'holdings', 'subtitle', ''),
      assetClass: _assetClass(row['asset_class']),
      value: _double(row, 'holdings', 'value'),
      invested: _doubleOr(row, 'holdings', 'invested', 0),
      valuationSource:
          _enum(ValuationSource.values, row, 'holdings', 'valuation_source'),
      liquidity: _enum(Liquidity.values, row, 'holdings', 'liquidity'),
      lastPriced: parseTimestamp(row['last_priced'], 'holdings.last_priced'),
      quantity: _doubleOrNull(row, 'holdings', 'quantity'),
      unit: _stringOrNull(row, 'holdings', 'unit'),
      unitPrice: _doubleOrNull(row, 'holdings', 'unit_price'),
      dayChangePct: _doubleOr(row, 'holdings', 'day_change_pct', 0),
      shariah: _enum(ShariahStatus.values, row, 'holdings', 'shariah'),
      zakatable: _bool(row, 'holdings', 'zakatable'),
      zakatBasisNote: _stringOrNull(row, 'holdings', 'zakat_basis_note'),
      institution: _stringOr(row, 'holdings', 'institution', ''),
      notes: _stringOrNull(row, 'holdings', 'notes'),
      incomePerMonth: _doubleOr(row, 'holdings', 'income_per_month', 0),
      valueLow: _doubleOrNull(row, 'holdings', 'value_low'),
      valueHigh: _doubleOrNull(row, 'holdings', 'value_high'),
      tags: _tags(row['tags']),
      // Added by migration 000006 (D18); a row without the column has none.
      ticker: _stringOrNull(row, 'holdings', 'ticker'),
    );

/// `ticker` is sent for equities only (null clears it), so a non-equity
/// write never names the column: those keep saving on a project where
/// migration 000006 is not applied yet (D18).
DbRow holdingToRow(Holding h) => {
      'name': h.name.trim(),
      'subtitle': h.subtitle,
      'asset_class': h.assetClass.key,
      'value': h.value,
      'invested': h.invested,
      'valuation_source': h.valuationSource.name,
      'liquidity': h.liquidity.name,
      'last_priced': formatTimestamp(h.lastPriced),
      'quantity': h.quantity,
      'unit': h.unit,
      'unit_price': h.unitPrice,
      'day_change_pct': h.dayChangePct,
      'shariah': h.shariah.name,
      'zakatable': h.zakatable,
      'zakat_basis_note': h.zakatBasisNote,
      'institution': h.institution,
      'notes': h.notes,
      'income_per_month': h.incomePerMonth,
      'value_low': h.valueLow,
      'value_high': h.valueHigh,
      'tags': List<String>.of(h.tags),
      if (h.assetClass == AssetClass.equity) 'ticker': h.ticker,
    };

// --- liabilities ------------------------------------------------------------

Liability liabilityFromRow(DbRow row) => Liability(
      id: _string(row, 'liabilities', 'id'),
      name: _string(row, 'liabilities', 'name'),
      institution: _stringOr(row, 'liabilities', 'institution', ''),
      outstanding: _double(row, 'liabilities', 'outstanding'),
      monthlyPayment: _doubleOr(row, 'liabilities', 'monthly_payment', 0),
      ratePct: _doubleOr(row, 'liabilities', 'rate_pct', 0),
      endsOn: parseDate(row['ends_on'], 'liabilities.ends_on'),
      isIslamic: _bool(row, 'liabilities', 'is_islamic'),
      zakatDeductible: _bool(row, 'liabilities', 'zakat_deductible'),
    );

DbRow liabilityToRow(Liability l) => {
      'name': l.name.trim(),
      'institution': l.institution,
      'outstanding': l.outstanding,
      'monthly_payment': l.monthlyPayment,
      'rate_pct': l.ratePct,
      'ends_on': formatDate(l.endsOn),
      'is_islamic': l.isIslamic,
      'zakat_deductible': l.zakatDeductible,
    };

// --- goals ------------------------------------------------------------------

Goal goalFromRow(DbRow row) => Goal(
      id: _string(row, 'goals', 'id'),
      name: _string(row, 'goals', 'name'),
      icon: _stringOr(row, 'goals', 'icon', '🎯'),
      targetToday: _double(row, 'goals', 'target_today'),
      saved: _doubleOr(row, 'goals', 'saved', 0),
      targetDate: parseDate(row['target_date'], 'goals.target_date'),
      monthly: _doubleOr(row, 'goals', 'monthly', 0),
      inflationPct: _doubleOr(row, 'goals', 'inflation_pct', 0),
      note: _stringOrNull(row, 'goals', 'note'),
    );

DbRow goalToRow(Goal g) => {
      'name': g.name.trim(),
      'icon': g.icon,
      'target_today': g.targetToday,
      'saved': g.saved,
      'target_date': formatDate(g.targetDate),
      'monthly': g.monthly,
      'inflation_pct': g.inflationPct,
      'note': g.note,
    };

// --- committees -------------------------------------------------------------

Committee committeeFromRow(DbRow row) => Committee(
      id: _string(row, 'committees', 'id'),
      name: _string(row, 'committees', 'name'),
      monthlyAmount: _double(row, 'committees', 'monthly_amount'),
      members: _int(row, 'committees', 'members'),
      currentMonth: _int(row, 'committees', 'current_month'),
      myPayoutMonth: _int(row, 'committees', 'my_payout_month'),
      organiser: _stringOr(row, 'committees', 'organiser', ''),
      startedOn: parseDate(row['started_on'], 'committees.started_on'),
    );

DbRow committeeToRow(Committee c) => {
      'name': c.name.trim(),
      'monthly_amount': c.monthlyAmount,
      'members': c.members,
      'current_month': c.currentMonth,
      'my_payout_month': c.myPayoutMonth,
      'organiser': c.organiser,
      'started_on': formatDate(c.startedOn),
    };

// --- profiles ---------------------------------------------------------------

/// `display_name` and `city` are not in [UserProfile] (nothing edits them
/// yet), so they are ignored here and never overwritten by [profileToRow].
UserProfile profileFromRow(DbRow row) => UserProfile(
      explanationMode: _enum(ExplanationMode.values, row, 'profiles', 'explanation_mode'),
      captureMode: _enum(CaptureMode.values, row, 'profiles', 'capture_mode'),
      nisabBasis: _enum(NisabBasis.values, row, 'profiles', 'nisab_basis'),
      islamicOnly: _bool(row, 'profiles', 'islamic_only'),
      isFiler: _bool(row, 'profiles', 'is_filer'),
      riskProfile: row['risk_profile'] == null
          ? null
          : _enum(RiskProfile.values, row, 'profiles', 'risk_profile'),
      viewDensity: _enum(ViewDensity.values, row, 'profiles', 'view_density'),
      // The rate columns were added later (D10); a row without them reads as
      // "not set".
      goldPerTola: _doubleOrNull(row, 'profiles', 'gold_per_tola'),
      silverPerTola: _doubleOrNull(row, 'profiles', 'silver_per_tola'),
      usdPkr: _doubleOrNull(row, 'profiles', 'usd_pkr'),
      policyRate: _doubleOrNull(row, 'profiles', 'policy_rate'),
      ratesUpdatedAt: row['rates_updated_at'] == null
          ? null
          : parseTimestamp(row['rates_updated_at'], 'profiles.rates_updated_at'),
      investor: investorFromRow(row),
    );

/// The investor answers (D18, migration 000006). A missing column or a null
/// reads as "not answered"; an unknown value is refused like any enum.
InvestorProfile investorFromRow(DbRow row) {
  T? pick<T>(T? Function(Object?) fromId, String column) {
    final raw = row[column];
    if (raw == null) return null;
    return fromId(raw) ?? (throw FormatException('profiles.$column has an unknown value', raw));
  }

  return InvestorProfile(
    goal: pick(InvestGoal.fromId, 'goal'),
    horizon: pick(InvestHorizon.fromId, 'horizon'),
    investableAmount: _doubleOrNull(row, 'profiles', 'investable_amount'),
    monthlyTopup: _doubleOrNull(row, 'profiles', 'monthly_topup'),
    experience: pick(InvestExperience.fromId, 'experience'),
  );
}

/// The investor answers only, saved on their own like the rates: a settings
/// write never sends them and this write never sends a setting.
DbRow investorToRow(InvestorProfile p) => {
      'goal': p.goal?.id,
      'horizon': p.horizon?.id,
      'investable_amount': p.investableAmount,
      'monthly_topup': p.monthlyTopup,
      'experience': p.experience?.id,
    };

/// The settings columns only; `user_id` identifies the row in the filter.
DbRow profileToRow(UserProfile p) => {
      'explanation_mode': p.explanationMode.name,
      'capture_mode': p.captureMode.name,
      'nisab_basis': p.nisabBasis.name,
      'islamic_only': p.islamicOnly,
      'is_filer': p.isFiler,
      'risk_profile': p.riskProfile?.name,
      'view_density': p.viewDensity.name,
    };

/// "My rates" only (D10), saved on their own so a settings write never
/// overwrites them and a rates write never overwrites a setting. A null
/// clears the rate.
DbRow ratesToRow(UserProfile p) => {
      'gold_per_tola': p.goldPerTola,
      'silver_per_tola': p.silverPerTola,
      'usd_pkr': p.usdPkr,
      'policy_rate': p.policyRate,
      'rates_updated_at': p.ratesUpdatedAt == null ? null : formatTimestamp(p.ratesUpdatedAt!),
    };

// --- net_worth_snapshots ----------------------------------------------------

NetWorthSnapshot snapshotFromRow(DbRow row) => NetWorthSnapshot(
      date: parseDate(row['snapshot_date'], 'net_worth_snapshots.snapshot_date'),
      totalAssets: _double(row, 'net_worth_snapshots', 'total_assets'),
      totalLiabilities: _double(row, 'net_worth_snapshots', 'total_liabilities'),
      netWorth: _double(row, 'net_worth_snapshots', 'net_worth'),
    );

/// The upsert payload; `user_id` defaults to `auth.uid()` and the conflict
/// target is `(user_id, snapshot_date)`.
DbRow snapshotToRow(NetWorthSnapshot s) => {
      'snapshot_date': formatDate(s.date),
      'total_assets': s.totalAssets,
      'total_liabilities': s.totalLiabilities,
      'net_worth': s.netWorth,
    };

// --- activity_log -----------------------------------------------------------

ActivityEntry activityFromRow(DbRow row) => ActivityEntry(
      message: _string(row, 'activity_log', 'message'),
      createdAt: parseTimestamp(row['created_at'], 'activity_log.created_at'),
    );

/// Only the message: `created_at` is left to the database clock, so the
/// audit trail is stamped by the server rather than by the device.
DbRow activityToRow(ActivityEntry e) => {'message': e.message.trim()};

// --- dates ------------------------------------------------------------------

/// A `timestamptz` value, sent as UTC ISO 8601.
// --- debate_sessions (D15) ---------------------------------------------------

/// The backend choice in a `profiles` row; a missing column (migration 5 not
/// applied) or an unknown value is Local.
ModelBackend modelBackendFromProfileRow(DbRow row) => ModelBackend.fromId(row['model_backend']);

SavedDebate savedDebateFromRow(DbRow row) {
  const t = 'debate_sessions';
  final payload = row['payload'];
  if (payload is! Map) throw const FormatException('debate_sessions.payload is missing or not an object');
  return SavedDebate(
    id: _string(row, t, 'id'),
    runId: _string(row, t, 'run_id'),
    ticker: _string(row, t, 'ticker'),
    asOf: parseDate(row['as_of'], '$t.as_of'),
    horizonDays: _int(row, t, 'horizon_days'),
    level: _string(row, t, 'level'),
    backend: ModelBackend.fromId(row['backend']),
    provider: _stringOr(row, t, 'provider', ''),
    model: _stringOr(row, t, 'model', ''),
    plainDirection: _stringOrNull(row, t, 'plain_direction'),
    finalDirection: _stringOrNull(row, t, 'final_direction'),
    finalConfidence: _doubleOrNull(row, t, 'final_confidence'),
    abstained: row['abstained'] is bool ? row['abstained'] as bool : null,
    faithComposite: _doubleOrNull(row, t, 'faith_composite'),
    payload: Map<String, Object?>.from(payload),
    createdAt: row['created_at'] == null ? null : parseTimestamp(row['created_at'], '$t.created_at'),
  );
}

DbRow savedDebateToRow(SavedDebate d) => {
      'run_id': d.runId,
      'ticker': d.ticker,
      'as_of': formatDate(d.asOf),
      'horizon_days': d.horizonDays,
      'level': d.level,
      'backend': d.backend.id,
      'provider': d.provider,
      'model': d.model,
      'plain_direction': d.plainDirection,
      'final_direction': d.finalDirection,
      'final_confidence': d.finalConfidence,
      'abstained': d.abstained,
      'faith_composite': d.faithComposite,
      'payload': d.payload,
    };

// --- portfolio_proposals (D20) ------------------------------------------------

DbRow proposalToRow(SavedProposal p) => {
      'request': p.request,
      'reply': p.reply,
      'accepted': p.accepted,
      'accepted_at': p.acceptedAt == null ? null : formatTimestamp(p.acceptedAt!),
    };

SavedProposal proposalFromRow(DbRow row) {
  const t = 'portfolio_proposals';
  final request = row['request'], reply = row['reply'];
  if (request is! Map) throw const FormatException('$t.request is missing or not an object');
  if (reply is! Map) throw const FormatException('$t.reply is missing or not an object');
  return SavedProposal(
    id: _stringOrNull(row, t, 'id'),
    request: Map<String, Object?>.from(request),
    reply: Map<String, Object?>.from(reply),
    accepted: _bool(row, t, 'accepted'),
    acceptedAt: row['accepted_at'] == null ? null : parseTimestamp(row['accepted_at'], '$t.accepted_at'),
    createdAt: row['created_at'] == null ? null : parseTimestamp(row['created_at'], '$t.created_at'),
  );
}

String formatTimestamp(DateTime t) => t.toUtc().toIso8601String();

/// Reads a `timestamptz` value (ISO 8601 with an offset) as local time.
DateTime parseTimestamp(Object? raw, String column) {
  if (raw is! String) throw FormatException('$column is missing or not a timestamp', raw);
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) throw FormatException('$column is not a timestamp', raw);
  return parsed.toLocal();
}

/// A `date` value: the calendar day of [d] as the user sees it, with no zone
/// conversion (converting to UTC first could move it to the day before).
String formatDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

/// Reads a `date` value (`YYYY-MM-DD`) as local midnight of that day.
DateTime parseDate(Object? raw, String column) {
  if (raw is! String) throw FormatException('$column is missing or not a date', raw);
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
  if (m == null) throw FormatException('$column is not a date', raw);
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

String _two(int n) => n.toString().padLeft(2, '0');

// --- field readers ----------------------------------------------------------

AssetClass _assetClass(Object? raw) {
  for (final c in AssetClass.values) {
    if (c.key == raw) return c;
  }
  throw FormatException('holdings.asset_class has an unknown value', raw);
}

T _enum<T extends Enum>(List<T> values, DbRow row, String table, String column) {
  final raw = row[column];
  for (final v in values) {
    if (v.name == raw) return v;
  }
  throw FormatException('$table.$column has an unknown value', raw);
}

String _string(DbRow row, String table, String column) {
  final v = row[column];
  if (v is String) return v;
  throw FormatException('$table.$column is missing or not text', v);
}

String _stringOr(DbRow row, String table, String column, String fallback) =>
    row[column] == null ? fallback : _string(row, table, column);

String? _stringOrNull(DbRow row, String table, String column) =>
    row[column] == null ? null : _string(row, table, column);

double? _doubleOrNull(DbRow row, String table, String column) {
  final v = row[column];
  if (v == null) return null;
  if (v is num) return v.toDouble();
  // PostgREST sends numeric as a JSON number; accept a numeric string too.
  if (v is String) {
    final parsed = double.tryParse(v);
    if (parsed != null) return parsed;
  }
  throw FormatException('$table.$column is not a number', v);
}

double _double(DbRow row, String table, String column) =>
    _doubleOrNull(row, table, column) ??
    (throw FormatException('$table.$column is missing', null));

double _doubleOr(DbRow row, String table, String column, double fallback) =>
    _doubleOrNull(row, table, column) ?? fallback;

int _int(DbRow row, String table, String column) {
  final v = row[column];
  if (v is int) return v;
  if (v is num && v == v.roundToDouble()) return v.toInt();
  throw FormatException('$table.$column is missing or not a whole number', v);
}

bool _bool(DbRow row, String table, String column) {
  final v = row[column];
  if (v is bool) return v;
  throw FormatException('$table.$column is missing or not true/false', v);
}

List<String> _tags(Object? raw) {
  if (raw == null) return const [];
  if (raw is List) return List.unmodifiable(raw.map((t) => t.toString()));
  throw FormatException('holdings.tags is not a list', raw);
}
