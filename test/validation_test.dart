import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/data/validation.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/widgets/holding_form.dart';

/// The form rules mirror the check constraints in
/// supabase/migrations/20261015000001_core_tables.sql.
void main() {
  group('parsing', () {
    test('amounts accept grouping commas, spaces and a PKR or Rs prefix', () {
      expect(parseAmount('1,50,000'), 150000);
      expect(parseAmount(' 2 500.75 '), 2500.75);
      expect(parseAmount('PKR 1,000'), 1000);
      expect(parseAmount('Rs. 99'), 99);
      expect(parseAmount('-12'), -12);
    });

    test('amounts reject empty and non-numbers', () {
      expect(parseAmount(''), isNull);
      expect(parseAmount(null), isNull);
      expect(parseAmount('abc'), isNull);
      expect(parseAmount('1.2.3'), isNull);
      expect(parseAmount('NaN'), isNull);
      expect(parseAmount('Infinity'), isNull);
    });

    test('whole numbers', () {
      expect(parseWhole('12'), 12);
      expect(parseWhole(' 3 '), 3);
      expect(parseWhole('2.5'), isNull);
      expect(parseWhole('x'), isNull);
    });

    test('days are real calendar dates in YYYY-MM-DD', () {
      expect(parseDay('2027-06-30'), DateTime(2027, 6, 30));
      expect(parseDay('2027-6-3'), DateTime(2027, 6, 3));
      expect(parseDay('2027-02-30'), isNull, reason: 'no rolling over into March');
      expect(parseDay('2027-13-01'), isNull);
      expect(parseDay('30/06/2027'), isNull);
      expect(parseDay(''), isNull);
      expect(formatDay(DateTime(2027, 1, 5)), '2027-01-05');
      expect(parseDay(formatDay(DateTime(2031, 12, 31))), DateTime(2031, 12, 31));
    });

    test('amounts format without grouping or a trailing .0', () {
      expect(formatAmount(150000), '150000');
      expect(formatAmount(12.5), '12.5');
    });
  });

  group('field validators', () {
    test('names must not be blank (length(trim(name)) > 0)', () {
      expect(validateName('', 'goal'), 'Give the goal a name.');
      expect(validateName('   ', 'holding'), 'Give the holding a name.');
      expect(validateName('Hajj', 'goal'), isNull);
    });

    test('amounts are non-negative (value >= 0)', () {
      expect(validateAmount(''), 'Enter an amount.');
      expect(validateAmount('', required: false), isNull);
      expect(validateAmount('ten'), contains('Enter a number'));
      expect(validateAmount('-1'), 'Cannot be negative.');
      expect(validateAmount('0'), isNull);
      expect(validateAmount('1,000'), isNull);
    });

    test('positive amounts refuse zero (target_today > 0, monthly_amount > 0)', () {
      expect(validateAmount('0', positive: true), 'Must be more than zero.');
      expect(validateAmount('-5', positive: true), 'Must be more than zero.');
      expect(validateAmount('1', positive: true), isNull);
    });

    test('rates are non-negative; inflation may be negative', () {
      expect(validatePercent(''), isNotNull);
      expect(validatePercent('-1'), 'Cannot be negative.');
      expect(validatePercent('12.5%'), isNull);
      expect(validatePercent('-1', allowNegative: true), isNull);
      expect(validatePercent('x', allowNegative: true), contains('Enter a number'));
    });

    test('whole numbers with a minimum (members > 1, months >= 1)', () {
      String? members(String v) => validateWhole(v, min: 2, tooSmall: 'too few');
      expect(members(''), 'Enter a number.');
      expect(members('2.5'), 'Enter a whole number.');
      expect(members('1'), 'too few');
      expect(members('2'), isNull);
    });

    test('dates are required and well formed', () {
      expect(validateDay(''), 'Enter a date.');
      expect(validateDay('tomorrow'), contains('YYYY-MM-DD'));
      expect(validateDay('2027-06-30'), isNull);
    });

    test('the high estimate cannot be below the low one (value_low <= value_high)', () {
      expect(validateRangeHigh('100', '50'), 'Cannot be below the low estimate.');
      expect(validateRangeHigh('100', '100'), isNull);
      expect(validateRangeHigh('', '50'), isNull);
      expect(validateRangeHigh('1', ''), 'Enter an amount.');
    });

    test('the payout month is within the members (my_payout_month <= members)', () {
      expect(validatePayoutMonth('0', '10'), 'Months start at 1.');
      expect(validatePayoutMonth('11', '10'), contains('(10)'));
      expect(validatePayoutMonth('10', '10'), isNull);
      // Members not filled in yet: the members field reports its own error.
      expect(validatePayoutMonth('3', ''), isNull);
    });
  });

  group('holding form fields by class and source', () {
    test('quantity and unit price only for things counted in units', () {
      for (final c in AssetClass.values) {
        final counted = holdingFieldsFor(c, ValuationSource.manual).contains(HoldingField.quantity);
        expect(
          counted,
          {AssetClass.equity, AssetClass.gold, AssetClass.funds, AssetClass.foreign}.contains(c),
          reason: c.name,
        );
      }
    });

    test('a range only when the value is estimated', () {
      expect(holdingFieldsFor(AssetClass.property, ValuationSource.manual),
          isNot(contains(HoldingField.range)));
      expect(holdingFieldsFor(AssetClass.property, ValuationSource.estimated),
          contains(HoldingField.range));
    });

    test('no income line for gold or a committee', () {
      expect(holdingFieldsFor(AssetClass.gold, ValuationSource.manual),
          isNot(contains(HoldingField.income)));
      expect(holdingFieldsFor(AssetClass.committee, ValuationSource.manual),
          isNot(contains(HoldingField.income)));
      expect(holdingFieldsFor(AssetClass.property, ValuationSource.manual),
          contains(HoldingField.income));
    });

    test('class defaults', () {
      expect(defaultLiquidity(AssetClass.cash), Liquidity.instant);
      expect(defaultLiquidity(AssetClass.property), Liquidity.weeks);
      expect(defaultLiquidity(AssetClass.committee), Liquidity.locked);
      expect(defaultShariah(AssetClass.equity), ShariahStatus.review);
      expect(defaultShariah(AssetClass.gold), ShariahStatus.notApplicable);
    });
  });
}
