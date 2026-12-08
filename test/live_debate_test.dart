import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/pages/agents_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/common_widgets.dart';

import 'support/fake_mizan_api.dart';

/// The live debate on the Agents page (D14), built from recorded runs of
/// the real debate service: the warning, plain vs final prediction, the four
/// faithfulness scores, both sides' claims with evidence ids and verdicts,
/// the judge, the contested and hold states, every failure, and demo mode
/// left as it was.

Future<void> _pump(WidgetTester tester, AppState state, {Size size = const Size(1280, 6000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppTheme(
      palette: AppPalette.light,
      prefs: const AppPrefs(),
      setPrefs: (_) {},
      child: AppScope(
        state: state,
        child: MaterialApp(
          theme: buildMaterialTheme(AppPalette.light),
          home: const Scaffold(body: AgentsPage()),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextFormField));

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _run(WidgetTester tester, {String ticker = 'OGDC', String? asOf}) async {
  await tester.enterText(_field('debate-ticker'), ticker);
  if (asOf != null) await tester.enterText(_field('debate-as-of'), asOf);
  await tester.pump();
  await _tap(tester, 'debate-submit');
}

AppState _live(FakeMizanApi api) => AppState(agentApi: api, clock: () => DateTime(2026, 12, 1, 10, 15));

String _text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  testWidgets('demo mode: no debate section and nothing sent', (tester) async {
    await _pump(tester, AppState());
    expect(find.byKey(const ValueKey('live-debate')), findsNothing);
  });

  testWidgets('live: the section, its service URL and the empty state', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    expect(find.byKey(const ValueKey('live-debate')), findsOneWidget);
    expect(_text(tester, 'debate-service-url'), 'Debate service: http://fake-debate.test');
    expect(find.byKey(const ValueKey('debate-empty')), findsOneWidget);
    expect(api.debates, isEmpty);
  });

  testWidgets('an empty ticker is refused inline and nothing is sent', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    await _tap(tester, 'debate-submit');
    expect(
      find.descendant(of: find.byKey(const ValueKey('live-debate')), matching: find.text('Pick or type a ticker.')),
      findsOneWidget,
    );
    expect(api.debates, isEmpty);
  });

  testWidgets('the request carries the form: ticker, date, horizon, level and the menu backend', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    await tester.tap(find.text('5 days'));
    await tester.tap(find.text('L2'));
    await tester.pump();
    await _run(tester, ticker: 'ogdc', asOf: '2026-10-09');
    final sent = api.debates.single;
    expect(sent.toJson(), {
      'ticker': 'OGDC',
      'as_of': '2026-10-09',
      'horizon_days': 5,
      'faithful': true,
      'level': 'L2',
      'backend': 'local',
    });
  });

  testWidgets('a recorded run: warning, predictions, four scores, claims and the judge', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    await _run(tester);

    expect(find.byKey(const ValueKey('debate-result')), findsOneWidget);
    // The AI warning the backend sent, as sent.
    expect(find.textContaining('This is AI. It can be wrong and you can lose money.'), findsOneWidget);
    // Plain vs final.
    final plain = find.byKey(const ValueKey('debate-plain'));
    final fin = find.byKey(const ValueKey('debate-final'));
    expect(find.descendant(of: plain, matching: find.text('Up')), findsOneWidget);
    expect(find.descendant(of: fin, matching: find.text('Up')), findsOneWidget);
    expect(find.descendant(of: plain, matching: find.text('Range -3.64% to +2.94%')), findsOneWidget);
    // The four scores; flip did not run at L0 and says why, with no number.
    expect(_text(tester, 'faith-score-grounding'), '0.80');
    expect(_text(tester, 'faith-score-alignment'), '1.00');
    expect(_text(tester, 'faith-score-decision'), '1.00');
    expect(_text(tester, 'faith-score-flip'), 'not run');
    expect(find.text('Not run at L0: it needs level L2.'), findsOneWidget);
    expect(find.textContaining('Composite 0.80 (weakest: Grounding)'), findsOneWidget);
    // The grounding failure is shown, with whose claim and which evidence.
    expect(find.textContaining('bull · B1 · OGDC-IND-2026-10-09: numbers_used says 1.5 %'), findsOneWidget);
    // Both sides' claims, their evidence ids and the judge's verdict on each.
    for (final id in ['B1', 'B2', 'R1', 'R2']) {
      expect(find.byKey(ValueKey('debate-claim-$id')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('debate-ev-B1-OGDC-IND-2026-10-09')), findsOneWidget);
    expect(find.byKey(const ValueKey('debate-ev-R1-OGDC-BASERATE-2026-10-09-H2')), findsOneWidget);
    expect(find.text('Judge: partly'), findsNWidgets(4));
    expect(find.byKey(const ValueKey('debate-judge')), findsOneWidget);
    expect(find.text('6.0 vs 4.0'), findsOneWidget);
    // Dated and attributed.
    expect(find.textContaining('evidence as of 09 Oct 2026 (snapshot mizan:shared)'), findsOneWidget);
    expect(find.text('mizan:shared'), findsOneWidget);
    // No contested or hold banner on this run.
    expect(find.byKey(const ValueKey('debate-contested')), findsNothing);
    expect(find.byKey(const ValueKey('debate-hold')), findsNothing);
  });

  testWidgets('a contested run says so and shows all three predictions', (tester) async {
    final api = FakeMizanApi(onDebate: (_) async => recordedDebate('contested'));
    await _pump(tester, _live(api));
    await _run(tester);
    expect(find.byKey(const ValueKey('debate-contested')), findsOneWidget);
    expect(find.textContaining('Plain: Down; re-checked: Up.'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('debate-plain')), matching: find.text('Down')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const ValueKey('debate-retried')), matching: find.text('Up')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const ValueKey('debate-final')), matching: find.text('Hold')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('debate-hold')), findsOneWidget);
    expect(find.byKey(const ValueKey('faith-retry')), findsOneWidget);
    // The judge of the plain debate gave a verdict for B1 only.
    expect(find.text('Judge: no verdict'), findsNWidgets(3));
  });

  testWidgets('an abstaining judge is a hold, not a failure', (tester) async {
    final api = FakeMizanApi(onDebate: (_) async => recordedDebate('abstain'));
    await _pump(tester, _live(api));
    await _run(tester);
    expect(find.byKey(const ValueKey('debate-hold')), findsOneWidget);
    expect(find.textContaining('The judge abstained'), findsOneWidget);
    expect(find.byKey(const ValueKey('debate-error')), findsNothing);
    expect(find.text('Hold (abstained)'), findsOneWidget);
  });

  testWidgets('the stored report can be checked against the one shown', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    await _run(tester);
    await _tap(tester, 'debate-check-stored');
    expect(api.reportCalls, [recordedDebate('ok').run.runId]);
    expect(_text(tester, 'debate-stored-status'), contains('composite 0.80 (same as shown)'));

    api.reportFailure = MizanApiFailure.fromDebateStatus(404, "no debate run 'x'", report: true);
    await _tap(tester, 'debate-check-stored');
    expect(_text(tester, 'debate-stored-status'), startsWith('No faithfulness report'));
  });

  final failures = {
    'service stopped': MizanApiFailure.unreachable(Uri.parse('http://localhost:8001')),
    'no model': MizanApiFailure.fromDebateStatus(503, 'LLM_PROVIDER is \'fake\', which cannot debate.'),
    'output rejected': MizanApiFailure.fromDebateStatus(502, 'bull: reply does not match AgentArgument'),
    'unknown ticker': MizanApiFailure.fromDebateStatus(404, "unknown ticker 'ZZZZ'"),
    'no debate route': MizanApiFailure.fromDebateStatus(404, 'Not Found', base: Uri.parse('http://localhost:8000')),
    'bad request': MizanApiFailure.fromDebateStatus(422, 'horizon_days: Input should be 1, 2 or 5'),
    'timeout': MizanApiFailure.timeout(const Duration(minutes: 10)),
    'bad reply': MizanApiFailure.badResponse('"run.ticker" is missing or not text'),
  };
  for (final MapEntry(key: name, value: failure) in failures.entries) {
    testWidgets('failure: $name is shown with its own message and a retry', (tester) async {
      final api = FakeMizanApi(debateFailure: failure);
      await _pump(tester, _live(api));
      await _run(tester);
      final panel = find.byKey(const ValueKey('debate-error'));
      expect(panel, findsOneWidget);
      expect(find.descendant(of: panel, matching: find.text(failure.title)), findsOneWidget);
      expect(find.descendant(of: panel, matching: find.text(failure.explanation)), findsOneWidget);
      if (failure.detail != null) {
        expect(tester.widget<RawTextBlock>(find.byKey(const ValueKey('debate-error-detail'))).text, failure.detail);
      }
      // Try again sends the same request once more.
      await _tap(tester, 'debate-retry');
      expect(api.debates, hasLength(2));
    });
  }

  testWidgets('a running debate can be cancelled', (tester) async {
    final api = FakeMizanApi()..holdDebate = Completer<void>();
    await _pump(tester, _live(api));
    await _run(tester);
    expect(find.byKey(const ValueKey('debate-running')), findsOneWidget);
    expect(find.text('Debating…'), findsOneWidget);
    await _tap(tester, 'debate-cancel');
    expect(find.byKey(const ValueKey('debate-error')), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.byKey(const ValueKey('debate-running')), findsNothing);
  });

  testWidgets('the unknown-ticker button sets up that failure case', (tester) async {
    final api = FakeMizanApi(debateFailure: MizanApiFailure.fromDebateStatus(404, "unknown ticker 'ZZZZ'"));
    await _pump(tester, _live(api));
    await _tap(tester, 'debate-try-unknown');
    await _tap(tester, 'debate-submit');
    expect(api.debates.single.ticker, 'ZZZZ');
    expect(find.text('Unknown ticker'), findsWidgets);
  });

  testWidgets('a phone-width screen lays the debate out without overflow', (tester) async {
    final api = FakeMizanApi(onDebate: (_) async => recordedDebate('contested'));
    await _pump(tester, _live(api), size: const Size(390, 9000));
    await _run(tester);
    expect(find.byKey(const ValueKey('debate-result')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
