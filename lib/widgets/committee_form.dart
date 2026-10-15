import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../models/models.dart';
import 'entry_form.dart';

/// Add or edit the committee (BC / kameti). The app tracks one committee.
Future<EntryResult?> showCommitteeForm(BuildContext context, {Committee? committee}) =>
    showEntryDialog(context, (_) => CommitteeForm(committee: committee));

class CommitteeForm extends StatefulWidget {
  const CommitteeForm({super.key, this.committee});

  final Committee? committee;

  @override
  State<CommitteeForm> createState() => _CommitteeFormState();
}

class _CommitteeFormState extends State<CommitteeForm> {
  final _form = GlobalKey<FormState>();
  bool _tried = false;

  late final TextEditingController _name, _monthly, _members, _current, _payout, _organiser,
      _started;

  Committee? get _original => widget.committee;

  @override
  void initState() {
    super.initState();
    final c = _original;
    _name = TextEditingController(text: c?.name ?? '');
    _monthly = TextEditingController(text: c == null ? '' : formatAmount(c.monthlyAmount));
    _members = TextEditingController(text: c?.members.toString() ?? '');
    _current = TextEditingController(text: c?.currentMonth.toString() ?? '');
    _payout = TextEditingController(text: c?.myPayoutMonth.toString() ?? '');
    _organiser = TextEditingController(text: c?.organiser ?? '');
    _started = TextEditingController(text: c == null ? '' : formatDay(c.startedOn));
  }

  @override
  void dispose() {
    for (final c in [_name, _monthly, _members, _current, _payout, _organiser, _started]) {
      c.dispose();
    }
    super.dispose();
  }

  Committee _build() => Committee(
        id: _original?.id ?? newLocalId('committee'),
        name: _name.text.trim(),
        monthlyAmount: parseAmount(_monthly.text)!,
        members: parseWhole(_members.text)!,
        currentMonth: parseWhole(_current.text)!,
        myPayoutMonth: parseWhole(_payout.text)!,
        organiser: _organiser.text.trim(),
        startedOn: parseDay(_started.text)!,
      );

  void _save() {
    setState(() => _tried = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    final app = AppScope.read(context);
    final c = _build();
    Navigator.of(context).pop(EntryResult.saved);
    unawaited(_original == null ? app.addCommittee(c) : app.updateCommittee(c));
  }

  Future<void> _delete() async {
    final c = _original!;
    final app = AppScope.read(context);
    if (!await confirmDelete(
      context,
      name: c.name,
      consequence: 'The committee and its schedule are removed. A committee holding in your '
          'portfolio is not changed. The deletion is recorded in your activity log.',
    )) {
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(EntryResult.deleted);
    unawaited(app.deleteCommittee(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final o = _original;
    return EntryDialog(
      formKey: _form,
      validateLive: _tried,
      eyebrow: 'Committee (BC / kameti)',
      title: o == null ? 'Add your committee' : 'Edit "${o.name}"',
      subtitle: o == null
          ? 'The schedule and implied rate are worked out from these numbers.'
          : null,
      saveLabel: o == null ? 'Add committee' : 'Save changes',
      onSave: _save,
      onDelete: o == null ? null : _delete,
      children: [
        EntryField(
          key: const ValueKey('committee-name'),
          controller: _name,
          label: 'Name',
          hint: 'e.g. Family committee',
          validator: (v) => validateName(v, 'committee'),
        ),
        FieldPair(
          first: EntryField(
            key: const ValueKey('committee-monthly'),
            controller: _monthly,
            label: 'Monthly amount, PKR',
            number: true,
            validator: (v) => validateAmount(v, positive: true),
          ),
          second: EntryField(
            key: const ValueKey('committee-members'),
            controller: _members,
            label: 'Members',
            number: true,
            validator: (v) =>
                validateWhole(v, min: 2, tooSmall: 'A committee needs at least 2 members.'),
          ),
        ),
        FieldPair(
          first: EntryField(
            key: const ValueKey('committee-current'),
            controller: _current,
            label: 'Current month',
            help: 'Month 1 is the first payment.',
            number: true,
            validator: (v) => validateWhole(v, min: 1, tooSmall: 'Months start at 1.'),
          ),
          second: EntryField(
            key: const ValueKey('committee-payout'),
            controller: _payout,
            label: 'Your payout month',
            number: true,
            validator: (v) => validatePayoutMonth(v, _members.text),
          ),
        ),
        FieldPair(
          first: EntryField(
            key: const ValueKey('committee-organiser'),
            controller: _organiser,
            label: 'Organiser (optional)',
          ),
          second: DateField(
            key: const ValueKey('committee-started'),
            controller: _started,
            label: 'Started on',
          ),
        ),
      ],
    );
  }
}
