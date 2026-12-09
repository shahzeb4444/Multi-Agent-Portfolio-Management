import 'dart:async';

import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';

/// In-memory [SupabaseGateway] for tests: one user's rows per table, uuid ids
/// and `created_at` stamps assigned on insert, like the real tables. It does
/// not enforce check constraints; set [nextError] to make the next call throw
/// what the real client would, or [hang] to make every call wait forever
/// (a server that never answers).
class FakeSupabaseGateway implements SupabaseGateway {
  FakeSupabaseGateway({DbRow? profile, this.seedResult})
      : profile = profile ??
            {
              'user_id': 'user-1',
              'display_name': null,
              'city': null,
              'is_filer': false,
              'islamic_only': true,
              'nisab_basis': 'silver',
              'explanation_mode': 'answer',
              'capture_mode': 'manual',
              'risk_profile': null,
              'view_density': 'simple',
            };

  /// The signed-in user's profile row; null simulates a missing row.
  DbRow? profile;

  final Map<String, List<DbRow>> tables = {
    'holdings': [],
    'liabilities': [],
    'goals': [],
    'committees': [],
    'activity_log': [],
    'net_worth_snapshots': [],
    'debate_sessions': [],
    'portfolio_proposals': [],
  };

  /// Every multi-row insert, in order, as (table, rows).
  final List<(String, List<DbRow>)> batches = [];

  /// Every upsert, in order, as (table, row, onConflict). Kept apart from
  /// [sent] so tests that count a write's rows are not affected by the
  /// snapshot written after it.
  final List<(String, DbRow, String)> upserts = [];

  /// Every row sent by insert or update, in order, as (table, row).
  final List<(String, DbRow)> sent = [];

  /// Order requested by the last select of each table.
  final Map<String, List<(String, bool)>> lastOrder = {};

  /// Thrown (once) by the next call.
  Object? nextError;

  /// Thrown by every upsert while set (not only the next call).
  Object? upsertError;

  /// Tables whose select throws (a load that fails for one table only).
  final Set<String> failingSelects = {};

  /// While true, every call waits on a future that never completes.
  bool hang = false;

  /// What `rpc('seed_demo_portfolio')` answers; null means: insert [seedRows]
  /// into `holdings` when it is empty and answer like the real function.
  Object? seedResult;
  List<DbRow> seedRows = [];

  int _ids = 0;
  int _clock = 0;
  int rpcCalls = 0;

  String _uuid() => '00000000-0000-4000-8000-${(++_ids).toString().padLeft(12, '0')}';

  /// Increasing timestamps so "newest first" is well defined.
  String _now() => DateTime.utc(2026, 10, 15, 9).add(Duration(seconds: ++_clock)).toIso8601String();

  Future<void> _maybeFail() async {
    if (hang) await Completer<void>().future;
    final e = nextError;
    if (e != null) {
      nextError = null;
      throw e;
    }
  }

  /// Adds a stored row directly, as if it was already in the database.
  DbRow store(String table, DbRow row) {
    final stored = {'id': _uuid(), 'user_id': 'user-1', 'created_at': _now(), ...row};
    tables[table]!.add(stored);
    return stored;
  }

  @override
  Future<List<DbRow>> select(String table, {List<(String, bool)> orderBy = const []}) async {
    await _maybeFail();
    if (failingSelects.contains(table)) throw Exception('XMLHttpRequest error');
    lastOrder[table] = orderBy;
    final rows = [for (final r in tables[table]!) Map<String, dynamic>.of(r)];
    rows.sort((a, b) {
      for (final (column, ascending) in orderBy) {
        final c = (a[column] as Comparable).compareTo(b[column]);
        if (c != 0) return ascending ? c : -c;
      }
      return 0;
    });
    return rows;
  }

  @override
  Future<DbRow> insert(String table, DbRow row) async {
    await _maybeFail();
    sent.add((table, row));
    return Map.of(store(table, row));
  }

  /// All or none, like one PostgREST insert statement.
  @override
  Future<List<DbRow>> insertMany(String table, List<DbRow> rows) async {
    await _maybeFail();
    batches.add((table, rows));
    return [for (final r in rows) Map.of(store(table, r))];
  }

  /// Matches on the [onConflict] columns, with `user_id` as stored.
  @override
  Future<DbRow> upsert(String table, DbRow row, {required String onConflict}) async {
    await _maybeFail();
    final e = upsertError;
    if (e != null) throw e;
    upserts.add((table, row, onConflict));
    final keys = onConflict.split(',');
    final full = {'user_id': 'user-1', ...row};
    final rows = tables[table]!;
    final i = rows.indexWhere((r) => keys.every((k) => r[k] == full[k]));
    if (i == -1) return Map.of(store(table, row));
    rows[i] = {...rows[i], ...row};
    return Map.of(rows[i]);
  }

  @override
  Future<DbRow?> update(String table, String id, DbRow row) async {
    await _maybeFail();
    sent.add((table, row));
    final rows = tables[table]!;
    final i = rows.indexWhere((r) => r['id'] == id);
    if (i == -1) return null;
    rows[i] = {...rows[i], ...row};
    return Map.of(rows[i]);
  }

  @override
  Future<bool> delete(String table, String id) async {
    await _maybeFail();
    final rows = tables[table]!;
    final before = rows.length;
    rows.removeWhere((r) => r['id'] == id);
    return rows.length < before;
  }

  @override
  Future<DbRow?> loadProfile() async {
    await _maybeFail();
    final p = profile;
    return p == null ? null : Map.of(p);
  }

  @override
  Future<bool> updateProfile(DbRow row) async {
    await _maybeFail();
    sent.add(('profiles', row));
    final p = profile;
    if (p == null) return false;
    profile = {...p, ...row};
    return true;
  }

  @override
  Future<Object?> rpc(String function) async {
    await _maybeFail();
    rpcCalls++;
    if (seedResult != null) return seedResult;
    if (tables['holdings']!.isNotEmpty) return {'seeded': false, 'reason': 'portfolio is not empty'};
    for (final r in seedRows) {
      store('holdings', r);
    }
    store('activity_log', {'message': 'Loaded the demo portfolio'});
    return {'seeded': true, 'holdings': seedRows.length};
  }
}
