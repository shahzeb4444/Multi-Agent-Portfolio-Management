import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../models/models.dart';
import 'entry_form.dart';

/// Add or edit a goal. A goal is held as "what it costs today" plus an
/// inflation assumption; the Goals page derives the future figure.
Future<EntryResult?> showGoalForm(BuildContext context, {Goal? goal}) =>
    showEntryDialog(context, (_) => GoalForm(goal: goal));

class GoalForm extends StatefulWidget {
  const GoalForm({super.key, this.goal});

  final Goal? goal;

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  /// The database default for `goals.icon`.
  static const _defaultIcon = '🎯';

  final _form = GlobalKey<FormState>();
  bool _tried = false;

  late final TextEditingController _icon, _name, _target, _saved, _date, _monthly, _inflation,
      _note;

  Goal? get _original => widget.goal;

  @override
  void initState() {
    super.initState();
    final g = _original;
    String amount(double? v) => v == null ? '' : formatAmount(v);
    _icon = TextEditingController(text: g?.icon ?? _defaultIcon);
    _name = TextEditingController(text: g?.name ?? '');
    _target = TextEditingController(text: amount(g?.targetToday));
    _saved = TextEditingController(text: amount(g?.saved));
    _date = TextEditingController(text: g == null ? '' : formatDay(g.targetDate));
    _monthly = TextEditingController(text: amount(g?.monthly));
    _inflation = TextEditingController(text: amount(g?.inflationPct));
    _note = TextEditingController(text: g?.note ?? '');
  }

  @override
  void dispose() {
    for (final c in [_icon, _name, _target, _saved, _date, _monthly, _inflation, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Goal _build() => Goal(
        id: _original?.id ?? newLocalId('goal'),
        name: _name.text.trim(),
        icon: nonEmpty(_icon.text) ?? _defaultIcon,
        targetToday: parseAmount(_target.text)!,
        saved: parseAmount(_saved.text) ?? 0,
        targetDate: parseDay(_date.text)!,
        monthly: parseAmount(_monthly.text) ?? 0,
        inflationPct: parseAmount(_inflation.text.replaceAll('%', ''))!,
        note: nonEmpty(_note.text),
      );

  void _save() {
    setState(() => _tried = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    final app = AppScope.read(context);
    final g = _build();
    Navigator.of(context).pop(EntryResult.saved);
    unawaited(_original == null ? app.addGoal(g) : app.updateGoal(g));
  }

  Future<void> _delete() async {
    final g = _original!;
    final app = AppScope.read(context);
    if (!await confirmDelete(context, name: g.name)) return;
    if (!mounted) return;
    Navigator.of(context).pop(EntryResult.deleted);
    unawaited(app.deleteGoal(g.id));
  }

  @override
  Widget build(BuildContext context) {
    final o = _original;
    return EntryDialog(
      formKey: _form,
      validateLive: _tried,
      eyebrow: 'Goal',
      title: o == null ? 'Add a goal' : 'Edit "${o.name}"',
      subtitle: o == null
          ? 'Enter what it costs today. The Goals page reprices it for inflation to the '
              'target date.'
          : null,
      saveLabel: o == null ? 'Add goal' : 'Save changes',
      onSave: _save,
      onDelete: o == null ? null : _delete,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 84,
              child: EntryField(
                key: const ValueKey('goal-icon'),
                controller: _icon,
                label: 'Icon',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EntryField(
                key: const ValueKey('goal-name'),
                controller: _name,
                label: 'Name',
                hint: 'e.g. Hajj for two',
                validator: (v) => validateName(v, 'goal'),
              ),
            ),
          ],
        ),
        FieldPair(
          first: EntryField(
            key: const ValueKey('goal-target'),
            controller: _target,
            label: 'Costs today, PKR',
            number: true,
            validator: (v) => validateAmount(v, positive: true),
          ),
          second: EntryField(
            key: const ValueKey('goal-saved'),
            controller: _saved,
            label: 'Saved so far, PKR (optional)',
            number: true,
            validator: (v) => validateAmount(v, required: false),
          ),
        ),
        FieldPair(
          first: DateField(
            key: const ValueKey('goal-date'),
            controller: _date,
            label: 'Target date',
          ),
          second: EntryField(
            key: const ValueKey('goal-monthly'),
            controller: _monthly,
            label: 'Setting aside monthly, PKR (optional)',
            number: true,
            validator: (v) => validateAmount(v, required: false),
          ),
        ),
        EntryField(
          key: const ValueKey('goal-inflation'),
          controller: _inflation,
          label: 'Inflation assumption, % a year',
          help: 'How fast the cost of this goal rises. 0 keeps it in today\'s rupees.',
          number: true,
          validator: (v) => validatePercent(v, allowNegative: true),
        ),
        EntryField(
          key: const ValueKey('goal-note'),
          controller: _note,
          label: 'Note (optional)',
          maxLines: 2,
        ),
      ],
    );
  }
}
