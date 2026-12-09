import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../models/advisor.dart' show SavedProposal;
import '../models/model_backend.dart';
import '../models/models.dart';
import '../models/profile.dart';
import 'repository.dart';
import 'supabase_mappers.dart';

/// The handful of table operations [SupabaseRepository] needs. The real one
/// is [SupabaseClientGateway]; tests pass an in-memory fake, so the
/// repository runs without a network.
///
/// Every query is also limited by row-level security to the signed-in user's
/// own rows (CLAUDE.md rule 6).
abstract class SupabaseGateway {
  /// All rows of [table], ordered by [orderBy] (column, ascending) pairs.
  Future<List<DbRow>> select(String table, {List<(String, bool)> orderBy = const []});

  /// Inserts [row] and returns the stored row.
  Future<DbRow> insert(String table, DbRow row);

  /// Inserts [rows] in one statement (all or none) and returns the stored
  /// rows in the same order.
  Future<List<DbRow>> insertMany(String table, List<DbRow> rows);

  /// Inserts [row], or updates the row that clashes with it on the
  /// [onConflict] columns (comma-separated), and returns the stored row.
  Future<DbRow> upsert(String table, DbRow row, {required String onConflict});

  /// Updates the row with this [id] and returns it, or null if none matched.
  Future<DbRow?> update(String table, String id, DbRow row);

  /// Deletes the row with this [id]; returns whether one was deleted.
  Future<bool> delete(String table, String id);

  /// The signed-in user's `profiles` row, or null if there is none.
  Future<DbRow?> loadProfile();

  /// Updates the signed-in user's `profiles` row; returns whether it existed.
  Future<bool> updateProfile(DbRow row);

  /// Calls a database function with no arguments and returns its result.
  Future<Object?> rpc(String function);
}

/// [SupabaseGateway] over the app's Supabase client. Needs
/// `Supabase.initialize` to have run.
class SupabaseClientGateway implements SupabaseGateway {
  SupabaseClientGateway([sb.SupabaseClient? client]) : _client = client ?? sb.Supabase.instance.client;

  final sb.SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const RepositoryException('You are signed out. Sign in again.', code: 'signed_out');
    }
    return id;
  }

  @override
  Future<List<DbRow>> select(String table, {List<(String, bool)> orderBy = const []}) async {
    sb.PostgrestTransformBuilder<List<DbRow>> query = _client.from(table).select();
    for (final (column, ascending) in orderBy) {
      query = query.order(column, ascending: ascending);
    }
    return await query;
  }

  @override
  Future<DbRow> insert(String table, DbRow row) => _client.from(table).insert(row).select().single();

  /// PostgREST inserts a JSON array in one statement, so a failing row
  /// stores none; the rows come back in the order sent.
  @override
  Future<List<DbRow>> insertMany(String table, List<DbRow> rows) async =>
      List<DbRow>.from(await _client.from(table).insert(rows).select());

  @override
  Future<DbRow> upsert(String table, DbRow row, {required String onConflict}) =>
      _client.from(table).upsert(row, onConflict: onConflict).select().single();

  @override
  Future<DbRow?> update(String table, String id, DbRow row) async {
    final rows = await _client.from(table).update(row).eq('id', id).select();
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<bool> delete(String table, String id) async {
    final rows = await _client.from(table).delete().eq('id', id).select('id');
    return rows.isNotEmpty;
  }

  @override
  Future<DbRow?> loadProfile() => _client.from('profiles').select().eq('user_id', _uid).maybeSingle();

  @override
  Future<bool> updateProfile(DbRow row) async {
    final rows = await _client.from('profiles').update(row).eq('user_id', _uid).select('user_id');
    return rows.isNotEmpty;
  }

  @override
  Future<Object?> rpc(String function) => _client.rpc<Object?>(function);
}

/// [PortfolioRepository] on the Supabase tables in `supabase/migrations/`.
///
/// Models are checked against the tables' check constraints before anything
/// is sent, and every failure comes out as a [RepositoryException] whose
/// message can be shown as it is.
class SupabaseRepository implements PortfolioRepository {
  SupabaseRepository(this._db, {this.timeout = defaultTimeout});

  final SupabaseGateway _db;

  /// How long any one call may take before it fails with a timeout message.
  final Duration timeout;

  static const Duration defaultTimeout = Duration(seconds: 15);

  /// Profile writes run one after another, so the last setting changed is
  /// the last one saved even if an earlier request is slow.
  Future<void> _profileWrites = Future<void>.value();

  static const _holdings = 'holdings';
  static const _liabilities = 'liabilities';
  static const _goals = 'goals';
  static const _committees = 'committees';
  static const _activity = 'activity_log';
  static const _snapshots = 'net_worth_snapshots';
  static const _debates = 'debate_sessions';
  static const _proposals = 'portfolio_proposals';

