import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/pages/agents_page.dart';
import 'package:portfolio_app/services/mizan_api.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/model_backend_switch.dart';
import 'package:portfolio_app/widgets/nav_bar.dart';

import 'support/fake_mizan_api.dart';
import 'support/fake_supabase_gateway.dart';

/// The AI-models switch (Local / Claude / Codex, D15) and saved debates:
/// the choice goes with every debate and is saved per user, a finished
/// debate is saved with the backend that ran it, failures are shown and
/// rolled back, and the Supabase rows map both ways.

class _FailingBackendSaves extends DemoRepository {
  bool failBackend = false;
  bool failDebates = false;

  @override
  Future<void> saveModelBackend(ModelBackend backend) async {
    if (failBackend) throw const RepositoryException('network down');
    return super.saveModelBackend(backend);
  }

  @override
  Future<SavedDebate> saveDebate(SavedDebate debate) async {
    if (failDebates) throw const RepositoryException('debate_sessions does not exist');
    return super.saveDebate(debate);
  }
}

AppState _state(FakeMizanApi api, [PortfolioRepository? repo]) =>
    AppState(agentApi: api, repository: repo, clock: () => DateTime(2026, 12, 5, 10));

DebateRequest _req() => DebateRequest(ticker: 'OGDC', horizonDays: 2, level: 'L1');

