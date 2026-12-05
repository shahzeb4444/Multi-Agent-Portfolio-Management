import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/pages/agents_page.dart';
import 'package:portfolio_app/services/mizan_api.dart';
import 'package:portfolio_app/theme/app_theme.dart';

import 'support/fake_mizan_api.dart';

/// The two search bars (D16): Market data (`POST /lookup`) and Analysis
/// (the debate), with `POST /route` deciding where a question belongs. The
/// replies are recorded from the real debate service (trader D42, fake
/// model, synthetic snapshot) by `tests/record_flutter_samples.py`.

final _debateBase = Uri.parse('http://localhost:8001');

http.Response _json(Object? body, int status) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

http.Response _recorded(String name) {
  final rec = recordedFile(name);
  return _json(rec['body'], rec['status']! as int);
}

HttpMizanApi _api(MockClientHandler handler) =>
    HttpMizanApi(Uri.parse('http://localhost:8000'), debateUrl: _debateBase, client: MockClient(handler));

Future<MizanApiFailure> _failureOf(Future<Object?> f) async {
  try {
    await f;
  } on MizanApiFailure catch (e) {
    return e;
  }
  fail('expected a MizanApiFailure');
}

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1280, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppTheme(
      palette: AppPalette.light,
      prefs: const AppPrefs(),
      setPrefs: (_) {},
      child: AppScope(
        state: state,
        child: MaterialApp(theme: buildMaterialTheme(AppPalette.light), home: const Scaffold(body: AgentsPage())),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextFormField));

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(_field(key), text);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

AppState _live(FakeMizanApi api) => AppState(agentApi: api, clock: () => DateTime(2026, 12, 5, 10));