  /// Oldest first, then by name: rows seeded in one statement share their
  /// `created_at`, and the name keeps their order stable between loads.
  static const _byCreation = [('created_at', true), ('name', true)];

  // --- profile ----------------------------------------------------------------

  @override
  Future<UserProfile> loadProfile() => _guard(() async {
        final row = await _db.loadProfile();
        if (row == null) {
          throw const RepositoryException(
            'Your profile was not found. Sign out and sign in again; if this keeps happening, '
            'the account was created without its profile row.',
            code: 'profile_missing',
          );
        }
        return profileFromRow(row);
      });

  @override
  Future<void> saveProfile(UserProfile profile) {
    final write = _profileWrites.then((_) => _guard(() async {
          if (!await _db.updateProfile(profileToRow(profile))) {
            throw const RepositoryException(
              'Your settings could not be saved because your profile was not found. '
              'Sign out and sign in again.',
              code: 'profile_missing',
            );
          }
        }));
    // The next write waits for this one but not for its outcome.
    _profileWrites = write.then((_) {}, onError: (_) {});
    return write;
  }

  /// Sends only the rate columns, through the same queue as [saveProfile].
  @override
  Future<void> saveRates(UserProfile profile) {
    final write = _profileWrites.then((_) => _guard(() async {
          _check(profileProblem(profile));
          if (!await _db.updateProfile(ratesToRow(profile))) {
            throw const RepositoryException(
              'Your rates could not be saved because your profile was not found. '
              'Sign out and sign in again.',
              code: 'profile_missing',
            );
          }
        }));
    _profileWrites = write.then((_) {}, onError: (_) {});
    return write;
  }

  /// Sends only the investor columns (migration 000006), through the same
  /// queue as [saveProfile].
  @override
  Future<void> saveInvestor(InvestorProfile investor) {
    final write = _profileWrites.then((_) => _guard(() async {
          _check(investorProblem(investor));
          if (!await _db.updateProfile(investorToRow(investor))) {
            throw const RepositoryException(
              'Your answers could not be saved because your profile was not found. '
              'Sign out and sign in again.',
              code: 'profile_missing',
            );
          }
        }));
    _profileWrites = write.then((_) {}, onError: (_) {});
    return write;
  }

  @override
  Future<SavedProposal> saveProposal(SavedProposal proposal) =>
      _guard(() async => proposalFromRow(await _db.insert(_proposals, proposalToRow(proposal))));

  // --- model backend and saved debates (D15, migration 000005) -----------------

  @override
  Future<ModelBackend> loadModelBackend() => _guard(() async {
        final row = await _db.loadProfile();
        return row == null ? ModelBackend.local : modelBackendFromProfileRow(row);
      });

  /// Only the `model_backend` column, through the profile write queue.
  @override
  Future<void> saveModelBackend(ModelBackend backend) {
    final write = _profileWrites.then((_) => _guard(() async {
          if (!await _db.updateProfile({'model_backend': backend.id})) {
            throw const RepositoryException(
              'Your model choice could not be saved because your profile was not found. Sign out and sign in again.',
              code: 'profile_missing',
            );
          }
        }));
    _profileWrites = write.then((_) {}, onError: (_) {});
    return write;
  }

  @override
  Future<List<SavedDebate>> loadDebates() => _guard(() async =>
      (await _db.select(_debates, orderBy: const [('created_at', false)])).map(savedDebateFromRow).toList());

  @override
  Future<SavedDebate> saveDebate(SavedDebate debate) =>
      _guard(() async => savedDebateFromRow(await _db.insert(_debates, savedDebateToRow(debate))));

  @override
  Future<void> deleteDebate(String id) => _delete(_debates, id, 'debate');

  // --- holdings ---------------------------------------------------------------

  @override
  Future<List<Holding>> loadHoldings() =>
      _guard(() async => (await _db.select(_holdings, orderBy: _byCreation)).map(holdingFromRow).toList());

  @override
  Future<Holding> addHolding(Holding holding) => _guard(() async {
        _check(holdingProblem(holding));
        return holdingFromRow(await _db.insert(_holdings, holdingToRow(holding)));
      });

  /// One insert statement for every row, so a refused row stores none.
  @override
  Future<List<Holding>> addHoldings(List<Holding> holdings) => _guard(() async {
        if (holdings.isEmpty) return const <Holding>[];
        for (final h in holdings) {
          _check(holdingProblem(h));
        }
        final rows = await _db.insertMany(_holdings, [for (final h in holdings) holdingToRow(h)]);
        if (rows.length != holdings.length) {
          throw RepositoryException(
            'The database stored ${rows.length} of ${holdings.length} holdings. Reload to see what was kept.',
            code: 'bad_reply',
          );
        }
        return rows.map(holdingFromRow).toList();
      });

