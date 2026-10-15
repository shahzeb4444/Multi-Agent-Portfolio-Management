import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../models/models.dart';
import 'entry_form.dart';

/// Add or edit a liability (a loan, a card balance, an ijarah). Saves through
/// `AppState`.
Future<EntryResult?> showLiabilityForm(BuildContext context, {Liability? liability}) =>
    showEntryDialog(context, (_) => LiabilityForm(liability: liability));

class LiabilityForm extends StatefulWidget {
  const LiabilityForm({super.key, this.liability});

  final Liability? liability;

  @override
  State<LiabilityForm> createState() => _LiabilityFormState();
}

class _LiabilityFormState extends State<LiabilityForm> {
  final _form = GlobalKey<FormState>();
  bool _tried = false;

  late final TextEditingController _name, _institution, _outstanding, _monthly, _rate, _endsOn;
  late bool _islamic;
  late bool _zakatDeductible;

  Liability? get _original => widget.liability;

  @override
  void initState() {
    super.initState();
    final l = _original;
    _name = TextEditingController(text: l?.name ?? '');
    _institution = TextEditingController(text: l?.institution ?? '');
    _outstanding = TextEditingController(text: l == null ? '' : formatAmount(l.outstanding));
    _monthly = TextEditingController(text: l == null ? '' : formatAmount(l.monthlyPayment));
    _rate = TextEditingController(text: l == null ? '' : formatAmount(l.ratePct));
    _endsOn = TextEditingController(text: l == null ? '' : formatDay(l.endsOn));
    _islamic = l?.isIslamic ?? false;
    _zakatDeductible = l?.zakatDeductible ?? false;
  }

  @override
  void dispose() {
    for (final c in [_name, _institution, _outstanding, _monthly, _rate, _endsOn]) {
      c.dispose();
    }
    super.dispose();
  }

  Liability _build() => Liability(
        id: _original?.id ?? newLocalId('liability'),
        name: _name.text.trim(),
        institution: _institution.text.trim(),
        outstanding: parseAmount(_outstanding.text)!,
        monthlyPayment: parseAmount(_monthly.text) ?? 0,
        ratePct: parseAmount(_rate.text.replaceAll('%', ''))!,
        endsOn: parseDay(_endsOn.text)!,
        isIslamic: _islamic,
        zakatDeductible: _zakatDeductible,
      );

  void _save() {
    setState(() => _tried = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    final app = AppScope.read(context);
    final l = _build();
    Navigator.of(context).pop(EntryResult.saved);
    unawaited(_original == null ? app.addLiability(l) : app.updateLiability(l));
  }

  Future<void> _delete() async {
    final l = _original!;
    final app = AppScope.read(context);
    if (!await confirmDelete(context, name: l.name)) return;
    if (!mounted) return;
    Navigator.of(context).pop(EntryResult.deleted);
    unawaited(app.deleteLiability(l.id));
  }

  @override
  Widget build(BuildContext context) {
    final o = _original;
    return EntryDialog(
      formKey: _form,
      validateLive: _tried,
      eyebrow: 'Liability',
      title: o == null ? 'Add a liability' : 'Edit "${o.name}"',
      subtitle: o == null ? 'A loan, a card balance or anything else you owe.' : null,
      saveLabel: o == null ? 'Add liability' : 'Save changes',
      onSave: _save,
      onDelete: o == null ? null : _delete,
      children: [
        EntryField(
          key: const ValueKey('liability-name'),
          controller: _name,
          label: 'Name',
          hint: 'e.g. Car ijarah',
          validator: (v) => validateName(v, 'liability'),
        ),
        EntryField(
          key: const ValueKey('liability-institution'),
          controller: _institution,
          label: 'Lender (optional)',
        ),
        FieldPair(
          first: EntryField(
            key: const ValueKey('liability-outstanding'),
            controller: _outstanding,
            label: 'Outstanding, PKR',
            number: true,
            validator: validateAmount,
          ),
          second: EntryField(
            key: const ValueKey('liability-monthly'),
            controller: _monthly,
            label: 'Monthly payment, PKR (optional)',
            number: true,
            validator: (v) => validateAmount(v, required: false),
          ),
        ),
        FieldPair(
          first: EntryField(
            key: const ValueKey('liability-rate'),
            controller: _rate,
            label: 'Rate, % a year',
            hint: '0 if none',
            number: true,
            validator: validatePercent,
          ),
          second: DateField(
            key: const ValueKey('liability-ends-on'),
            controller: _endsOn,
            label: 'Ends on',
          ),
        ),
        SwitchField(
          key: const ValueKey('liability-islamic'),
          label: 'Islamic structure',
          help: 'For example an ijarah or diminishing musharakah: rent, not interest.',
          value: _islamic,
          onChanged: (v) => setState(() => _islamic = v),
        ),
        SwitchField(
          key: const ValueKey('liability-zakat'),
          label: 'Reduces the zakat base',
          help: 'Only debts payable within the zakat year reduce it.',
          value: _zakatDeductible,
          onChanged: (v) => setState(() => _zakatDeductible = v),
        ),
      ],
    );
  }
}