void main() {
  group('replies', () {
    test('a recorded lookup: facts with ids, the checked model answer, model knowledge apart', () {
      final r = LookupResult.fromJson(recordedBody('lookup_ok'));
      expect(r.redirectToAnalysis, isFalse);
      expect(r.route.route, SearchRoute.lookup);
      expect(r.route.tickers, ['OGDC']);
      expect(r.ticker, 'OGDC');
      expect(r.asOf, '2026-10-20');
      expect(r.prices, hasLength(5));
      expect(r.prices.last.close, 117.95);
      expect(r.prices.last.id, 'OGDC-PRICE-2026-10-12');
      expect(r.prices.every((p) => p.source.isNotEmpty && p.date.compareTo(r.asOf) <= 0), isTrue);
      expect(r.summary, contains('[OGDC-PRICE-2026-10-12]'));
      expect(r.answer, contains('117.95'));
      expect(r.claims.first.backed, isTrue);
      expect(r.claims.last.backed, isFalse);
      expect(r.claims.last.unverifiedIds, ['OGDC-PRICE-2099-01-01']);
      expect(r.generalKnowledge, hasLength(1));
      expect(r.items.every((i) => i.date.compareTo(r.asOf) <= 0), isTrue);
      expect(r.warning, startsWith('This is AI.'));
      expect(r.note, contains('not from our dated data'));
    });

    test('an analysis question sent to /lookup is a redirect, with nothing looked up', () {
      final r = LookupResult.fromJson(recordedBody('lookup_redirect'));
      expect(r.redirectToAnalysis, isTrue);
      expect(r.route.route, SearchRoute.analysis);
      expect(r.route.reason, contains('buying, selling or holding'));
      expect(r.prices, isEmpty);
      expect(r.answer, isNull);
    });

    test('with no model set up the facts still come, and the reason is given', () {
      final r = LookupResult.fromJson(recordedBody('lookup_no_model'));
      expect(r.answer, isNull);
      expect(r.prices, isNotEmpty);
      expect(r.modelNote, startsWith('No model answer'));
    });

    test('route replies', () {
      expect(RouteResult.fromJson(recordedBody('route_lookup')).route, SearchRoute.lookup);
      final a = RouteResult.fromJson(recordedBody('route_analysis'));
      expect(a.route, SearchRoute.analysis);
      expect(a.reason, contains('your own holdings'));
      expect(() => RouteResult.fromJson({'route': 'other'}), throwsFormatException);
      expect(() => LookupResult.fromJson({'route': {'route': 'lookup', 'reason': ''}}), throwsFormatException);
    });

    test('the request: trimmed, ticker upper-cased, date as a day, problems before sending', () {
      final r = LookupRequest(text: '  ogdc price ', ticker: 'ogdc', asOf: DateTime(2026, 10, 9, 15), backend: 'codex', force: true);
      expect(r.toJson(), {'text': 'ogdc price', 'ticker': 'OGDC', 'as_of': '2026-10-09', 'backend': 'codex', 'force': true});
      expect(LookupRequest(text: 'x').toJson(), {'text': 'x'});
      expect(LookupRequest(text: '  ').problem, isNotNull);
      expect(LookupRequest(text: 'a' * 501).problem, isNotNull);
    });
  });

  group('HTTP client', () {
    test('POST /lookup and /route go to the debate service as JSON', () async {
      final seen = <http.Request>[];
      final api = _api((req) async {
        seen.add(req);
        return _recorded(req.url.path == '/route' ? 'route_lookup' : 'lookup_ok');
      });
      final r = await api.lookup(LookupRequest(text: 'OGDC closing price last 5 days', backend: 'codex'));
      expect(r.prices, hasLength(5));
      final route = await api.route('OGDC closing price last 5 days');
      expect(route.route, SearchRoute.lookup);
      expect(seen.map((s) => '${s.method} ${s.url}'), ['POST http://localhost:8001/lookup', 'POST http://localhost:8001/route']);
      expect(jsonDecode(seen.first.body), recordedFile('lookup_ok')['request']);
    });

    test('errors are worded for a search', () async {
      final noStock = await _failureOf(_api((_) async => _recorded('lookup_no_stock')).lookup(LookupRequest(text: 'what is the price')));
      expect(noStock.kind, MizanFailureKind.badRequest);
      expect(noStock.title, 'Search not accepted');
      expect(noStock.detail, contains('Name a stock'));

      final unknown = await _failureOf(_api((_) async => _recorded('lookup_unknown_ticker')).lookup(LookupRequest(text: 'ZZZZ price')));
      expect(unknown.kind, MizanFailureKind.unknownTicker);
      expect(unknown.title, 'Unknown stock');

      final old = await _failureOf(_api((_) async => _json({'detail': 'Not Found'}, 404)).route('x'));
      expect(old.title, 'Search not available');

      final missing = await _failureOf(_api((_) async => _json({'detail': 'OGDC is in the universe but not in snapshot s'}, 503))
          .lookup(LookupRequest(text: 'OGDC price')));
      expect(missing.title, 'Data not available');

      final down = await _failureOf(_api((_) async => throw http.ClientException('refused')).lookup(LookupRequest(text: 'OGDC price')));
      expect(down.kind, MizanFailureKind.unreachable);
    });

    test('demo mode sends nothing', () async {
      const api = DemoMizanApi();
      expect((await _failureOf(api.lookup(LookupRequest(text: 'OGDC price')))).kind, MizanFailureKind.notConfigured);
      expect((await _failureOf(api.route('x'))).kind, MizanFailureKind.notConfigured);
    });
  });

  group('AppState', () {
    test('a lookup carries the menu backend and keeps the result', () async {
      final api = FakeMizanApi();
      final app = _live(api);
      await app.setModelBackend(ModelBackend.codex);
      await app.runLookup(LookupRequest(text: 'OGDC price last 2 days'));
      expect(api.lookups.single.backend, 'codex');
      expect(app.lookupStatus, SearchStatus.done);
      expect(app.lookupResult!.ticker, 'OGDC');
    });

    test('an analysis question is redirected; "anyway" sends force, "send" hands it to the analysis bar', () async {
      final api = FakeMizanApi();
      final app = _live(api);
      await app.runLookup(LookupRequest(text: 'Should I sell OGDC?'));
      expect(app.lookupStatus, SearchStatus.redirected);
      await app.answerLookupAnyway();
      expect(api.lookups.last.force, isTrue);
      expect(app.lookupStatus, SearchStatus.done);

      await app.runLookup(LookupRequest(text: 'Should I sell OGDC?'));
      final before = app.analysisDraftCount;
      app.sendLookupToAnalysis();
      expect(app.analysisDraftCount, before + 1);
      expect(app.analysisDraft!.text, 'Should I sell OGDC?');
      expect(app.analysisDraft!.ticker, 'OGDC');
      expect(app.analysisDraft!.run, isTrue);
      expect(app.lookupStatus, SearchStatus.idle);
    });

    test('the analysis bar: a data question runs as market data, with the reason', () async {
      final api = FakeMizanApi();
      final app = _live(api);
      await app.askAnalysis('OGDC closing price');
      expect(api.debates, isEmpty);
      expect(api.lookups.single.text, 'OGDC closing price');
      expect(app.lookupNotice, contains('Moved here from the analysis bar'));
      expect(app.analysisNotice, contains('Market data'));
    });

    test('the analysis bar: an analysis runs the debate on the stock it names, with the question', () async {
      final api = FakeMizanApi();
      final app = _live(api);
      await app.askAnalysis('Should I hold HBL?', ticker: 'OGDC', horizonDays: 5, level: 'L2');
      final sent = api.debates.single;
      expect(sent.ticker, 'HBL');
      expect(sent.question, 'Should I hold HBL?');
      expect(sent.horizonDays, 5);
      expect(sent.level, 'L2');
      expect(api.lookups, isEmpty);
    });

    test('the analysis bar: no stock named uses the ticker field, else asks which, own stocks first', () async {
      final api = FakeMizanApi();
      final app = _live(api);
      expect(app.loadState, LoadState.ready);
      await app.askAnalysis('What should I do with my stocks?', ticker: 'MEBL');
      expect(api.debates.single.ticker, 'MEBL');

      await app.askAnalysis('What should I do with my stocks?');
      expect(api.debates, hasLength(1));
      expect(app.analysisFailure!.title, 'Which stock?');
      final mine = app.myStockTickers;
      expect(mine, isNotEmpty);
      expect(app.analysisChoices.take(mine.length), mine);
    });

    test('the analysis bar: a route failure is shown, nothing else is sent', () async {
      final api = FakeMizanApi()..routeFailure = MizanApiFailure.unreachable(Uri.parse('http://x'));
      final app = _live(api);
      await app.askAnalysis('Should I sell OGDC?');
      expect(app.analysisFailure!.kind, MizanFailureKind.unreachable);
      expect(api.debates, isEmpty);
      expect(api.lookups, isEmpty);
      expect(app.isRouting, isFalse);
    });

    test('a running lookup can be cancelled; a late reply is dropped', () async {
      final api = FakeMizanApi()..holdLookup = Completer<void>();
      final app = _live(api);
      final run = app.runLookup(LookupRequest(text: 'OGDC price'));
      expect(app.isLookingUp, isTrue);
      app.cancelLookup();
      expect(app.lookupFailure!.kind, MizanFailureKind.cancelled);
      api.holdLookup!.complete();
      await run;
      expect(app.lookupStatus, SearchStatus.failed);
    });
  });

  group('Agents page', () {
    testWidgets('demo mode: no search bars', (tester) async {
      await _pump(tester, AppState());
      expect(find.byKey(const ValueKey('market-search')), findsNothing);
      expect(find.byKey(const ValueKey('analysis-text')), findsNothing);
    });

    testWidgets('a market-data answer: warning, summary, dated prices with ids, checked claims, model knowledge apart',
        (tester) async {
      final api = FakeMizanApi()..onLookup = (_) async => LookupResult.fromJson(recordedBody('lookup_ok'));
      await _pump(tester, _live(api));
      await _type(tester, 'lookup-text', 'OGDC closing price last 5 days');
      await _tap(tester, 'lookup-submit');
      expect(api.lookups.single.text, 'OGDC closing price last 5 days');
      expect(find.byKey(const ValueKey('lookup-warning')), findsOneWidget);
      expect(find.textContaining('[OGDC-PRICE-2026-10-12]'), findsOneWidget);
      expect(find.text('117.95'), findsWidgets);
      expect(find.text('OGDC-PRICE-2026-10-12'), findsWidgets);
      expect(find.textContaining('Source: psxdata'), findsOneWidget);
      expect(find.text('Not in the data: OGDC-PRICE-2099-01-01'), findsOneWidget);
      expect(find.text('Model knowledge, not from our data'), findsOneWidget);
      expect(find.textContaining('As of 20 Oct 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an analysis typed in Market data is offered to the debate and runs there', (tester) async {
      final api = FakeMizanApi();
      await _pump(tester, _live(api));
      await _type(tester, 'lookup-text', 'Should I sell OGDC now?');
      await _tap(tester, 'lookup-submit');
      expect(find.byKey(const ValueKey('lookup-redirect')), findsOneWidget);
      expect(find.text('This is an analysis question'), findsOneWidget);
      expect(api.debates, isEmpty);
      await _tap(tester, 'lookup-send-analysis');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final sent = api.debates.single;
      expect(sent.ticker, 'OGDC');
      expect(sent.question, 'Should I sell OGDC now?');
      expect(find.byKey(const ValueKey('debate-result')), findsOneWidget);
      expect(tester.widget<TextFormField>(_field('analysis-text')).controller!.text, 'Should I sell OGDC now?');
    });

    testWidgets('a data question typed in Analysis is answered as market data, with the reason', (tester) async {
      final api = FakeMizanApi();
      await _pump(tester, _live(api));
      await _type(tester, 'analysis-text', 'OGDC closing price');
      await _tap(tester, 'analysis-submit');
      expect(api.debates, isEmpty);
      expect(find.byKey(const ValueKey('lookup-result')), findsOneWidget);
      expect(find.byKey(const ValueKey('lookup-notice')), findsOneWidget);
      expect(find.byKey(const ValueKey('analysis-notice')), findsOneWidget);
    });

    testWidgets('an analysis with no stock asks which, and a pick runs the debate', (tester) async {
      final api = FakeMizanApi();
      final app = _live(api);
      await _pump(tester, app);
      await _type(tester, 'analysis-text', 'According to my stocks, what should I do?');
      await _tap(tester, 'analysis-submit');
      expect(find.byKey(const ValueKey('analysis-failure')), findsOneWidget);
      final pick = app.analysisChoices.first;
      await _tap(tester, 'analysis-pick-$pick');
      expect(api.debates.single.ticker, pick);
      expect(api.debates.single.question, 'According to my stocks, what should I do?');
    });

    testWidgets('a failed lookup is shown with the backend detail and a retry', (tester) async {
      final api = FakeMizanApi()
        ..lookupFailure = MizanApiFailure.fromSearchStatus(422, 'Name a stock in the question.');
      await _pump(tester, _live(api));
      await _type(tester, 'lookup-text', 'what is the price');
      await _tap(tester, 'lookup-submit');
      expect(find.text('Search not accepted'), findsOneWidget);
      expect(find.byKey(const ValueKey('lookup-error-detail')), findsOneWidget);
      api.lookupFailure = null;
      await _tap(tester, 'lookup-retry');
      expect(api.lookups, hasLength(2));
      expect(find.byKey(const ValueKey('lookup-result')), findsOneWidget);
    });

    testWidgets('a phone-width screen lays both bars and an answer out without overflow', (tester) async {
      final api = FakeMizanApi()..onLookup = (_) async => LookupResult.fromJson(recordedBody('lookup_ok'));
      tester.view.physicalSize = const Size(360, 9000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppTheme(
          palette: AppPalette.dark,
          prefs: const AppPrefs(brightness: AppBrightness.dark),
          setPrefs: (_) {},
          child: AppScope(
            state: _live(api),
            child: MaterialApp(theme: buildMaterialTheme(AppPalette.dark), home: const Scaffold(body: AgentsPage())),
          ),
        ),
      );
      await tester.pump();
      await _type(tester, 'lookup-text', 'OGDC closing price last 5 days');
      await _tap(tester, 'lookup-submit');
      expect(find.byKey(const ValueKey('lookup-result')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
