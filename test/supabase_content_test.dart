import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/app/app_shell.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/data/supabase_repository.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/pages/landing_page.dart';
import 'package:portfolio_app/pages/portfolio_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/theme/formatters.dart';
import 'package:portfolio_app/widgets/charts.dart';
import 'package:portfolio_app/widgets/common_widgets.dart';
import 'package:portfolio_app/widgets/nav_bar.dart';

import 'support/fake_supabase_gateway.dart';

/// Plan step 6: in Supabase mode nothing demo-made may look like the user's
/// own data, and every data screen has an empty state with an "Add" action.
/// Pages run on [AppState] over [SupabaseRepository] and an in-memory gateway;
/// demo mode is checked alongside to show it did not change.

final _clock = DateTime(2026, 10, 15, 10);

/// A gateway holding the demo portfolio as if the user had seeded it.
FakeSupabaseGateway _seeded({String density = 'detailed'}) {
  final db = FakeSupabaseGateway()
    ..profile!['risk_profile'] = 'balanced'
    ..profile!['view_density'] = density;
  for (final h in demoHoldings) {
    db.store('holdings', holdingToRow(h));
  }
  for (final l in demoLiabilities) {
    db.store('liabilities', liabilityToRow(l));
  }
  for (final g in demoGoals) {
    db.store('goals', goalToRow(g));
  }
  db.store('committees', committeeToRow(demoCommittee));
  return db;
}

Future<AppState> _account(FakeSupabaseGateway db) async {
  final s = AppState(repository: SupabaseRepository(db), clock: () => _clock);
  await s.load();
  expect(s.loadState, LoadState.ready);
  return s;
}

