import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/model_backend_switch.dart';

import 'support/fake_mizan_api.dart';

/// Codex's reasoning effort (backend D43): chosen in the AI-models switch,
/// sent as `effort` with a debate or a lookup only for the Codex backend,
/// never invented, and shown only when Codex is the chosen backend.

AppState _state(FakeMizanApi api) => AppState(agentApi: api, clock: () => DateTime(2026, 12, 8, 10));

DebateRequest _req() => DebateRequest(ticker: 'OGDC', horizonDays: 2, level: 'L1');

void main() {
  group('requests', () {
    test('effort is in the JSON only when it is set', () {
      expect(_req().toJson().containsKey('effort'), isFalse);
      expect(DebateRequest(ticker: 'OGDC', horizonDays: 2, backend: 'codex', effort: 'low').toJson()['effort'], 'low');
      expect(LookupRequest(text: 'OGDC price').toJson().containsKey('effort'), isFalse);
      expect(LookupRequest(text: 'OGDC price', backend: 'codex', effort: 'high').toJson()['effort'], 'high');
    });

    test('the options map to the values the backend accepts', () {
      expect(ReasoningEffort.values.map((e) => e.id), [null, 'low', 'medium', 'high']);
    });
  });

  group('state', () {
    test('a Codex debate carries the chosen effort', () async {
      final api = FakeMizanApi();
      final app = _state(api);
      await app.setModelBackend(ModelBackend.codex);
      app.setReasoningEffort(ReasoningEffort.low);
      await app.runDebate(_req());
      expect(api.debates.single.backend, 'codex');
      expect(api.debates.single.effort, 'low');
      expect(api.debates.single.toJson()['effort'], 'low');
    });

    test('the default sends no effort, and neither do Claude or Local', () async {
      final api = FakeMizanApi();
      final app = _state(api);
      await app.setModelBackend(ModelBackend.codex);
      await app.runDebate(_req());
      expect(api.debates.last.effort, isNull);

      app.setReasoningEffort(ReasoningEffort.high);
      await app.setModelBackend(ModelBackend.claude);
      app.clearDebate();
      await app.runDebate(_req());
      expect(api.debates.last.backend, 'claude');
      expect(api.debates.last.effort, isNull);

      await app.setModelBackend(ModelBackend.local);
      app.clearDebate();
      await app.runDebate(_req());
      expect(api.debates.last.effort, isNull);
    });

    test('a lookup carries the effort for Codex only', () async {
      final api = FakeMizanApi();
      final app = _state(api);
      app.setReasoningEffort(ReasoningEffort.medium);
      await app.setModelBackend(ModelBackend.codex);
      await app.runLookup(LookupRequest(text: 'OGDC closing price last 3 days'));
      expect(api.lookups.last.effort, 'medium');
      await app.setModelBackend(ModelBackend.claude);
      await app.runLookup(LookupRequest(text: 'OGDC closing price last 3 days'));
      expect(api.lookups.last.effort, isNull);
    });

    test('changing the effort tells listeners', () {
      final app = _state(FakeMizanApi());
      var n = 0;
      app.addListener(() => n++);
      app.setReasoningEffort(ReasoningEffort.high);
      app.setReasoningEffort(ReasoningEffort.high);
      expect(n, 1);
      expect(app.reasoningEffort, ReasoningEffort.high);
    });
  });

  group('the control', () {
    Future<void> pump(WidgetTester tester, AppState app) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(AppTheme(
        palette: AppPalette.light,
        prefs: const AppPrefs(),
        setPrefs: (_) {},
        child: AppScope(
          state: app,
          child: MaterialApp(
            theme: buildMaterialTheme(AppPalette.light),
            home: const Scaffold(body: SingleChildScrollView(child: ModelBackendSwitch(expanded: true))),
          ),
        ),
      ));
      await tester.pump();
    }

    testWidgets('shows only for Codex and changes the state', (tester) async {
      final app = _state(FakeMizanApi());
      await pump(tester, app);
      expect(find.byKey(const Key('reasoning-effort')), findsNothing);
      await app.setModelBackend(ModelBackend.codex);
      await tester.pump();
      expect(find.byKey(const Key('reasoning-effort')), findsOneWidget);
      expect(find.text('CODEX EFFORT'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byKey(const Key('reasoning-effort')), matching: find.text('Low')));
      await tester.pump();
      expect(app.reasoningEffort, ReasoningEffort.low);
      await app.setModelBackend(ModelBackend.claude);
      await tester.pump();
      expect(find.byKey(const Key('reasoning-effort')), findsNothing);
    });
  });
}
