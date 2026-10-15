import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/data/demo_data.dart';
import 'package:portfolio_app/data/supabase_mappers.dart';
import 'package:portfolio_app/models/models.dart';
import 'package:portfolio_app/models/profile.dart';

/// Row <-> model mapping for the Supabase tables. Pure functions, no network.

const _uuid = '6f1c2a3b-4d5e-4f60-8a7b-9c0d1e2f3a4b';

/// What the server adds to every stored row; the app must ignore all of it.
DbRow _stored(DbRow sent) => {
      'id': _uuid,
      'user_id': '11111111-2222-4333-8444-555555555555',
      'demo_key': 'eq-mebl',
      'created_at': '2026-10-15T09:00:00.000000+00:00',
      'updated_at': '2026-10-15T09:00:00.000000+00:00',
      ...sent,
    };

const _serverOnly = {'id', 'user_id', 'demo_key', 'created_at', 'updated_at'};

Holding _fullHolding({
  AssetClass assetClass = AssetClass.equity,
  ShariahStatus shariah = ShariahStatus.compliant,
  ValuationSource source = ValuationSource.market,
  Liquidity liquidity = Liquidity.days,
}) =>
    Holding(
      id: 'local-id',
      name: 'MEBL',
      subtitle: 'Meezan Bank Ltd',
      assetClass: assetClass,
      value: 462720.5,
      invested: 288000,
      valuationSource: source,
      liquidity: liquidity,
      lastPriced: DateTime(2026, 10, 15, 14, 30, 5, 250),
      quantity: 1200.12345678,
      unit: 'shares',
      unitPrice: 385.6,
      dayChangePct: -1.24,
      shariah: shariah,
      zakatable: false,
      zakatBasisNote: 'Held for income',
      institution: 'AKD Securities',
      notes: 'A note',
      incomePerMonth: 4800,
      valueLow: 400000,
      valueHigh: 500000,
      tags: const ['KMI-30', 'Bank'],
    );

void _expectSameHolding(Holding a, Holding b) {
  expect(a.name, b.name);
  expect(a.subtitle, b.subtitle);
  expect(a.assetClass, b.assetClass);
  expect(a.value, b.value);
  expect(a.invested, b.invested);
  expect(a.valuationSource, b.valuationSource);
  expect(a.liquidity, b.liquidity);
  expect(a.lastPriced.isAtSameMomentAs(b.lastPriced), isTrue,
      reason: '${a.lastPriced} vs ${b.lastPriced}');
  expect(a.quantity, b.quantity);
  expect(a.unit, b.unit);
  expect(a.unitPrice, b.unitPrice);
  expect(a.dayChangePct, b.dayChangePct);
  expect(a.shariah, b.shariah);
  expect(a.zakatable, b.zakatable);
  expect(a.zakatBasisNote, b.zakatBasisNote);
  expect(a.institution, b.institution);
  expect(a.notes, b.notes);
  expect(a.incomePerMonth, b.incomePerMonth);
  expect(a.valueLow, b.valueLow);
  expect(a.valueHigh, b.valueHigh);
  expect(a.tags, b.tags);
}

