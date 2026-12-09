import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'entry_form.dart';

/// ---------------------------------------------------------------------------
/// Add or edit a holding by hand. The form shows only what the chosen asset
/// class and valuation source need: a quantity and unit price for things
/// counted in units (shares, tola, fund units, foreign currency), an honest
/// low-high range when the value is an estimate, an income line where one is
/// paid. Everything goes through `AppState`.
/// ---------------------------------------------------------------------------

/// Optional parts of the holding form.
enum HoldingField { quantity, income, range }

/// Which optional parts the form shows for [assetClass] valued by [source].
Set<HoldingField> holdingFieldsFor(AssetClass assetClass, ValuationSource source) => {
      if (const {AssetClass.equity, AssetClass.gold, AssetClass.funds, AssetClass.foreign}
          .contains(assetClass))
        HoldingField.quantity,
      if (assetClass != AssetClass.gold && assetClass != AssetClass.committee) HoldingField.income,
      if (source == ValuationSource.estimated) HoldingField.range,
    };

/// Starting liquidity for a new holding of [c], as in the demo dataset. The
/// user can change it.
Liquidity defaultLiquidity(AssetClass c) => switch (c) {
      AssetClass.cash || AssetClass.foreign => Liquidity.instant,
      AssetClass.equity || AssetClass.funds || AssetClass.gold => Liquidity.days,
      AssetClass.property || AssetClass.savings => Liquidity.weeks,
      AssetClass.committee => Liquidity.locked,
    };

/// Starting Shariah status: "needs review" where a screen applies and has not
/// been run, "does not apply" where it does not.
ShariahStatus defaultShariah(AssetClass c) => switch (c) {
      AssetClass.property || AssetClass.gold || AssetClass.committee =>
        ShariahStatus.notApplicable,
      _ => ShariahStatus.review,
    };

String? _defaultUnit(AssetClass c) => switch (c) {
      AssetClass.equity => 'shares',
      AssetClass.gold => 'tola',
      AssetClass.funds => 'units',
      _ => null,
    };

/// Opens the form. With [holding] it edits that holding (and offers Delete);
/// without, it adds one, starting on [initialClass] when given.
Future<EntryResult?> showHoldingForm(BuildContext context,
        {Holding? holding, AssetClass? initialClass}) =>
    showEntryDialog(
      context,
      (_) => HoldingForm(holding: holding, initialClass: initialClass),
    );

class HoldingForm extends StatefulWidget {
  const HoldingForm({super.key, this.holding, this.initialClass});

  final Holding? holding;
  final AssetClass? initialClass;

  @override
  State<HoldingForm> createState() => _HoldingFormState();
}

class _HoldingFormState extends State<HoldingForm> {
  final _form = GlobalKey<FormState>();
  bool _tried = false;

  late AssetClass _class;
  late ValuationSource _source;
  late Liquidity _liquidity;
  late ShariahStatus _shariah;
  late bool _zakatable;

  late final TextEditingController _name, _subtitle, _institution, _value, _invested,
      _quantity, _unit, _unitPrice, _income, _low, _high, _zakatNote, _notes, _ticker;

  Holding? get _original => widget.holding;

  @override
  void initState() {
    super.initState();
    final h = _original;
    _class = h?.assetClass ?? widget.initialClass ?? AssetClass.cash;
    _source = h?.valuationSource ?? ValuationSource.manual;
    _liquidity = h?.liquidity ?? defaultLiquidity(_class);
    _shariah = h?.shariah ?? defaultShariah(_class);
    _zakatable = h?.zakatable ?? true;

    String amount(double? v) => v == null ? '' : formatAmount(v);
    _name = TextEditingController(text: h?.name ?? '');
    _subtitle = TextEditingController(text: h?.subtitle ?? '');
    _institution = TextEditingController(text: h?.institution ?? '');
    _value = TextEditingController(text: amount(h?.value));
    _invested = TextEditingController(text: amount(h?.invested));
    _quantity = TextEditingController(text: amount(h?.quantity));
    _unit = TextEditingController(text: h?.unit ?? (h == null ? _defaultUnit(_class) : null) ?? '');
    _unitPrice = TextEditingController(text: amount(h?.unitPrice));
    _income = TextEditingController(
        text: h == null || h.incomePerMonth == 0 ? '' : amount(h.incomePerMonth));
    _low = TextEditingController(text: amount(h?.valueLow));
    _high = TextEditingController(text: amount(h?.valueHigh));
    _zakatNote = TextEditingController(text: h?.zakatBasisNote ?? '');
    _notes = TextEditingController(text: h?.notes ?? '');
    _ticker = TextEditingController(text: h?.ticker ?? '');

    // Quantity times unit price fills in the value; it can still be typed over.
    _quantity.addListener(_fillValue);
    _unitPrice.addListener(_fillValue);
  }