/// Tall by default, so list pages build every section (lists build lazily).
Future<void> _pump(WidgetTester tester, AppState state, Widget child,
    {Size size = const Size(1680, 6000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  // A fresh tree, so a second AppShell starts on its own destination.
  await tester.pumpWidget(const SizedBox());
  var prefs = const AppPrefs();
  await tester.pumpWidget(
    StatefulBuilder(
      builder: (context, setState) => AppTheme(
        palette: AppPalette.dark,
        prefs: prefs,
        setPrefs: (p) => setState(() => prefs = p),
        child: AppScope(
          state: state,
          child: MaterialApp(theme: buildMaterialTheme(AppPalette.dark), home: child),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  group('Supabase mode: demo-made content is replaced or labelled', () {
    testWidgets('Overview: no history chart, no detected messages, no demo insights', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell());

      expect(_key('history-building'), findsOneWidget);
      expect(find.byType(TrendChart), findsNothing);
      expect(find.textContaining('Real return'), findsNothing);
      expect(_key('auto-capture-coming-later'), findsOneWidget);
      expect(find.textContaining('waiting for you'), findsNothing);
      await tester.ensureVisible(find.text('Show details'));
      await tester.tap(find.text('Show details'));
      await tester.pumpAndSettle();
      expect(_key('insights-coming-later'), findsOneWidget);
      for (final i in demoInsights) {
        expect(find.text(i.title), findsNothing);
      }
      expect(_key('market-sample'), findsOneWidget);
      expect(_key('brief-pre-run'), findsOneWidget);
      expect(find.text('Example brief'), findsOneWidget);
      expect(find.textContaining('Sample date'), findsOneWidget);
      expect(find.text('Recent activity'), findsNothing); // no activity yet
      expect(tester.takeException(), isNull);
    });

    testWidgets('the shell shows the real date and no demo persona', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell());

      expect(find.text('${Dates.full(_clock)} · everything in one place'), findsOneWidget);
      expect(find.textContaining('September 2026'), findsNothing);
      expect(_key('account-avatar'), findsOneWidget);
      expect(find.text(Persona.initials), findsNothing);
      expect(find.textContaining('Saved to your account'), findsOneWidget);
      expect(find.textContaining('Demo data.'), findsNothing);
    });

    testWidgets('Inbox: "Auto-capture: coming later" with a way to add by hand', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell(initial: Destination.inbox));

      expect(_key('inbox-coming-later'), findsOneWidget);
      expect(find.text(AutoCaptureComingLater.title), findsWidgets);
      expect(find.textContaining('Confirm all above 90%'), findsNothing);
      for (final sig in demoSignals.take(3)) {
        expect(find.text(sig.title), findsNothing);
      }

      await tester.tap(_key('inbox-add-holding'));
      await tester.pumpAndSettle();
      expect(find.text('Add a holding'), findsWidgets);
      expect(_key('entry-save'), findsOneWidget);
    });

    testWidgets('Settings: no demo sources, privacy says what is true', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell(initial: Destination.settings));

      expect(_key('auto-capture-coming-later'), findsOneWidget);
      expect(find.text('Add a source'), findsNothing);
      for (final src in demoSources) {
        expect(find.text(src.name), findsNothing);
      }
      expect(find.text('Only what you enter'), findsOneWidget);
      expect(find.text('SMS is parsed on the device'), findsNothing);
    });

    testWidgets('Agents: the sessions are labelled pre-run examples', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell(initial: Destination.agents));
      expect(_key('agents-pre-run'), findsOneWidget);
      expect(find.text('Pre-run examples'), findsOneWidget);
    });

    testWidgets('Zakat: sample date, sample rates, sample tax figures', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell(initial: Destination.zakat));

      expect(_key('zakat-date-sample'), findsOneWidget);
      expect(_key('nisab-sample'), findsOneWidget);
      expect(_key('tax-sample'), findsOneWidget);
      expect(find.textContaining('Most of this bill is gold'), findsNothing);
      expect(find.textContaining('FFC dividend'), findsNothing);
      expect(find.text('FBR · 1 JULY 2026 TO 30 JUNE 2027'), findsOneWidget); // eyebrows are upper case
      expect(find.text('Tax — TY 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Portfolio class panels label the rates and drop demo claims', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell(initial: Destination.portfolio));

      await tester.tap(find.text(AssetClass.savings.label).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_key('rates-sample'), findsOneWidget);
      expect(find.textContaining('Defence Savings Certificate at 10.24%'), findsNothing);

      await tester.tap(find.text(AssetClass.foreign.label).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('1 holding flagged'), findsNothing);
      expect(_key('rates-sample'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the command palette has no "confirm detected entries" action', (tester) async {
      final s = await _account(_seeded());
      await _pump(tester, s, const AppShell());
      await tester.tap(find.text('Search or jump').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Confirm all high-confidence entries'), findsNothing);
    });
  });

  group('demo mode is unchanged', () {
    testWidgets('Overview keeps the chart, insights and detected messages', (tester) async {
      final s = AppState();
      await s.setViewDensity(ViewDensity.detailed);
      await _pump(tester, s, const AppShell());

      expect(find.byType(TrendChart), findsOneWidget);
      expect(_key('history-building'), findsNothing);
      expect(_key('auto-capture-coming-later'), findsNothing);
      expect(_key('insights-coming-later'), findsNothing);
      expect(find.byType(SampleLabel), findsNothing);
      await tester.ensureVisible(find.text('Show details'));
      await tester.tap(find.text('Show details'));
      await tester.pumpAndSettle();
      expect(find.text(demoInsights.first.title), findsOneWidget);
      expect(find.textContaining('09 September 2026'), findsOneWidget);
      expect(find.text(Persona.initials), findsOneWidget);
    });

    testWidgets('Inbox, Settings, Agents and Zakat keep the demo content', (tester) async {
      final s = AppState();
      await _pump(tester, s, const AppShell(initial: Destination.inbox));
      expect(_key('inbox-coming-later'), findsNothing);
      expect(find.textContaining('Confirm all above 90%'), findsOneWidget);

      await _pump(tester, s, const AppShell(initial: Destination.settings));
      expect(find.text('Add a source'), findsOneWidget);

      await _pump(tester, s, const AppShell(initial: Destination.agents));
      expect(_key('agents-pre-run'), findsNothing);

      await _pump(tester, s, const AppShell(initial: Destination.zakat));
      expect(find.byType(SampleLabel), findsNothing);
      expect(_key('tax-sample'), findsNothing);
      expect(find.textContaining('Most of this bill is gold'), findsOneWidget);
    });
  });

  group('landing page', () {
    testWidgets('with accounts: no "No sign-up" and nothing else untrue there', (tester) async {
      await _pump(tester, AppState(), LandingPage(onEnter: () {}, accounts: true));

      for (final untrue in [
        'No sign-up',
        'front end only',
        'Demo data throughout',
        'The demo is the whole product',
        'Mizan reads the SMS',
        'SMS parsed on device',
        'Live capture',
      ]) {
        expect(find.textContaining(untrue), findsNothing, reason: untrue);
      }
      expect(find.textContaining('saved to your account'), findsWidgets);
      expect(find.textContaining('coming later'), findsWidgets);
      expect(find.text('Auto-capture: coming later'), findsOneWidget);
    });

    testWidgets('the demo keeps its copy', (tester) async {
      await _pump(tester, AppState(), LandingPage(onEnter: () {}));
      expect(find.textContaining('No sign-up'), findsOneWidget);
      expect(find.text('Proof of concept · front end only'), findsOneWidget);
      expect(find.text('Live capture'), findsOneWidget);
    });
  });

  group('empty states, each with an Add action', () {
    testWidgets('Goals opens the goal form', (tester) async {
      final s = await _account(FakeSupabaseGateway());
      await _pump(tester, s, const AppShell(initial: Destination.goals));

      expect(_key('goals-empty'), findsOneWidget);
      await tester.tap(_key('empty-add-goal'));
      await tester.pumpAndSettle();
      expect(_key('entry-save'), findsOneWidget);
      expect(find.text('Add a goal'), findsWidgets);
    });

    testWidgets('Liabilities and Committee open their forms', (tester) async {
      final s = await _account(FakeSupabaseGateway()..store('holdings', holdingToRow(demoHoldings.first)));
      await _pump(tester, s, const AppShell(initial: Destination.portfolio));

      expect(_key('liabilities-empty'), findsOneWidget);
      final addLiability = _key('add-liability');
      expect(addLiability, findsOneWidget);
      await tester.ensureVisible(addLiability);
      await tester.tap(addLiability);
      await tester.pumpAndSettle();
      expect(find.text('Add a liability'), findsWidgets);
      Navigator.of(tester.element(_key('entry-save'))).pop();
      await tester.pumpAndSettle();

      expect(_key('committee-empty'), findsOneWidget);
      await tester.ensureVisible(_key('add-committee'));
      await tester.tap(_key('add-committee'));
      await tester.pumpAndSettle();
      expect(find.text('Add your committee'), findsWidgets);
    });

    testWidgets('an empty portfolio and an empty class view open the holding form', (tester) async {
      final s = await _account(FakeSupabaseGateway());
      await _pump(tester, s, const AppShell(initial: Destination.portfolio));
      expect(_key('holdings-empty'), findsOneWidget);
      expect(find.text('No holdings yet'), findsOneWidget);

      // A class reached by a link (e.g. from the zakat worksheet) with nothing in it.
      await _pump(tester, s, const PortfolioHost(classKey: 'gold'));
      expect(find.text('No gold & metals yet'), findsOneWidget);
      await tester.tap(_key('empty-add-holding'));
      await tester.pumpAndSettle();
      expect(find.text('Add a holding'), findsWidgets);
    });

    testWidgets('the Committees class view with no committee offers to add one', (tester) async {
      final s = await _account(FakeSupabaseGateway());
      await _pump(tester, s, const PortfolioHost(classKey: 'committee'));
      expect(_key('committee-schedule-empty'), findsOneWidget);
      await tester.tap(_key('schedule-add-committee'));
      await tester.pumpAndSettle();
      expect(find.text('Add your committee'), findsWidgets);
    });
  });
}

/// The Portfolio page opened on one asset class, as a deep link does.
class PortfolioHost extends StatelessWidget {
  const PortfolioHost({super.key, required this.classKey});

  final String classKey;

  static void _ignore(Destination d, {String? sessionId, String? classKey}) {}

  @override
  Widget build(BuildContext context) => Scaffold(
        body: PortfolioPage(initialClassKey: classKey, onNavigate: _ignore),
      );
}