void main() {
  group('holdings', () {
    test('round trip keeps every field and takes the database id', () {
      final h = _fullHolding();
      final back = holdingFromRow(_stored(holdingToRow(h)));
      expect(back.id, _uuid);
      _expectSameHolding(back, h);
    });

    test('nullable fields survive as null', () {
      final h = Holding(
        id: 'x',
        name: 'Cash',
        subtitle: '',
        assetClass: AssetClass.cash,
        value: 0,
        invested: 0,
        valuationSource: ValuationSource.manual,
        liquidity: Liquidity.instant,
        lastPriced: DateTime(2026, 1, 1),
      );
      final row = holdingToRow(h);
      for (final k in ['quantity', 'unit', 'unit_price', 'zakat_basis_note', 'notes', 'value_low', 'value_high']) {
        expect(row.containsKey(k), isTrue, reason: k);
        expect(row[k], isNull, reason: k);
      }
      expect(row['tags'], isEmpty);
      final back = holdingFromRow(_stored(row));
      _expectSameHolding(back, h);
      expect(back.shariah, ShariahStatus.notApplicable);
    });

    test('every enum value round trips by name, the asset class by key', () {
      for (final c in AssetClass.values) {
        final row = holdingToRow(_fullHolding(assetClass: c));
        expect(row['asset_class'], c.key);
        expect(holdingFromRow(_stored(row)).assetClass, c);
      }
      for (final s in ShariahStatus.values) {
        final row = holdingToRow(_fullHolding(shariah: s));
        expect(row['shariah'], s.name);
        expect(holdingFromRow(_stored(row)).shariah, s);
      }
      expect(holdingToRow(_fullHolding(shariah: ShariahStatus.nonCompliant))['shariah'], 'nonCompliant');
      expect(holdingToRow(_fullHolding(shariah: ShariahStatus.notApplicable))['shariah'], 'notApplicable');
      for (final v in ValuationSource.values) {
        expect(holdingFromRow(_stored(holdingToRow(_fullHolding(source: v)))).valuationSource, v);
      }
      for (final l in Liquidity.values) {
        expect(holdingFromRow(_stored(holdingToRow(_fullHolding(liquidity: l)))).liquidity, l);
      }
    });

    test('the whole demo dataset round trips', () {
      for (final h in demoHoldings) {
        _expectSameHolding(holdingFromRow(_stored(holdingToRow(h))), h);
      }
    });

    test('never sends id, user_id or server-managed columns', () {
      final row = holdingToRow(_fullHolding());
      expect(row.keys.toSet().intersection(_serverOnly), isEmpty);
    });

    test('numeric columns accept ints and numeric strings', () {
      final row = _stored(holdingToRow(_fullHolding()))
        ..['value'] = 842400
        ..['invested'] = '288000.00'
        ..['quantity'] = 1200;
      final h = holdingFromRow(row);
      expect(h.value, 842400.0);
      expect(h.invested, 288000.0);
      expect(h.quantity, 1200.0);
    });

    test('an unknown enum value or a bad number is a FormatException naming the column', () {
      final badShariah = _stored(holdingToRow(_fullHolding()))..['shariah'] = 'halal';
      expect(() => holdingFromRow(badShariah),
          throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('holdings.shariah'))));
      final badClass = _stored(holdingToRow(_fullHolding()))..['asset_class'] = 'crypto';
      expect(() => holdingFromRow(badClass), throwsFormatException);
      // The Dart name with different case is not accepted either.
      final badCase = _stored(holdingToRow(_fullHolding()))..['shariah'] = 'noncompliant';
      expect(() => holdingFromRow(badCase), throwsFormatException);
      final badValue = _stored(holdingToRow(_fullHolding()))..['value'] = 'lots';
      expect(() => holdingFromRow(badValue),
          throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('holdings.value'))));
    });

    test('names are trimmed before sending', () {
      final h = Holding(
        id: 'x',
        name: '  Wallet  ',
        subtitle: '',
        assetClass: AssetClass.cash,
        value: 1,
        invested: 1,
        valuationSource: ValuationSource.manual,
        liquidity: Liquidity.instant,
        lastPriced: DateTime(2026),
      );
      expect(holdingToRow(h)['name'], 'Wallet');
    });
  });

  group('timestamps and dates', () {
    test('timestamps are sent in UTC and read back as the same instant, local', () {
      final local = DateTime(2026, 10, 15, 23, 45, 10, 123);
      final sent = formatTimestamp(local);
      expect(sent, endsWith('Z'));
      final back = parseTimestamp(sent, 't');
      expect(back.isUtc, isFalse);
      expect(back.isAtSameMomentAs(local), isTrue);
    });

    test('Postgres timestamptz text with an offset and microseconds parses', () {
      final t = parseTimestamp('2026-10-15T10:20:30.123456+05:00', 't');
      expect(t.isAtSameMomentAs(DateTime.utc(2026, 10, 15, 5, 20, 30, 123, 456)), isTrue);
    });

    test('dates keep the calendar day with no zone shift', () {
      expect(formatDate(DateTime(2028, 5, 1, 23, 59)), '2028-05-01');
      expect(formatDate(DateTime(2028, 5, 1, 0, 0)), '2028-05-01');
      expect(formatDate(DateTime(987, 1, 2)), '0987-01-02');
      expect(parseDate('2028-05-01', 'd'), DateTime(2028, 5, 1));
      expect(parseDate('2028-05-01', 'd').isUtc, isFalse);
    });

    test('a missing or malformed date or timestamp names the column', () {
      expect(() => parseDate(null, 'goals.target_date'),
          throwsA(isA<FormatException>().having((e) => e.message, 'm', contains('goals.target_date'))));
      expect(() => parseDate('01/05/2028', 'd'), throwsFormatException);
      expect(() => parseTimestamp('yesterday', 't'), throwsFormatException);
      expect(() => parseTimestamp(42, 't'), throwsFormatException);
    });
  });

  group('liabilities, goals, committees', () {
    test('liability round trip', () {
      for (final l in demoLiabilities) {
        final row = liabilityToRow(l);
        expect(row.keys.toSet().intersection(_serverOnly), isEmpty);
        expect(row['ends_on'], formatDate(l.endsOn));
        final back = liabilityFromRow(_stored(row));
        expect(back.id, _uuid);
        expect(back.name, l.name);
        expect(back.institution, l.institution);
        expect(back.outstanding, l.outstanding);
        expect(back.monthlyPayment, l.monthlyPayment);
        expect(back.ratePct, l.ratePct);
        expect(back.endsOn, DateTime(l.endsOn.year, l.endsOn.month, l.endsOn.day));
        expect(back.isIslamic, l.isIslamic);
        expect(back.zakatDeductible, l.zakatDeductible);
      }
    });

    test('goal round trip, with and without a note', () {
      for (final g in [
        ...demoGoals,
        Goal(
          id: 'g',
          name: 'No note',
          icon: '🎯',
          targetToday: 1,
          saved: 0,
          targetDate: DateTime(2030, 12, 31),
          monthly: 0,
          inflationPct: -1.5,
        ),
      ]) {
        final row = goalToRow(g);
        expect(row.keys.toSet().intersection(_serverOnly), isEmpty);
        final back = goalFromRow(_stored(row));
        expect(back.id, _uuid);
        expect(back.name, g.name);
        expect(back.icon, g.icon);
        expect(back.targetToday, g.targetToday);
        expect(back.saved, g.saved);
        expect(back.targetDate, DateTime(g.targetDate.year, g.targetDate.month, g.targetDate.day));
        expect(back.monthly, g.monthly);
        expect(back.inflationPct, g.inflationPct);
        expect(back.note, g.note);
      }
    });

    test('committee round trip; whole-number numerics read as ints', () {
      final c = demoCommittee;
      final row = committeeToRow(c);
      expect(row.keys.toSet().intersection(_serverOnly), isEmpty);
      final back = committeeFromRow(_stored(row)..['members'] = 20.0);
      expect(back.id, _uuid);
      expect(back.name, c.name);
      expect(back.monthlyAmount, c.monthlyAmount);
      expect(back.members, c.members);
      expect(back.currentMonth, c.currentMonth);
      expect(back.myPayoutMonth, c.myPayoutMonth);
      expect(back.organiser, c.organiser);
      expect(back.startedOn, DateTime(c.startedOn.year, c.startedOn.month, c.startedOn.day));
      expect(() => committeeFromRow(_stored(row)..['members'] = 2.5), throwsFormatException);
    });
  });

  group('profiles and activity', () {
    DbRow profileRow(UserProfile p) => {
          'user_id': '11111111-2222-4333-8444-555555555555',
          'display_name': 'Ayesha',
          'city': 'Lahore',
          'created_at': '2026-10-15T09:00:00+00:00',
          'updated_at': '2026-10-15T09:00:00+00:00',
          ...profileToRow(p),
        };

    test('round trip with no risk profile yet', () {
      const p = UserProfile(captureMode: CaptureMode.manual);
      final row = profileToRow(p);
      expect(row['risk_profile'], isNull);
      expect(row.containsKey('risk_profile'), isTrue);
      expect(profileFromRow(profileRow(p)), p);
    });

    test('every enum value round trips', () {
      for (final r in RiskProfile.values) {
        for (final d in ViewDensity.values) {
          final p = UserProfile(riskProfile: r, viewDensity: d, isFiler: true, islamicOnly: false);
          expect(profileFromRow(profileRow(p)), p);
        }
      }
      for (final m in ExplanationMode.values) {
        expect(profileFromRow(profileRow(UserProfile(explanationMode: m))).explanationMode, m);
      }
      for (final m in CaptureMode.values) {
        expect(profileFromRow(profileRow(UserProfile(captureMode: m))).captureMode, m);
      }
      for (final n in NisabBasis.values) {
        expect(profileFromRow(profileRow(UserProfile(nisabBasis: n))).nisabBasis, n);
      }
    });

    test('only settings columns are sent; name, city and user_id are left alone', () {
      final row = profileToRow(const UserProfile());
      expect(row.keys.toSet(), {
        'explanation_mode',
        'capture_mode',
        'nisab_basis',
        'islamic_only',
        'is_filer',
        'risk_profile',
        'view_density',
      });
    });

    test('an unknown risk profile is rejected', () {
      final row = profileRow(const UserProfile())..['risk_profile'] = 'reckless';
      expect(() => profileFromRow(row), throwsFormatException);
    });

    test('activity: only the message is sent; created_at comes back as local time', () {
      final e = ActivityEntry(message: '  Added a holding ', createdAt: DateTime(2026));
      expect(activityToRow(e), {'message': 'Added a holding'});
      final back = activityFromRow({
        'id': _uuid,
        'user_id': 'u',
        'message': 'Added a holding',
        'created_at': '2026-10-15T09:00:00.5+00:00',
      });
      expect(back.message, 'Added a holding');
      expect(back.createdAt.isAtSameMomentAs(DateTime.utc(2026, 10, 15, 9, 0, 0, 500)), isTrue);
      expect(back.createdAt.isUtc, isFalse);
    });
  });

  group('validation mirrors the check constraints', () {
    Holding holding({String name = 'Cash', double value = 1, double invested = 1, double? low, double? high}) =>
        Holding(
          id: 'x',
          name: name,
          subtitle: '',
          assetClass: AssetClass.cash,
          value: value,
          invested: invested,
          valuationSource: ValuationSource.manual,
          liquidity: Liquidity.instant,
          lastPriced: DateTime(2026),
          valueLow: low,
          valueHigh: high,
        );

    test('holdings', () {
      expect(holdingProblem(holding()), isNull);
      expect(holdingProblem(holding(value: 0)), isNull);
      expect(holdingProblem(holding(name: '   ')), 'Give the holding a name.');
      expect(holdingProblem(holding(value: -1)), 'The value cannot be negative.');
      expect(holdingProblem(holding(invested: -1)), 'The amount invested cannot be negative.');
      expect(holdingProblem(holding(low: 2, high: 1)), contains('low estimate'));
      expect(holdingProblem(holding(low: 1, high: 1)), isNull);
      expect(holdingProblem(holding(value: double.nan)), 'The value is not a number.');
      expect(holdingProblem(holding(value: double.infinity)), 'The value is not a number.');
    });

    test('liabilities', () {
      Liability l({String name = 'Loan', double out = 1, double pay = 0, double rate = 0}) => Liability(
          id: 'x',
          name: name,
          institution: '',
          outstanding: out,
          monthlyPayment: pay,
          ratePct: rate,
          endsOn: DateTime(2030));
      expect(liabilityProblem(l()), isNull);
      expect(liabilityProblem(l(out: 0)), isNull);
      expect(liabilityProblem(l(name: '')), 'Give the liability a name.');
      expect(liabilityProblem(l(out: -1)), contains('outstanding'));
      expect(liabilityProblem(l(pay: -1)), contains('monthly payment'));
      expect(liabilityProblem(l(rate: -0.5)), contains('rate'));
    });

    test('goals', () {
      Goal g({String name = 'Hajj', double target = 1, double saved = 0, double monthly = 0}) => Goal(
          id: 'x',
          name: name,
          icon: '🎯',
          targetToday: target,
          saved: saved,
          targetDate: DateTime(2030),
          monthly: monthly,
          inflationPct: 0);
      expect(goalProblem(g()), isNull);
      expect(goalProblem(g(name: ' ')), 'Give the goal a name.');
      expect(goalProblem(g(target: 0)), 'The target must be more than zero.');
      expect(goalProblem(g(saved: -1)), contains('saved'));
      expect(goalProblem(g(monthly: -1)), contains('monthly'));
    });

    test('committees', () {
      Committee c({String name = 'BC', double amount = 1, int members = 2, int current = 1, int payout = 1}) =>
          Committee(
              id: 'x',
              name: name,
              monthlyAmount: amount,
              members: members,
              currentMonth: current,
              myPayoutMonth: payout,
              organiser: '',
              startedOn: DateTime(2026));
      expect(committeeProblem(c()), isNull);
      expect(committeeProblem(c(members: 2, payout: 2)), isNull);
      expect(committeeProblem(c(name: '')), 'Give the committee a name.');
      expect(committeeProblem(c(amount: 0)), contains('more than zero'));
      expect(committeeProblem(c(members: 1)), contains('at least 2'));
      expect(committeeProblem(c(current: 0)), contains('current month'));
      expect(committeeProblem(c(payout: 0)), contains('payout month starts'));
      expect(committeeProblem(c(members: 5, payout: 6)), contains('(5)'));
    });

    test('activity', () {
      expect(activityProblem(ActivityEntry(message: 'x', createdAt: DateTime(2026))), isNull);
      expect(activityProblem(ActivityEntry(message: ' ', createdAt: DateTime(2026))), isNotNull);
    });
  });
}
