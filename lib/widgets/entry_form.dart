import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// ---------------------------------------------------------------------------
/// The pieces every manual-entry form is built from: a dialog shell in the
/// style of the app's other dialogs, labelled fields with inline validation,
/// choice chips, switches, a date field and the delete confirmation.
///
/// Forms only build models and call `AppState`; nothing here saves anything.
/// Escape closes a dialog, Tab walks the fields, and every control carries a
/// semantics label.
/// ---------------------------------------------------------------------------

/// What a form dialog did, for callers that need to react (a detail page
/// closes itself when its item was deleted).
enum EntryResult { saved, deleted }

Future<EntryResult?> showEntryDialog(BuildContext context, WidgetBuilder builder) =>
    showDialog<EntryResult>(
      context: context,
      barrierColor: context.palette.overlay,
      builder: builder,
    );

/// A new local id for an item that has not been saved yet. The Supabase
/// repository inserts any item whose id is not a database uuid, and the
/// stored copy (with the real id) replaces it.
String newLocalId(String kind) => 'local-$kind-${DateTime.now().microsecondsSinceEpoch}';

/// Empty text becomes null, so optional columns stay null rather than ''.
String? nonEmpty(String s) => s.trim().isEmpty ? null : s.trim();

/// The dialog shell: heading, scrolling form, and Delete / Cancel / Save.
class EntryDialog extends StatelessWidget {
  const EntryDialog({
    super.key,
    required this.formKey,
    required this.eyebrow,
    required this.title,
    required this.children,
    required this.onSave,
    this.subtitle,
    this.validateLive = false,
    this.saveLabel = 'Save',
    this.onDelete,
  });

  final GlobalKey<FormState> formKey;
  final String eyebrow;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback onSave;

  /// Once a save has been tried, fields re-check as they are edited.
  final bool validateLive;
  final String saveLabel;

  /// Shown only when editing an existing item.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final pad = narrow ? Insets.md : Insets.lg;

    final save = AppButton(
      key: const ValueKey('entry-save'),
      label: saveLabel,
      tone: ButtonTone.primary,
      icon: Icons.check_rounded,
      onPressed: onSave,
    );
    final cancel = AppButton(
      key: const ValueKey('entry-cancel'),
      label: 'Cancel',
      tone: ButtonTone.ghost,
      onPressed: () => Navigator.of(context).pop(),
    );
    final delete = onDelete == null
        ? null
        : AppButton(
            key: const ValueKey('entry-delete'),
            label: 'Delete',
            tone: ButtonTone.danger,
            icon: Icons.delete_outline_rounded,
            onPressed: onDelete,
          );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: EdgeInsets.all(narrow ? 12 : 20),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(Corners.xl),
              border: Border.all(color: c.borderStrong),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, pad, pad * 0.6, Insets.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SectionHeading(
                          title: title,
                          eyebrow: eyebrow,
                          subtitle: subtitle,
                          size: 19,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close_rounded, size: 18, color: c.inkFaint),
                        tooltip: 'Close without saving',
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, Insets.sm, pad, pad),
                    child: Form(
                      key: formKey,
                      autovalidateMode: validateLive
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < children.length; i++) ...[
                            if (i > 0) const SizedBox(height: Insets.md),
                            children[i],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const Hairline(),
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, Insets.md, pad, pad * 0.8),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      if (box.maxWidth < 360) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            save,
                            const SizedBox(height: 8),
                            cancel,
                            if (delete != null) ...[const SizedBox(height: 8), delete],
                          ],
                        );
                      }
                      // Delete stays on the left; Cancel and Save wrap
                      // under each other rather than overflow.
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (delete != null) ...[delete, const SizedBox(width: 10)],
                          Expanded(
                            child: Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 10,
                              runSpacing: 8,
                              children: [cancel, save],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small heading that groups fields inside a form.
class FieldGroup extends StatelessWidget {
  const FieldGroup({super.key, required this.title, required this.children, this.note});

  final String title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Eyebrow(title),
        if (note != null) ...[
          const SizedBox(height: 5),
          Text(note!, style: AppType.body(c.inkFaint, size: 11.5, height: 1.4)),
        ],
        for (final child in children) ...[const SizedBox(height: Insets.sm), child],
      ],
    );
  }
}

/// Two fields side by side when the dialog is wide enough, stacked when not.
class FieldPair extends StatelessWidget {
  const FieldPair({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 400) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: Insets.sm), second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: Insets.sm),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}

/// A labelled text field in the app's input style, with its validation
/// message underneath. The label and field are one semantics node.
class EntryField extends StatelessWidget {
  const EntryField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.hint,
    this.help,
    this.number = false,
    this.maxLines = 1,
    this.suffix,
    this.prefixText,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;
  final String? hint;

  /// A line under the field saying what goes in it.
  final String? help;

