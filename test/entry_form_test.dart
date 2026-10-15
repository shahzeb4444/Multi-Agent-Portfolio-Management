import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/repository.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/committee_form.dart';
import 'package:portfolio_app/widgets/goal_form.dart';
import 'package:portfolio_app/widgets/holding_form.dart';
import 'package:portfolio_app/widgets/liability_form.dart';
import 'package:portfolio_app/widgets/load_gate.dart';

/// Widget tests for the manual-entry forms (plan step 5), in demo mode.

class _FailingHoldingSaves extends DemoRepository {
  @override
  Future<void> saveHolding(Holding holding) async =>
      throw const RepositoryException('save rejected');
}

/// Pumps a page with an "open" button that runs [open], and the save-error
/// banner, then opens the form.
Future<void> _open(WidgetTester tester, AppState state, void Function(BuildContext) open) async {
  tester.view.physicalSize = const Size(1280, 1800);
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
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  const SaveErrorBanner(),
                  TextButton(onPressed: () => open(context), child: const Text('open')),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await _settle(tester);
}

/// pumpAndSettle can spin on a blinking cursor; a few fixed pumps cannot.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(_key(key));
  await tester.pump();
  await tester.enterText(_key(key), text);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pump();
  await tester.tap(_key(key));
  await _settle(tester);
}