  @override
  void dispose() {
    for (final c in [
      _name, _subtitle, _institution, _value, _invested, _quantity, _unit, _unitPrice,
      _income, _low, _high, _zakatNote, _notes, _ticker,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fillValue() {
    final q = parseAmount(_quantity.text), p = parseAmount(_unitPrice.text);
    if (q == null || p == null) return;
    final v = formatAmount((q * p * 100).roundToDouble() / 100);
    if (_value.text != v) _value.text = v;
  }

  Set<HoldingField> get _fields => holdingFieldsFor(_class, _source);

  /// Manual entries can be typed or estimated. A holding that came with a
  /// live or scheduled price keeps that option while it is being edited.
  List<ValuationSource> get _sources => [
        ValuationSource.manual,
        ValuationSource.estimated,
        if (_original != null &&
            (_original!.valuationSource == ValuationSource.market ||
                _original!.valuationSource == ValuationSource.contractual))
          _original!.valuationSource,
      ];

  void _setClass(AssetClass c) {
    if (c == _class) return;
    setState(() {
      final oldUnit = _defaultUnit(_class);
      _class = c;
      // A new entry follows the class's usual settings; an edit keeps what
      // was chosen.
      if (_original == null) {
        _liquidity = defaultLiquidity(c);
        _shariah = defaultShariah(c);
        if (_unit.text.isEmpty || _unit.text == oldUnit) _unit.text = _defaultUnit(c) ?? '';
      }
    });
  }

  Holding _build(AppState app) {
    final f = _fields;
    final o = _original;
    final value = parseAmount(_value.text)!;
    final low = f.contains(HoldingField.range) ? parseAmount(_low.text) : null;
    final high = f.contains(HoldingField.range) ? parseAmount(_high.text) : null;
    final valueChanged =
        o == null || value != o.value || low != o.valueLow || high != o.valueHigh;

    // A number typed here is not a feed price: once the value changes it is
    // recorded as entered by the user, and dated now.
    var source = _source;
    if (valueChanged &&
        (source == ValuationSource.market || source == ValuationSource.contractual)) {
      source = ValuationSource.manual;
    }
    final counted = f.contains(HoldingField.quantity);

    return Holding(
      id: o?.id ?? newLocalId('holding'),
      name: _name.text.trim(),
      subtitle: _subtitle.text.trim(),
      assetClass: _class,
      value: value,
      invested: parseAmount(_invested.text) ?? 0,
      valuationSource: source,
      liquidity: _liquidity,
      lastPriced: valueChanged ? app.today : o.lastPriced,
      quantity: counted ? parseAmount(_quantity.text) : null,
      unit: counted ? nonEmpty(_unit.text) : null,
      unitPrice: counted ? parseAmount(_unitPrice.text) : null,
      dayChangePct: o?.dayChangePct ?? 0,
      shariah: _shariah,
      zakatable: _zakatable,
      zakatBasisNote: nonEmpty(_zakatNote.text),
      institution: _institution.text.trim(),
      notes: nonEmpty(_notes.text),
      incomePerMonth: f.contains(HoldingField.income) ? parseAmount(_income.text) ?? 0 : 0,
      valueLow: low,
      valueHigh: high,
      tags: o?.tags ?? const [],
      // Only an equity carries a PSX symbol (D18).
      ticker: _class == AssetClass.equity && _ticker.text.trim().isNotEmpty ? normalizeTicker(_ticker.text) : null,
    );
  }

  void _save() {
    setState(() => _tried = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    final app = AppScope.read(context);
    final h = _build(app);
    Navigator.of(context).pop(EntryResult.saved);
    unawaited(_original == null ? app.addManualHolding(h) : app.updateHolding(h));
  }

  Future<void> _delete() async {
    final h = _original!;
    final app = AppScope.read(context);
    if (!await confirmDelete(context, name: h.name)) return;
    if (!mounted) return;
    Navigator.of(context).pop(EntryResult.deleted);
    unawaited(app.deleteHolding(h.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final f = _fields;
    final o = _original;
    final estimated = _source == ValuationSource.estimated;
    final sourceNote = (_source == ValuationSource.market ||
            _source == ValuationSource.contractual)
        ? '${_source.blurb}. Changing the value records it as "${ValuationSource.manual.label}".'
        : '${_source.blurb}. Saved with today\'s date as "last updated".';

    return EntryDialog(
      formKey: _form,
      validateLive: _tried,
      eyebrow: 'Manual entry',
      title: o == null ? 'Add a holding' : 'Edit "${o.name}"',
      subtitle: o == null
          ? 'Anything that leaves no digital trace still belongs in your portfolio.'
          : null,
      saveLabel: o == null ? 'Add holding' : 'Save changes',
      onSave: _save,
      onDelete: o == null ? null : _delete,
      children: [
        ChoiceChips<AssetClass>(
          label: 'Asset class',
          keyPrefix: 'holding-class',
          value: _class,
          options: AssetClass.values,
          labelOf: (a) => a.label,
          tooltipOf: (a) => a.blurb,
          tintOf: (a) => c.assetColor(a.key),
          onChanged: _setClass,
          note: _class.blurb,
        ),
        FieldGroup(
          title: 'What it is',
          children: [
            EntryField(
              key: const ValueKey('holding-name'),
              controller: _name,
              label: 'Name',
              hint: 'e.g. Meezan current account',
              validator: (v) => validateName(v, 'holding'),
            ),
            FieldPair(
              first: EntryField(
                key: const ValueKey('holding-subtitle'),
                controller: _subtitle,
                label: 'Description (optional)',
                hint: 'e.g. Salary account',
              ),
              second: EntryField(
                key: const ValueKey('holding-institution'),
                controller: _institution,
                label: 'Held at (optional)',
                hint: 'Bank, broker or place',
              ),
            ),
            if (_class == AssetClass.equity)
              EntryField(
                key: const ValueKey('holding-ticker'),
                controller: _ticker,
                label: 'PSX ticker (optional)',
                hint: 'e.g. OGDC',
                help: 'The PSX symbol lets the agents analyse this stock.',
                validator: validateTicker,
              ),
          ],
        ),
        if (f.contains(HoldingField.quantity))
          FieldGroup(
            title: 'Quantity',
            note: 'Quantity times unit price fills in the value.',
            children: [
              FieldPair(
                first: EntryField(
                  key: const ValueKey('holding-quantity'),
                  controller: _quantity,
                  label: 'Quantity (optional)',
                  number: true,
                  validator: (v) => validateAmount(v, required: false),
                ),
                second: EntryField(
                  key: const ValueKey('holding-unit'),
                  controller: _unit,
                  label: 'Unit (optional)',
                  hint: _class == AssetClass.foreign ? 'e.g. USD' : null,
                ),
              ),
              EntryField(
                key: const ValueKey('holding-unit-price'),
                controller: _unitPrice,
                label: 'Price per unit, PKR (optional)',
                number: true,
                validator: (v) => validateAmount(v, required: false),
              ),
            ],
          ),
        FieldGroup(
          title: 'Value',
          children: [
            ChoiceChips<ValuationSource>(
              label: 'Where the value comes from',
              keyPrefix: 'holding-source',
              value: _source,
              options: _sources,
              labelOf: (s) => s.label,
              tooltipOf: (s) => s.blurb,
              onChanged: (s) => setState(() => _source = s),
              note: sourceNote,
            ),
            FieldPair(
              first: EntryField(
                key: const ValueKey('holding-value'),
                controller: _value,
                label: estimated ? 'Best estimate, PKR' : 'Current value, PKR',
                number: true,
                validator: validateAmount,
              ),
              second: EntryField(
                key: const ValueKey('holding-invested'),
                controller: _invested,
                label: 'Amount invested, PKR (optional)',
                number: true,
                validator: (v) => validateAmount(v, required: false),
              ),
            ),
            if (f.contains(HoldingField.range))
              FieldPair(
                first: EntryField(
                  key: const ValueKey('holding-low'),
                  controller: _low,
                  label: 'Low estimate, PKR',
                  number: true,
                  validator: validateAmount,
                ),
                second: EntryField(
                  key: const ValueKey('holding-high'),
                  controller: _high,
                  label: 'High estimate, PKR',
                  number: true,
                  validator: (v) => validateRangeHigh(_low.text, v),
                ),
              ),
            if (f.contains(HoldingField.income))
              EntryField(
                key: const ValueKey('holding-income'),
                controller: _income,
                label: _class == AssetClass.property
                    ? 'Rent per month, PKR (optional)'
                    : 'Income per month, PKR (optional)',
                help: 'Profit, dividend or rent this holding pays out.',
                number: true,
                validator: (v) => validateAmount(v, required: false),
              ),
          ],
        ),
        ChoiceChips<Liquidity>(
          label: 'How fast it can become cash',
          keyPrefix: 'holding-liquidity',
          value: _liquidity,
          options: Liquidity.values,
          labelOf: (l) => l.label,
          tooltipOf: (l) => l.blurb,
          onChanged: (l) => setState(() => _liquidity = l),
          note: _liquidity.blurb,
        ),
        ChoiceChips<ShariahStatus>(
          label: 'Shariah status',
          keyPrefix: 'holding-shariah',
          value: _shariah,
          options: ShariahStatus.values,
          labelOf: (s) => s == ShariahStatus.notApplicable ? 'Does not apply' : s.label,
          tooltipOf: (s) => s.blurb,
          onChanged: (s) => setState(() => _shariah = s),
          note: _shariah.blurb,
        ),
        FieldGroup(
          title: 'Zakat',
          children: [
            SwitchField(
              key: const ValueKey('holding-zakatable'),
              label: 'Counts toward zakat',
              help: 'Off for things zakat does not fall on, such as a home you live in.',
              value: _zakatable,
              onChanged: (v) => setState(() => _zakatable = v),
            ),
            EntryField(
              key: const ValueKey('holding-zakat-note'),
              controller: _zakatNote,
              label: 'Zakat note (optional)',
              hint: 'Why it is in or out of the zakat base',
              maxLines: 2,
            ),
          ],
        ),
        EntryField(
          key: const ValueKey('holding-notes'),
          controller: _notes,
          label: 'Notes (optional)',
          maxLines: 3,
        ),
        if (o != null)
          Text(
            'Last updated ${Dates.long(o.lastPriced)} (${o.valuationSource.label}).',
            style: AppType.body(c.inkFaint, size: 11.5),
          ),
      ],
    );
  }
}

/// A new value for a holding that is entered or estimated by hand. The value
/// is recorded as "You entered" and dated now.
Future<EntryResult?> showRevalueForm(BuildContext context, Holding holding) =>
    showEntryDialog(context, (_) => RevalueForm(holding: holding));

class RevalueForm extends StatefulWidget {
  const RevalueForm({super.key, required this.holding});

  final Holding holding;

  @override
  State<RevalueForm> createState() => _RevalueFormState();
}

class _RevalueFormState extends State<RevalueForm> {
  final _form = GlobalKey<FormState>();
  late final _value = TextEditingController(text: formatAmount(widget.holding.value));
  bool _tried = false;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _tried = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    final app = AppScope.read(context);
    final v = parseAmount(_value.text)!;
    Navigator.of(context).pop(EntryResult.saved);
    unawaited(app.revalue(widget.holding.id, v));
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.holding;
    return EntryDialog(
      formKey: _form,
      validateLive: _tried,
      eyebrow: 'Revalue',
      title: h.name,
      subtitle: 'Last updated ${Dates.long(h.lastPriced)} at '
          '${Money.pkr(h.value, compactStyle: false)} (${h.valuationSource.label}).',
      saveLabel: 'Save value',
      onSave: _save,
      children: [
        EntryField(
          key: const ValueKey('revalue-value'),
          controller: _value,
          label: 'Value today, PKR',
          help: 'Recorded as "${ValuationSource.manual.label}" and dated now.',
          number: true,
          validator: validateAmount,
        ),
      ],
    );
  }
}