  /// Numeric keyboard on phones.
  final bool number;
  final int maxLines;
  final Widget? suffix;
  final String? prefixText;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(Corners.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            validator: validator,
            readOnly: readOnly,
            maxLines: maxLines,
            minLines: 1,
            keyboardType: number
                ? const TextInputType.numberWithOptions(decimal: true, signed: true)
                : (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
            textInputAction: maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
            style: number ? AppType.mono(c.ink, size: 13.5) : AppType.body(c.ink, size: 14),
            cursorColor: c.jade,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: readOnly ? c.surface : c.surfaceSunken,
              hintText: hint,
              hintStyle: AppType.body(c.inkFaint, size: 13),
              helperText: help,
              helperMaxLines: 3,
              helperStyle: AppType.body(c.inkFaint, size: 11.5, height: 1.3),
              prefixText: prefixText,
              prefixStyle: AppType.mono(c.inkFaint, size: 13),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              suffixIcon: suffix,
              errorStyle: AppType.body(c.negative, size: 11.5, height: 1.3),
              errorMaxLines: 3,
              border: border(c.border),
              enabledBorder: border(c.border),
              disabledBorder: border(c.hairline),
              focusedBorder: border(c.jade, 2),
              errorBorder: border(c.negative),
              focusedErrorBorder: border(c.negative, 2),
            ),
          ),
        ],
      ),
    );
  }
}

/// A date typed as YYYY-MM-DD, with a calendar button for picking one.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.controller, required this.label, this.help});

  final TextEditingController controller;
  final String label;
  final String? help;

  Future<void> _pick(BuildContext context) async {
    // The app's "today": the demo date in demo mode, the real one otherwise.
    final now = AppScope.read(context).today;
    final first = DateTime(1970), last = DateTime(2100, 12, 31);
    var initial = parseDay(controller.text) ?? DateTime(now.year, now.month, now.day);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: label,
    );
    if (picked != null) controller.text = formatDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return EntryField(
      controller: controller,
      label: label,
      hint: 'YYYY-MM-DD',
      help: help,
      validator: validateDay,
      suffix: IconButton(
        tooltip: 'Pick $label from a calendar',
        icon: Icon(Icons.calendar_month_outlined, size: 17, color: c.inkFaint),
        onPressed: () => _pick(context),
      ),
    );
  }
}

/// One choice out of a few, as a wrap of chips (an asset class, a liquidity
/// level). Wraps rather than shrinking, so it stays legible on a phone.
class ChoiceChips<T extends Enum> extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.label,
    required this.keyPrefix,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
    this.tooltipOf,
    this.tintOf,
    this.note,
  });

  final String label;

  /// Each chip is keyed `$keyPrefix-${option.name}`.
  final String keyPrefix;
  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final String Function(T)? tooltipOf;
  final Color Function(T)? tintOf;
  final ValueChanged<T> onChanged;

  /// A line under the chips, usually what the chosen option means.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600)),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final o in options) _chip(context, c, o),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 6),
          Text(note!, style: AppType.body(c.inkFaint, size: 11.5, height: 1.4)),
        ],
      ],
    );
  }

  Widget _chip(BuildContext context, AppPalette c, T o) {
    final selected = o == value;
    final tint = tintOf?.call(o) ?? c.jade;
    Widget chip = AnimatedContainer(
      duration: context.motion(Motion.quick),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? tint.withValues(alpha: c.isDark ? 0.16 : 0.10) : c.surface,
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(color: selected ? tint.withValues(alpha: 0.6) : c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            Icon(Icons.check_rounded, size: 13, color: tint),
            const SizedBox(width: 5),
          ],
          // A long label wraps inside its chip on a narrow phone.
          Flexible(
            child: Text(
              labelOf(o),
              style:
                  AppType.body(selected ? c.ink : c.inkMuted, size: 12, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    final tip = tooltipOf?.call(o);
    if (tip != null) chip = Tooltip(message: tip, child: chip);
    return Semantics(
      key: ValueKey('$keyPrefix-${o.name}'),
      inMutuallyExclusiveGroup: true,
      selected: selected,
      child: Pressable(
        semanticLabel: '$label: ${labelOf(o)}',
        onTap: () => onChanged(o),
        child: chip,
      ),
    );
  }
}

/// A yes/no setting with a label and an optional explanation.
class SwitchField extends StatelessWidget {
  const SwitchField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.help,
  });

  final String label;
  final String? help;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(
            // The label toggles too, not only the small switch. The switch
            // itself is the keyboard stop.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(!value),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600)),
                  if (help != null) ...[
                    const SizedBox(height: 3),
                    Text(help!, style: AppType.body(c.inkFaint, size: 11.5, height: 1.4)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: Insets.sm),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: c.jade,
          ),
        ],
      ),
    );
  }
}

/// Asks before deleting. Resolves true only when the user confirmed.
Future<bool> confirmDelete(BuildContext context, {required String name, String? consequence}) async {
  final c = context.palette;
  final ok = await showDialog<bool>(
    context: context,
    barrierColor: c.overlay,
    builder: (dialogContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Material(
          key: const ValueKey('confirm-delete'),
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(Insets.lg),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(Corners.xl),
              border: Border.all(color: c.borderStrong),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeading(
                  title: 'Delete "$name"?',
                  eyebrow: 'Delete',
                  subtitle: consequence ??
                      'It is removed from your portfolio and every total that uses it. The '
                          'deletion is recorded in your activity log.',
                  size: 18,
                ),
                const SizedBox(height: Insets.lg),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    AppButton(
                      key: const ValueKey('confirm-delete-cancel'),
                      label: 'Keep it',
                      tone: ButtonTone.ghost,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                    ),
                    AppButton(
                      key: const ValueKey('confirm-delete-yes'),
                      label: 'Delete',
                      tone: ButtonTone.danger,
                      icon: Icons.delete_outline_rounded,
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return ok ?? false;
}