  @override
  Future<Holding> updateHolding(Holding holding) => _guard(() async {
        _check(holdingProblem(holding));
        final row = await _db.update(_holdings, _savedId(holding.id, 'holding'), holdingToRow(holding));
        return holdingFromRow(row ?? _notFound('holding'));
      });

  @override
  Future<void> deleteHolding(String id) => _delete(_holdings, id, 'holding');

  @override
  Future<void> saveHolding(Holding holding) =>
      isDatabaseId(holding.id) ? updateHolding(holding) : addHolding(holding);

  // --- liabilities ------------------------------------------------------------

  @override
  Future<List<Liability>> loadLiabilities() => _guard(
      () async => (await _db.select(_liabilities, orderBy: _byCreation)).map(liabilityFromRow).toList());

  @override
  Future<Liability> addLiability(Liability liability) => _guard(() async {
        _check(liabilityProblem(liability));
        return liabilityFromRow(await _db.insert(_liabilities, liabilityToRow(liability)));
      });

  @override
  Future<Liability> updateLiability(Liability liability) => _guard(() async {
        _check(liabilityProblem(liability));
        final row = await _db.update(
            _liabilities, _savedId(liability.id, 'liability'), liabilityToRow(liability));
        return liabilityFromRow(row ?? _notFound('liability'));
      });

  @override
  Future<void> deleteLiability(String id) => _delete(_liabilities, id, 'liability');

  @override
  Future<void> saveLiability(Liability liability) =>
      isDatabaseId(liability.id) ? updateLiability(liability) : addLiability(liability);

  // --- goals ------------------------------------------------------------------

  @override
  Future<List<Goal>> loadGoals() =>
      _guard(() async => (await _db.select(_goals, orderBy: _byCreation)).map(goalFromRow).toList());

  @override
  Future<Goal> addGoal(Goal goal) => _guard(() async {
        _check(goalProblem(goal));
        return goalFromRow(await _db.insert(_goals, goalToRow(goal)));
      });

  @override
  Future<Goal> updateGoal(Goal goal) => _guard(() async {
        _check(goalProblem(goal));
        final row = await _db.update(_goals, _savedId(goal.id, 'goal'), goalToRow(goal));
        return goalFromRow(row ?? _notFound('goal'));
      });

  @override
  Future<void> deleteGoal(String id) => _delete(_goals, id, 'goal');

  @override
  Future<void> saveGoal(Goal goal) => isDatabaseId(goal.id) ? updateGoal(goal) : addGoal(goal);

  // --- committees -------------------------------------------------------------

  @override
  Future<List<Committee>> loadCommittees() => _guard(
      () async => (await _db.select(_committees, orderBy: _byCreation)).map(committeeFromRow).toList());

  @override
  Future<Committee> addCommittee(Committee committee) => _guard(() async {
        _check(committeeProblem(committee));
        return committeeFromRow(await _db.insert(_committees, committeeToRow(committee)));
      });

  @override
  Future<Committee> updateCommittee(Committee committee) => _guard(() async {
        _check(committeeProblem(committee));
        final row = await _db.update(
            _committees, _savedId(committee.id, 'committee'), committeeToRow(committee));
        return committeeFromRow(row ?? _notFound('committee'));
      });

  @override
  Future<void> deleteCommittee(String id) => _delete(_committees, id, 'committee');

  @override
  Future<void> saveCommittee(Committee committee) =>
      isDatabaseId(committee.id) ? updateCommittee(committee) : addCommittee(committee);

  // --- activity log (add-only) and seed ---------------------------------------

  @override
  Future<List<ActivityEntry>> loadActivity() => _guard(() async =>
      (await _db.select(_activity, orderBy: const [('created_at', false)])).map(activityFromRow).toList());

  @override
  Future<void> addActivity(ActivityEntry entry) => _guard(() async {
        _check(activityProblem(entry));
        await _db.insert(_activity, activityToRow(entry));
      });

  /// Calls `seed_demo_portfolio()`, which answers `{"seeded": true, ...}` or
  /// `{"seeded": false, ...}` when the account already has holdings.
  @override
  Future<bool> seedDemoPortfolio() => _guard(() async {
        final result = await _db.rpc('seed_demo_portfolio');
        if (result is Map && result['seeded'] is bool) return result['seeded'] as bool;
        throw RepositoryException(
          'The demo portfolio request gave an answer the app does not understand ($result).',
          code: 'bad_reply',
        );
      });

  // --- net-worth snapshots (D11) ---------------------------------------------

