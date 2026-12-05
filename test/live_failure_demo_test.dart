import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/pages/agents_page.dart';
import 'package:portfolio_app/services/mizan_api.dart';
import 'package:portfolio_app/theme/app_theme.dart';

/// The failure demo (plan step 9, part 5) end to end: the Agents page, the
/// real HttpMizanApi, and a scripted backend behind a MockClient that can be
/// stopped, lose its model, refuse an unknown ticker, and find too little
/// evidence for 2026-09-01. Nothing here reaches the network.

class _ScriptedBackend {
  bool stopped = false;
  bool modelDown = false;
  final List<Map<String, Object?>> asks = [];

  late final MockClient client = MockClient((r) async {
    if (stopped) throw http.ClientException('XMLHttpRequest error', r.url);
    http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status);
    switch (r.url.path) {
      case '/health':
        return modelDown ? json({'detail': 'Ollama is not reachable'}, 503) : json({'status': 'ok'});
      case '/tickers':
        return json([
          {'ticker': 'SYS', 'name': 'Systems Ltd'},
        ]);
      case '/ask':
        final body = (jsonDecode(r.body) as Map).cast<String, Object?>();
        asks.add(body);
        if (body['ticker'] != 'SYS') return json({'detail': 'Unknown ticker: ${body['ticker']}'}, 404);
        if (modelDown) return json({'detail': 'Ollama is not reachable'}, 503);
        final none = body['as_of'] == '2026-09-01';
        return json({
          'ticker': 'SYS',
          'as_of': body['as_of'],
          'answer': none ? 'Not enough evidence as of this date.' : 'Scripted answer.',
          'claims': none
              ? []
              : [
                  {'text': 'Scripted claim.', 'evidence_ids': ['E1']},
                ],
          'evidence': none
              ? []
              : [
                  {'id': 'E1', 'ticker': 'SYS', 'source': 'Scripted source', 'type': 'filing',
                    'date': '2026-08-20', 'text': 'Scripted evidence.'},
                ],
          'cited_ids': none ? [] : ['E1'],
          'insufficient_evidence': none,
          'model': 'scripted-model',
          'timings_ms': {'retrieval': 10, 'model': 2000},
          'tokens_per_second': 9.5,
          'prompt_tokens': 100,
          'completion_tokens': 20,
          'context': 4096,
          'attempts': 1,
        });
    }
    return json({'detail': 'Not Found'}, 404);
  });
}

Future<(AppState, _ScriptedBackend)> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final backend = _ScriptedBackend();
  final state = AppState(
    agentApi: HttpMizanApi(Uri.parse('http://localhost:8000'), client: backend.client),
    clock: () => DateTime(2026, 10, 16, 9, 30),
  );
  await tester.pumpWidget(
    AppTheme(
      palette: AppPalette.dark,
      prefs: const AppPrefs(brightness: AppBrightness.dark),
      setPrefs: (_) {},
      child: AppScope(
        state: state,
        child: MaterialApp(
          theme: buildMaterialTheme(AppPalette.dark),
          home: const Scaffold(body: AgentsPage()),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return (state, backend);
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextFormField));

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _ask(WidgetTester tester, {String? ticker, String question = 'Is revenue growing?'}) async {
  if (ticker != null) await tester.enterText(_field('ask-ticker'), ticker);
  await tester.enterText(_field('ask-question'), question);
  // Leave the field before pressing the button, as a click does: a focused
  // field scrolls itself back on screen, and the list ignores taps while it
  // scrolls.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await _tap(tester, 'ask-submit');
}

Finder _inError(String text) =>
    find.descendant(of: find.byKey(const ValueKey('ask-error')), matching: find.text(text));

void main() {
  testWidgets('backend stopped: clear error, no crash, recovers when it is back', (tester) async {
    final (_, backend) = await _pump(tester);
    backend.stopped = true;
    await _tap(tester, 'backend-check');
    expect(find.textContaining('Backend not reachable · checked 09:30'), findsOneWidget);

    await _ask(tester, ticker: 'SYS');
    expect(tester.takeException(), isNull);
    expect(_inError('Backend not reachable'), findsOneWidget);
    expect(find.textContaining('http://localhost:8000'), findsWidgets);
    expect(_inError('XMLHttpRequest error'), findsOneWidget);

    backend.stopped = false;
    await _tap(tester, 'backend-check');
    expect(find.textContaining('Reachable · checked'), findsOneWidget);
    await _tap(tester, 'ask-retry');
    expect(find.text('Scripted answer.'), findsOneWidget);
  });

  testWidgets('unknown ticker: the 404 detail is shown', (tester) async {
    final (_, backend) = await _pump(tester);
    await _tap(tester, 'try-unknown-ticker');
    await _ask(tester);
    expect(backend.asks.single['ticker'], 'ZZZZ');
    expect(_inError('Unknown ticker'), findsOneWidget);
    expect(_inError('Unknown ticker: ZZZZ'), findsOneWidget);
    expect(_inError('Backend said (HTTP 404)'), findsOneWidget);
  });

  testWidgets('as of 2026-09-01: insufficient evidence, said plainly', (tester) async {
    final (_, backend) = await _pump(tester);
    await _tap(tester, 'try-no-evidence');
    await _ask(tester, ticker: 'SYS');
    expect(backend.asks.single['as_of'], '2026-09-01');
    expect(find.byKey(const ValueKey('ask-insufficient')), findsOneWidget);
    expect(find.textContaining('too little evidence for SYS as of 01 Sep 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-error')), findsNothing);
  });

  testWidgets('model not running: the 503 is named', (tester) async {
    final (_, backend) = await _pump(tester);
    backend.modelDown = true;
    await _tap(tester, 'backend-check');
    expect(find.textContaining('Model not running · checked'), findsOneWidget);
    await _ask(tester, ticker: 'SYS');
    expect(_inError('Model not running'), findsOneWidget);
    expect(_inError('Ollama is not reachable'), findsOneWidget);
  });

  testWidgets('a normal ask through the HTTP client shows the cited answer', (tester) async {
    final (state, _) = await _pump(tester);
    await _ask(tester, ticker: 'sys');
    expect(state.askStatus, AskStatus.answered);
    expect(find.text('Scripted answer.'), findsOneWidget);
    await _tap(tester, 'ask-ev-0-E1');
    expect(find.text('Scripted evidence.'), findsWidgets);
  });
}
