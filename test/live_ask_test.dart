import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/pages/agents_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';

import 'support/fake_mizan_api.dart';

/// The Agents page with a live backend (plan step 9), on the fake backend:
/// the ask bar, loading with Cancel, a cited answer, insufficient evidence,
/// every failure, and demo mode left exactly as it was.

Future<void> _pump(WidgetTester tester, AppState state, {Size size = const Size(1280, 3200)}) async {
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
  // The post-frame ticker and health lookups.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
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

Future<void> _fill(WidgetTester tester, {String? ticker, String? asOf, String? question}) async {
  if (ticker != null) await tester.enterText(_field('ask-ticker'), ticker);
  if (asOf != null) await tester.enterText(_field('ask-as-of'), asOf);
  if (question != null) await tester.enterText(_field('ask-question'), question);
  await tester.pump();
}

AppState _live(FakeMizanApi api) => AppState(agentApi: api, clock: () => DateTime(2026, 10, 16, 9, 30));

void main() {
  testWidgets('demo mode: no live bar, the old ask box is unchanged', (tester) async {
    await _pump(tester, AppState());
    expect(find.byKey(const ValueKey('live-ask')), findsNothing);
    expect(find.text('Ask about any holding, e.g. "Systems Ltd"'), findsOneWidget);
    expect(find.text('What do you want to know?'), findsOneWidget);
  });

  testWidgets('live: status, tickers, empty state and the pre-run examples below', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    expect(find.byKey(const ValueKey('live-ask')), findsOneWidget);
    expect(api.tickerCalls, 1);
    expect(api.healthCalls, 1);
    expect(find.textContaining('Reachable · checked 09:30'), findsOneWidget);
    expect(find.text('Backend: http://fake-backend.test'), findsOneWidget);
    expect(find.text('2 available. Type one or pick from the list.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-empty')), findsOneWidget);
    // The as-of date defaults to the real today, not the demo date.
    expect(find.text('2026-10-16'), findsOneWidget);
    // The old free-text box is gone; the examples keep their mode switch.
    expect(find.text('Ask about any holding, e.g. "Systems Ltd"'), findsNothing);
    // The page is a lazy list; the advisor sections (plan F2) put the
    // examples below the first screen, so scroll down to them.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('agents-examples-header')),
      600,
      scrollable: find.descendant(of: find.byKey(const Key('agents-page-scroll')), matching: find.byType(Scrollable)).first,
    );
    expect(find.byKey(const ValueKey('agents-examples-header')), findsOneWidget);
    expect(find.text('Technical'), findsWidgets);
  });

  testWidgets('a ticker on the list shows its name; one that is not says so', (tester) async {
    await _pump(tester, _live(FakeMizanApi()));
    await _fill(tester, ticker: 'mebl');
    expect(find.text('Meezan Bank Ltd'), findsOneWidget);
    await _fill(tester, ticker: 'QQQ');
    expect(find.textContaining('Not on the backend\'s list'), findsOneWidget);
  });

  testWidgets('picking a ticker from the menu fills the field', (tester) async {
    await _pump(tester, _live(FakeMizanApi()));
    await _tap(tester, 'ask-ticker-menu');
    // Items are SYS then MEBL.
    await tester.tap(find.byType(PopupMenuItem<AgentTicker>).last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<TextFormField>(_field('ask-ticker')).controller!.text, 'MEBL');
  });

  testWidgets('empty fields are refused inline and nothing is sent', (tester) async {
    final api = FakeMizanApi();
    await _pump(tester, _live(api));
    await _tap(tester, 'ask-submit');
    expect(find.text('Pick or type a ticker.'), findsOneWidget);
    expect(find.text('Type a question.'), findsOneWidget);
    await _fill(tester, ticker: 'SYS', asOf: '2099-01-01', question: 'q');
    await _tap(tester, 'ask-submit');
    expect(find.text('Pick today or an earlier date.'), findsOneWidget);
    expect(api.asks, isEmpty);
  });

  testWidgets('ask: loading with Cancel, then a cited answer with dated details', (tester) async {
    final api = FakeMizanApi()..hold = Completer<void>();
    await _pump(tester, _live(api));
    await _fill(tester, ticker: 'sys', asOf: '2026-10-15', question: 'Is revenue growing?');
    await _tap(tester, 'ask-submit');

    expect(api.asks.single.toJson(),
        {'ticker': 'SYS', 'as_of': '2026-10-15', 'question': 'Is revenue growing?'});
    expect(find.byKey(const ValueKey('ask-running')), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-cancel')), findsOneWidget);
    expect(find.text('Asking…'), findsOneWidget);
    expect(find.textContaining('SYS · as of 15 Oct 2026'), findsOneWidget);

    api.hold!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('ask-answer')), findsOneWidget);
    expect(find.text('Test answer: revenue grew and margins held.'), findsOneWidget);
    expect(find.text('Test claim one: revenue grew.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-ev-1-E3')), findsOneWidget);
    expect(find.text('As of 15 Oct 2026'), findsOneWidget);
    expect(find.textContaining('Answered by test-model:8b through the agent backend at '
        'http://fake-backend.test, asked 16 Oct 2026, 09:30. Evidence as of 15 Oct 2026.'), findsOneWidget);
    // Run details, each from the backend's reply.
    expect(find.text('31.5 s'), findsOneWidget);
    expect(find.text('120 ms'), findsOneWidget);
    expect(find.text('14.2 tokens/s'), findsOneWidget);
    expect(find.text('1800 / 240'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-insufficient')), findsNothing);
  });

  testWidgets('tapping a cited id opens that evidence', (tester) async {
    await _pump(tester, _live(FakeMizanApi()));
    await _fill(tester, ticker: 'SYS', question: 'q');
    await _tap(tester, 'ask-submit');
    await _tap(tester, 'ask-ev-1-E2');
    expect(find.byKey(const ValueKey('evidence-dialog')), findsOneWidget);
    expect(find.text('EVIDENCE E2'), findsOneWidget);
    expect(find.text('Test news'), findsWidgets);
    expect(find.text('02 Sep 2026'), findsWidgets);
    expect(find.text('Test evidence two.'), findsWidgets);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('evidence-dialog')), findsNothing);
  });

  testWidgets('an id cited but not returned is marked missing, not hidden', (tester) async {
    final api = FakeMizanApi(onAsk: (r) async {
      final s = sampleAskResult();
      return AskResult(
        ticker: s.ticker,
        asOf: s.asOf,
        answer: s.answer,
        claims: const [Claim(text: 'Unsupported claim.', evidenceIds: ['E9'])],
        evidence: s.evidence,
        citedIds: const ['E9'],
        insufficientEvidence: false,
        model: s.model,
      );
    });
    await _pump(tester, _live(api));
    await _fill(tester, ticker: 'SYS', question: 'q');
    await _tap(tester, 'ask-submit');
    expect(find.text('E9 · missing'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-missing-evidence')), findsOneWidget);
    await _tap(tester, 'ask-ev-0-E9');
    expect(find.text('Not in the evidence returned'), findsOneWidget);
  });

  testWidgets('as of 01 Sep 2026: insufficient evidence says so plainly', (tester) async {
    final api = FakeMizanApi(onAsk: (r) async => r.asOf == DateTime(2026, 9, 1)
        ? insufficientAskResult(ticker: r.ticker)
        : sampleAskResult(ticker: r.ticker));
    await _pump(tester, _live(api));
    await _fill(tester, ticker: 'SYS', question: 'Is revenue growing?');
    await _tap(tester, 'try-no-evidence');
    expect(find.text('2026-09-01'), findsOneWidget);
    await _tap(tester, 'ask-submit');

    expect(api.asks.single.toJson()['as_of'], '2026-09-01');
    expect(find.byKey(const ValueKey('ask-insufficient')), findsOneWidget);
    expect(find.text('Not enough evidence'), findsOneWidget);
    expect(find.textContaining('too little evidence for SYS as of 01 Sep 2026'), findsOneWidget);
    expect(find.text('Test: not enough evidence before this date.'), findsOneWidget);
  });

  final failures = <String, (MizanApiFailure, String)>{
    '404 unknown ticker': (MizanApiFailure.fromStatus(404, 'Unknown ticker: ZZZZ'), 'Unknown ticker'),
    '502 answer rejected': (MizanApiFailure.fromStatus(502, 'claim cites E9, not retrieved'), 'Answer rejected'),
    '503 model not running': (MizanApiFailure.fromStatus(503, 'Ollama is not reachable'), 'Model not running'),
    'timeout': (MizanApiFailure.timeout(const Duration(seconds: 120)), 'No answer within 120 seconds'),
    'no network': (
      MizanApiFailure.unreachable(Uri.parse('http://localhost:8000'), 'XMLHttpRequest error'),
      'Backend not reachable'
    ),
  };
  for (final MapEntry(key: name, value: (failure, title)) in failures.entries) {
    testWidgets('$name: a readable error with the backend\'s message and a retry', (tester) async {
      final api = FakeMizanApi(failure: failure);
      await _pump(tester, _live(api));
      await _fill(tester, ticker: 'SYS', question: 'q');
      await _tap(tester, 'ask-submit');

      expect(find.byKey(const ValueKey('ask-error')), findsOneWidget);
      expect(find.text(title), findsWidgets);
      if (failure.detail != null) expect(find.text(failure.detail!), findsOneWidget);
      if (failure.statusCode != null) {
        expect(find.text('Backend said (HTTP ${failure.statusCode})'), findsOneWidget);
      }
      expect(find.textContaining('asked 16 Oct 2026, 09:30'), findsOneWidget);

      // Retry sends the same question again.
      api.failure = null;
      await _tap(tester, 'ask-retry');
      expect(api.asks, hasLength(2));
      expect(find.byKey(const ValueKey('ask-answer')), findsOneWidget);
    });
  }

  testWidgets('unknown ticker button fills ZZZZ and the 404 is shown', (tester) async {
    final api = FakeMizanApi(onAsk: (r) async => r.ticker == 'ZZZZ'
        ? throw MizanApiFailure.fromStatus(404, 'Unknown ticker: ZZZZ')
        : sampleAskResult());
    await _pump(tester, _live(api));
    await _fill(tester, question: 'q');
    await _tap(tester, 'try-unknown-ticker');
    await _tap(tester, 'ask-submit');
    expect(api.asks.single.ticker, 'ZZZZ');
    final error = find.byKey(const ValueKey('ask-error'));
    expect(find.descendant(of: error, matching: find.text('Unknown ticker')), findsOneWidget);
    expect(find.descendant(of: error, matching: find.text('Unknown ticker: ZZZZ')), findsOneWidget);
  });

  testWidgets('cancel stops the wait and says so', (tester) async {
    final api = FakeMizanApi()..hold = Completer<void>();
    await _pump(tester, _live(api));
    await _fill(tester, ticker: 'SYS', question: 'q');
    await _tap(tester, 'ask-submit');
    await _tap(tester, 'ask-cancel');
    expect(find.byKey(const ValueKey('ask-running')), findsNothing);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Ask'), findsOneWidget);
  });

  testWidgets('backend stopped: the status says so, and Check again re-checks', (tester) async {
    final api = FakeMizanApi(
      healthFailure: MizanApiFailure.unreachable(Uri.parse('http://fake-backend.test')),
      tickersFailure: MizanApiFailure.unreachable(Uri.parse('http://fake-backend.test')),
    );
    await _pump(tester, _live(api));
    expect(find.textContaining('Backend not reachable · checked'), findsOneWidget);
    expect(find.byKey(const ValueKey('tickers-error')), findsOneWidget);
    expect(find.textContaining('Ticker list not loaded'), findsOneWidget);

    api.healthFailure = null;
    api.tickersFailure = null;
    await _tap(tester, 'backend-check');
    expect(api.healthCalls, 2);
    expect(find.textContaining('Reachable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('tickers-error')), findsNothing);
  });

  testWidgets('leaving and coming back keeps the last question and answer', (tester) async {
    final state = _live(FakeMizanApi());
    await _pump(tester, state);
    await _fill(tester, ticker: 'MEBL', question: 'Why?');
    await _tap(tester, 'ask-submit');
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, state);
    expect(tester.widget<TextFormField>(_field('ask-ticker')).controller!.text, 'MEBL');
    expect(find.byKey(const ValueKey('ask-answer')), findsOneWidget);
  });
}