void main() {
  group('holding form', () {
    testWidgets('switching the asset class changes the fields', (tester) async {
      await _open(tester, AppState(), (c) => showHoldingForm(c));

      // Cash: no quantity, but an income line.
      expect(find.text('Add a holding'), findsOneWidget);
      expect(_key('holding-quantity'), findsNothing);
      expect(_key('holding-unit-price'), findsNothing);
      expect(_key('holding-income'), findsOneWidget);
      expect(_key('holding-low'), findsNothing);

      // Gold: quantity in tola and a unit price; no income line.
      await _tap(tester, 'holding-class-gold');
      expect(_key('holding-quantity'), findsOneWidget);
      expect(_key('holding-unit-price'), findsOneWidget);
      expect(_key('holding-income'), findsNothing);
      expect(
        tester.widget<EditableText>(
            find.descendant(of: _key('holding-unit'), matching: find.byType(EditableText))),
        isA<EditableText>().having((e) => e.controller.text, 'unit', 'tola'),
      );

      // Property, estimated: the low and high range appears, and rent.
      await _tap(tester, 'holding-class-property');
      expect(_key('holding-quantity'), findsNothing);
      expect(find.text('Rent per month, PKR (optional)'), findsOneWidget);
      await _tap(tester, 'holding-source-estimated');
      expect(_key('holding-low'), findsOneWidget);
      expect(_key('holding-high'), findsOneWidget);
      expect(find.text('Best estimate, PKR'), findsOneWidget);

      // Back to a typed value: the range goes again.
      await _tap(tester, 'holding-source-manual');
      expect(_key('holding-low'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('invalid input blocks the save and says why', (tester) async {
      final state = AppState();
      await _open(tester, state, (c) => showHoldingForm(c));

      await _tap(tester, 'entry-save');
      expect(find.text('Add a holding'), findsOneWidget, reason: 'the dialog stays open');
      expect(find.text('Give the holding a name.'), findsOneWidget);
      expect(find.text('Enter an amount.'), findsOneWidget);

      await _type(tester, 'holding-name', 'Plot file');
      await _type(tester, 'holding-value', '-5');
      await _tap(tester, 'entry-save');
      expect(find.text('Cannot be negative.'), findsOneWidget);

      await _tap(tester, 'holding-source-estimated');
      await _type(tester, 'holding-value', '5000000');
      await _type(tester, 'holding-low', '6000000');
      await _type(tester, 'holding-high', '4000000');
      await _tap(tester, 'entry-save');
      expect(find.text('Cannot be below the low estimate.'), findsOneWidget);

      expect(state.holdings.length, demoHoldings.length);
      expect(state.activity, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('valid input saves a holding with the class fields', (tester) async {
      final state = AppState();
      await _open(tester, state, (c) => showHoldingForm(c));

      await _tap(tester, 'holding-class-gold');
      await _type(tester, 'holding-name', 'Bangles');
      await _type(tester, 'holding-quantity', '2.5');
      await _type(tester, 'holding-unit-price', '1,00,000');
      // Quantity times price fills the value.
      expect(
        tester.widget<EditableText>(
            find.descendant(of: _key('holding-value'), matching: find.byType(EditableText))),
        isA<EditableText>().having((e) => e.controller.text, 'value', '250000'),
      );
      await _tap(tester, 'entry-save');

      expect(find.text('Add a holding'), findsNothing, reason: 'the dialog closed');
      final h = state.holdings.last;
      expect(h.name, 'Bangles');
      expect(h.assetClass, AssetClass.gold);
      expect(h.value, 250000);
      expect(h.quantity, 2.5);
      expect(h.unit, 'tola');
      expect(h.unitPrice, 100000);
      expect(h.valuationSource, ValuationSource.manual);
      expect(h.liquidity, Liquidity.days);
      expect(h.shariah, ShariahStatus.notApplicable);
      expect(h.incomePerMonth, 0);
      expect(h.lastPriced, kToday, reason: 'demo mode dates with the demo clock');
      expect(state.activity.first, '${Persona.initials} added "Bangles" manually');
      expect(tester.takeException(), isNull);
    });

    testWidgets('editing keeps the id, and a typed value replaces a feed price', (tester) async {
      final state = AppState();
      final market = state.holdings.firstWhere((h) => h.valuationSource == ValuationSource.market);
      await _open(tester, state, (c) => showHoldingForm(c, holding: market));

      expect(find.text('Edit "${market.name}"'), findsOneWidget);
      await _type(tester, 'holding-value', '123456');
      await _tap(tester, 'entry-save');

      final edited = state.holdingById(market.id)!;
      expect(edited.value, 123456);
      expect(edited.valuationSource, ValuationSource.manual);
      expect(edited.tags, market.tags);
      expect(state.holdings.length, demoHoldings.length);
      expect(state.activity.first, contains('edited "${market.name}"'));
    });

    testWidgets('delete asks first, and "Keep it" keeps it', (tester) async {
      final state = AppState();
      final target = state.holdings.first;
      await _open(tester, state, (c) => showHoldingForm(c, holding: target));

      await _tap(tester, 'entry-delete');
      expect(find.text('Delete "${target.name}"?'), findsOneWidget);
      await _tap(tester, 'confirm-delete-cancel');
      expect(state.holdingById(target.id), isNotNull);
      expect(find.text('Edit "${target.name}"'), findsOneWidget);

      await _tap(tester, 'entry-delete');
      await _tap(tester, 'confirm-delete-yes');
      expect(state.holdingById(target.id), isNull);
      expect(find.text('Edit "${target.name}"'), findsNothing);
      expect(state.activity.first, contains('deleted "${target.name}"'));
    });

    testWidgets('a failed save rolls back and shows "Not saved"', (tester) async {
      final state = AppState(repository: _FailingHoldingSaves());
      await _open(tester, state, (c) => showHoldingForm(c));

      await _type(tester, 'holding-name', 'Wallet');
      await _type(tester, 'holding-value', '5000');
      await _tap(tester, 'entry-save');

      expect(state.holdings.any((h) => h.name == 'Wallet'), isFalse);
      expect(find.text('Not saved'), findsOneWidget);
      expect(find.textContaining('Could not save "Wallet"'), findsOneWidget);
    });

    testWidgets('revalue saves the typed value as entered', (tester) async {
      final state = AppState();
      final plot = state.holdingById('prop-gulberg')!;
      await _open(tester, state, (c) => showRevalueForm(c, plot));

      await _type(tester, 'revalue-value', 'abc');
      await _tap(tester, 'entry-save');
      expect(find.textContaining('Enter a number'), findsOneWidget);

      await _type(tester, 'revalue-value', '20,000,000');
      await _tap(tester, 'entry-save');
      expect(state.holdingById('prop-gulberg')!.value, 20000000);
      expect(state.holdingById('prop-gulberg')!.valuationSource, ValuationSource.manual);
      expect(state.activity.first, contains('revalued'));
    });
  });

  group('other forms', () {
    testWidgets('liability: validation, then save', (tester) async {
      final state = AppState();
      await _open(tester, state, (c) => showLiabilityForm(c));

      await _tap(tester, 'entry-save');
      expect(find.text('Give the liability a name.'), findsOneWidget);
      expect(find.text('Enter a date.'), findsOneWidget);

      await _type(tester, 'liability-name', 'Personal loan');
      await _type(tester, 'liability-outstanding', '300000');
      await _type(tester, 'liability-rate', '-2');
      await _type(tester, 'liability-ends-on', '2027-02-30');
      await _tap(tester, 'entry-save');
      expect(find.text('Cannot be negative.'), findsOneWidget);
      expect(find.textContaining('YYYY-MM-DD'), findsWidgets);
      expect(state.liabilities.length, demoLiabilities.length);

      await _type(tester, 'liability-rate', '18');
      await _type(tester, 'liability-ends-on', '2027-02-28');
      await _tap(tester, 'liability-zakat');
      await _tap(tester, 'entry-save');

      final l = state.liabilities.last;
      expect(l.name, 'Personal loan');
      expect(l.ratePct, 18);
      expect(l.endsOn, DateTime(2027, 2, 28));
      expect(l.zakatDeductible, isTrue);
      expect(state.activity.first, contains('added the liability "Personal loan"'));
    });

    testWidgets('goal: a zero target is refused, then saved', (tester) async {
      final state = AppState();
      await _open(tester, state, (c) => showGoalForm(c));

      await _type(tester, 'goal-name', 'New car');
      await _type(tester, 'goal-target', '0');
      await _type(tester, 'goal-date', '2030-01-01');
      await _type(tester, 'goal-inflation', '-1');
      await _tap(tester, 'entry-save');
      expect(find.text('Must be more than zero.'), findsOneWidget);
      expect(state.goals.length, demoGoals.length);

      await _type(tester, 'goal-target', '4500000');
      await _tap(tester, 'entry-save');
      final g = state.goals.last;
      expect(g.name, 'New car');
      expect(g.targetToday, 4500000);
      expect(g.inflationPct, -1, reason: 'the inflation assumption has no sign check');
      expect(g.icon, '🎯');
    });

    testWidgets('goal: edit and delete', (tester) async {
      final state = AppState();
      final first = state.goals.first;
      await _open(tester, state, (c) => showGoalForm(c, goal: first));
      await _type(tester, 'goal-saved', '1');
      await _tap(tester, 'entry-save');
      expect(state.goals.first.saved, 1);

      await tester.tap(find.text('open'));
      await _settle(tester);
      await _tap(tester, 'entry-delete');
      await _tap(tester, 'confirm-delete-yes');
      expect(state.goals.any((g) => g.id == first.id), isFalse);
    });

    testWidgets('committee: members, months and payout are checked', (tester) async {
      final state = AppState();
      await state.deleteCommittee(demoCommittee.id);
      await _open(tester, state, (c) => showCommitteeForm(c));

      await _type(tester, 'committee-name', 'Street BC');
      await _type(tester, 'committee-monthly', '10000');
      await _type(tester, 'committee-members', '1');
      await _type(tester, 'committee-current', '0');
      await _type(tester, 'committee-payout', '3');
      await _type(tester, 'committee-started', '2026-07-01');
      await _tap(tester, 'entry-save');
      expect(find.text('A committee needs at least 2 members.'), findsOneWidget);
      expect(find.text('Months start at 1.'), findsOneWidget);
      expect(find.textContaining('last member\'s month (1)'), findsOneWidget);
      expect(state.committees, isEmpty);

      await _type(tester, 'committee-members', '12');
      await _type(tester, 'committee-current', '1');
      await _tap(tester, 'entry-save');
      final c = state.committees.single;
      expect(c.members, 12);
      expect(c.myPayoutMonth, 3);
      expect(c.startedOn, DateTime(2026, 7, 1));
      expect(state.activity.first, contains('added the committee "Street BC"'));
    });
  });
}