Future<void> _pump(WidgetTester tester, AppState state, Widget child, {Size size = const Size(1280, 2400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppTheme(
    palette: AppPalette.light,
    prefs: const AppPrefs(),
    setPrefs: (_) {},
    child: AppScope(
      state: state,
      child: MaterialApp(theme: buildMaterialTheme(AppPalette.light), home: Scaffold(body: child)),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('state', () {
    test('the default is Local, and every debate carries the menu choice', () async {
      final api = FakeMizanApi();
      final app = _state(api);
      expect(app.modelBackend, ModelBackend.local);
      await app.setModelBackend(ModelBackend.claude);
      await app.runDebate(_req());
      await app.setModelBackend(ModelBackend.codex);
      app.clearDebate();
      await app.runDebate(_req());
      expect(api.debates.map((r) => r.backend), ['claude', 'codex']);
      expect(api.debates.first.toJson()['backend'], 'claude');
      // A request that names its own backend keeps it.
      app.clearDebate();
      await app.runDebate(DebateRequest(ticker: 'OGDC', horizonDays: 2, backend: 'local'));
      expect(api.debates.last.backend, 'local');
    });

    test('the choice is saved, and a failed save rolls back with a message', () async {
      final repo = _FailingBackendSaves();
      final app = _state(FakeMizanApi(), repo);
      await app.setModelBackend(ModelBackend.codex);
      expect(await repo.loadModelBackend(), ModelBackend.codex);
      repo.failBackend = true;
      await app.setModelBackend(ModelBackend.claude);
      expect(app.modelBackend, ModelBackend.codex);
      expect(app.modelBackendError, contains('network down'));
    });

    test('a finished debate is saved with its backend, and can be opened and deleted', () async {
      final repo = _FailingBackendSaves();
      final app = _state(FakeMizanApi(), repo);
      await app.setModelBackend(ModelBackend.claude);
      await app.runDebate(_req());
      await pumpEventQueue();
      expect(app.savedDebates, hasLength(1));
      final saved = app.savedDebates.single;
      expect(saved.backend, ModelBackend.claude);
      expect(saved.runId, app.debateResult!.run.runId);
      expect(saved.payload['warning'], app.debateResult!.warning);
      expect(app.debateSaveError, isNull);

      app.clearDebate();
      app.showSavedDebate(saved);
      expect(app.debateStatus, DebateStatus.done);
      expect(app.debateResult!.run.runId, saved.runId);
      expect(app.debateRequest!.backend, 'claude');

      await app.deleteSavedDebate(saved);
      expect(app.savedDebates, isEmpty);
      expect(await repo.loadDebates(), isEmpty);
    });

    test('a debate that cannot be saved is still shown, and says it was not saved', () async {
      final repo = _FailingBackendSaves()..failDebates = true;
      final app = _state(FakeMizanApi(), repo);
      await app.runDebate(_req());
      await pumpEventQueue();
      expect(app.debateStatus, DebateStatus.done);
      expect(app.savedDebates, isEmpty);
      expect(app.debateSaveError, contains('not saved'));
    });

    test('a failed debate is not saved', () async {
      final repo = _FailingBackendSaves();
      final app = _state(FakeMizanApi(debateFailure: MizanApiFailure.notConfigured()), repo);
      await app.runDebate(_req());
      await pumpEventQueue();
      expect(await repo.loadDebates(), isEmpty);
    });

    test('checkBackends reads what the debate service has set up', () async {
      final api = FakeMizanApi();
      final app = _state(api);
      await app.checkBackends();
      expect(app.backendsState, LookupState.ready);
      expect(app.statusOf(ModelBackend.codex)!.configured, isFalse);
      api.backendsFailure = MizanApiFailure.notConfigured();
      await app.checkBackends();
      expect(app.backendsState, LookupState.error);
    });
  });

  group('Supabase', () {
    test('the profile column and the debate rows map both ways', () async {
      final gw = FakeSupabaseGateway();
      final repo = SupabaseRepository(gw);
      expect(await repo.loadModelBackend(), ModelBackend.local); // migration 5 not applied yet: no column
      await repo.saveModelBackend(ModelBackend.codex);
      expect(gw.sent.last.$1, 'profiles');
      expect(gw.sent.last.$2, {'model_backend': 'codex'});
      expect(await repo.loadModelBackend(), ModelBackend.codex);

      final result = recordedDebate('ok');
      final debate = SavedDebate.fromResult(result, _req(), ModelBackend.claude)!;
      final row = savedDebateToRow(debate);
      expect(row.keys, isNot(contains('user_id')));
      expect(row['backend'], 'claude');
      expect(row['as_of'], result.run.asOf);
      final stored = await repo.saveDebate(debate);
      expect(stored.id, isNotNull);
      expect(stored.result.run.runId, result.run.runId);
      expect((await repo.loadDebates()).single.faithComposite, debate.faithComposite);
      expect(gw.lastOrder['debate_sessions'], [('created_at', false)]);
      await repo.deleteDebate(stored.id!);
      expect(await repo.loadDebates(), isEmpty);
    });

    test('an unknown backend value reads as Local', () {
      expect(modelBackendFromProfileRow({'model_backend': 'gemini'}), ModelBackend.local);
    });
  });

  group('API', () {
    test('GET /model/backends on the debate service', () async {
      Uri? asked;
      final api = HttpMizanApi(Uri.parse('http://localhost:8000'),
          debateUrl: Uri.parse('http://localhost:8001'),
          client: MockClient((r) async {
            asked = r.url;
            return http.Response(
                jsonEncode({
                  'default': '',
                  'backends': [
                    {'id': 'local', 'provider': 'ollama', 'model': 'qwen3:8b', 'configured': true, 'is_default': true},
                    {'id': 'claude', 'provider': 'claude_cli', 'model': 'sonnet', 'configured': false, 'problem': 'not on PATH'},
                    {'id': 'codex', 'provider': 'codex_cli', 'model': '', 'configured': true},
                  ],
                }),
                200,
                headers: {'content-type': 'application/json'});
          }));
      final list = await api.backends();
      expect(asked.toString(), 'http://localhost:8001/model/backends');
      expect(list.map((b) => b.backend), ModelBackend.values);
      expect(list[1].problem, 'not on PATH');
      expect(list[0].isDefault, isTrue);
    });
  });

  group('UI', () {
    testWidgets('the side menu switch changes the models', (tester) async {
      final app = _state(FakeMizanApi());
      await _pump(tester, app, Row(children: [
        NavRail(current: Destination.agents, onSelect: (_) {}, expanded: true, pendingCount: 0, onOpenPalette: () {}),
        const Expanded(child: SizedBox()),
      ]));
      expect(find.byKey(const Key('model-backend-switch')), findsOneWidget);
      await tester.tap(find.text('Claude'));
      await tester.pump();
      expect(app.modelBackend, ModelBackend.claude);
    });

    testWidgets('the collapsed rail has a menu with the three choices', (tester) async {
      final app = _state(FakeMizanApi());
      await _pump(tester, app, Row(children: [
        NavRail(current: Destination.agents, onSelect: (_) {}, expanded: false, pendingCount: 0, onOpenPalette: () {}),
        const Expanded(child: SizedBox()),
      ]));
      await tester.tap(find.byKey(const Key('model-backend-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Codex').last);
      await tester.pumpAndSettle();
      expect(app.modelBackend, ModelBackend.codex);
    });

    testWidgets('Settings panel shows what the debate service has set up', (tester) async {
      final app = _state(FakeMizanApi());
      await _pump(tester, app, const SingleChildScrollView(child: ModelBackendPanel()));
      await tester.pump();
      expect(find.textContaining('Set up: ollama, qwen3:8b'), findsOneWidget);
      expect(find.textContaining("Not set up: 'codex' is not on PATH."), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-backend-codex')));
      await tester.pump();
      expect(app.modelBackend, ModelBackend.codex);
    });

    testWidgets('the debate form names the models, and saved debates open again', (tester) async {
      final app = _state(FakeMizanApi());
      await tester.runAsync(() async {
        await app.setModelBackend(ModelBackend.claude);
        await app.runDebate(_req());
        await pumpEventQueue();
      });
      await _pump(tester, app, const AgentsPage(), size: const Size(1280, 6000));
      expect(find.textContaining('Runs on Claude models'), findsOneWidget);
      expect(find.text('Saved debates (1)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('saved-debates-open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('OGDC · as of'), findsOneWidget);
      expect(find.textContaining('· Claude ·'), findsOneWidget);
    });
  });
}