  @override
  Future<List<NetWorthSnapshot>> loadSnapshots() => _guard(() async =>
      (await _db.select(_snapshots, orderBy: const [('snapshot_date', true)])).map(snapshotFromRow).toList());

  /// An upsert on `(user_id, snapshot_date)`: one row per user per day, the
  /// last write of the day wins.
  @override
  Future<NetWorthSnapshot> saveTodaySnapshot(
    double totalAssets,
    double totalLiabilities,
    double netWorth, {
    required DateTime today,
  }) =>
      _guard(() async {
        _check(snapshotProblem(totalAssets, totalLiabilities, netWorth));
        final row = snapshotToRow(NetWorthSnapshot(
          date: DateTime(today.year, today.month, today.day),
          totalAssets: totalAssets,
          totalLiabilities: totalLiabilities,
          netWorth: netWorth,
        ));
        return snapshotFromRow(await _db.upsert(_snapshots, row, onConflict: 'user_id,snapshot_date'));
      });

  // --- helpers ----------------------------------------------------------------

  Future<void> _delete(String table, String id, String what) => _guard(() async {
        if (!await _db.delete(table, _savedId(id, what))) _notFound(what);
      });

  static void _check(String? problem) {
    if (problem != null) throw RepositoryException(problem, code: 'invalid');
  }

  /// Rows loaded from the database always have a uuid id; anything else was
  /// never saved, so there is nothing to update or delete.
  static String _savedId(String id, String what) {
    if (!isDatabaseId(id)) {
      throw RepositoryException('This $what has not been saved yet, so it cannot be changed.',
          code: 'not_saved');
    }
    return id;
  }

  static Never _notFound(String what) => throw RepositoryException(
        'This $what no longer exists. Reload and try again.',
        code: 'not_found',
      );

  /// Runs [body] and turns any failure into a [RepositoryException]. A call
  /// that gets no answer within [timeout] fails too, so no loading state or
  /// busy button waits forever.
  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body().timeout(timeout);
    } on RepositoryException {
      rethrow;
    } on TimeoutException {
      throw RepositoryException(timeoutMessage(timeout), code: RepositoryException.timeoutCode);
    } catch (e) {
      throw RepositoryException(describeDataError(e), code: _codeOf(e));
    }
  }

  /// Session problems get one code, whichever way the server reported them,
  /// so `AppState` can send the user back to sign-in.
  static String? _codeOf(Object e) {
    if (isSessionError(e)) return RepositoryException.sessionExpiredCode;
    return e is sb.PostgrestException ? e.code : null;
  }
}

/// Shown when the server did not answer in time. A write may still have
/// landed, so it says how to find out rather than claim nothing changed.
String timeoutMessage(Duration timeout) =>
    'The server did not answer within ${timeout.inSeconds} seconds. Check your internet '
    'connection and try again; if you were saving a change, reload to see whether it was kept.';

/// Whether [error] means the server no longer accepts the session: an
/// expired or revoked token (PostgREST `PGRST301`/`PGRST303`, HTTP 401, or a
/// "JWT expired" message).
bool isSessionError(Object error) {
  if (error is! sb.PostgrestException) return false;
  return const {'PGRST301', 'PGRST303', '401'}.contains(error.code) ||
      error.message.toLowerCase().contains('jwt expired');
}

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);

/// Whether [id] is a database uuid rather than an id made up on the device.
bool isDatabaseId(String id) => _uuid.hasMatch(id);

/// Turns a database or network error into a sentence a user can act on.
/// Codes are Postgres SQLSTATEs and PostgREST `PGRST` codes.
String describeDataError(Object error) {
  if (error is RepositoryException) return error.message;
  if (error is FormatException) {
    return 'Some saved data could not be read (${error.message}). Nothing was changed.';
  }
  if (error is sb.PostgrestException) {
    final constraint = RegExp(r'constraint "([^"]+)"').firstMatch(error.message)?[1];
    final which = constraint == null ? '' : ' ($constraint)';
    if (isSessionError(error)) return 'Your session has expired. Sign in again.';
    switch (error.code) {
      case '23514':
        return 'The database refused a value that is out of range$which. Check the numbers and try again.';
      case '23502':
        return 'A required field is missing$which.';
      case '23505':
        return 'This entry already exists$which.';
      case '22P02':
        return 'A value is in the wrong format.';
      case '22003':
        return 'A number is too large to save.';
      case '42501':
        return 'You do not have permission to change this. Sign out and sign in again.';
      case 'PGRST116':
        return 'The entry was not found. Reload and try again.';
    }
    return 'The database refused the request: ${error.message}';
  }
  // The http client failed before the server answered: no network, DNS, CORS.
  return 'Could not reach the server. Check your internet connection and try again.';
}
