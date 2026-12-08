import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/holding_form.dart';
import '../widgets/nav_bar.dart';

/// ---------------------------------------------------------------------------
/// The inbox.
///
/// This is the page the rest of the product is built around. Pakistan has no
/// Plaid and no open-banking mandate, so there is no API that will hand us a
/// user's accounts. What every Pakistani financial event *does* leave is a
/// message: a bank SMS, an AMC email, a broker's contract note.
///
/// The design position: parse those, but never post them silently. Every entry
/// arrives as a proposal that shows the message it came from, the exact
/// substring each field was read from, and how confident the parser is. The
/// user confirms. That is what makes an inferred portfolio trustworthy rather
/// than merely convenient.
/// ---------------------------------------------------------------------------

enum _Filter { needsYou, all, sms, email, done }

class InboxPage extends StatefulWidget {
  const InboxPage({super.key, required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  int _tabIndex = 0;
  _Filter _filter = _Filter.needsYou;
  String? _selectedId;

  List<Signal> _visible(AppState app) {
    final all = [...app.signals]..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return switch (_filter) {
      _Filter.needsYou => all
          .where((s) =>
              s.status == SignalStatus.pending || s.status == SignalStatus.needsInput)
          .toList(),
      _Filter.all => all,
      _Filter.sms => all.where((s) => s.channel == SignalChannel.sms).toList(),
      _Filter.email => all.where((s) => s.channel == SignalChannel.email).toList(),
      _Filter.done => all
          .where((s) =>
              s.status == SignalStatus.confirmed ||
              s.status == SignalStatus.ignored ||
              s.status == SignalStatus.miscellaneous)
          .toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    // The detected messages are demo data (D2). On a real account they would
    // act on holdings the user never had, so the page says what is coming.
    if (!app.isDemoMode) return _ComingLater(onNavigate: widget.onNavigate);

    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    final list = _visible(app);

    // Keep a sane selection as the list changes underneath us.
    final selected = list.isEmpty
        ? null
        : (list.firstWhere((s) => s.id == _selectedId, orElse: () => list.first));

    final header = _Header(
      filter: _filter,
      onFilter: (f) => setState(() => _filter = f),
      counts: {
        _Filter.needsYou: app.pendingCount,
        _Filter.all: app.signals.length,
        _Filter.sms: app.signals.where((s) => s.channel == SignalChannel.sms).length,
        _Filter.email: app.signals.where((s) => s.channel == SignalChannel.email).length,
        _Filter.done: app.signals
            .where((s) =>
                s.status == SignalStatus.confirmed ||
                s.status == SignalStatus.ignored ||
                s.status == SignalStatus.miscellaneous)
            .length,
      },
      onNavigate: widget.onNavigate,
    );

    final tabBar = EditorialSubTabBar(
      tabs: const ['Messages', 'Alerts'],
      selectedIndex: _tabIndex,
      onChanged: (i) => setState(() => _tabIndex = i),
    );

    if (_tabIndex == 1) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          Insets.page(context).left,
          Insets.lg,
          Insets.page(context).right,
          Insets.xxl,
        ),
        children: [
          tabBar,
          const SizedBox(height: Insets.md),
          _AlertsTab(onNavigate: widget.onNavigate),
        ],
      );
    }

    if (!wide) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          Insets.page(context).left,
          Insets.lg,
          Insets.page(context).right,
          Insets.xxl,
        ),
        children: [
          tabBar,
          const SizedBox(height: Insets.md),
          header,
          const SizedBox(height: Insets.md),
          if (list.isEmpty)
            _emptyState(context)
          else
            for (final s in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SignalRow(
                  signal: s,
                  selected: false,
                  onTap: () => _openSheet(context, s),
                ),
              ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tabBar,
          const SizedBox(height: Insets.md),
          header,
          const SizedBox(height: Insets.md),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 372,
                  child: list.isEmpty
                      ? Panel(child: _emptyState(context))
                      : ListView.separated(
                          padding: const EdgeInsets.only(right: 4, bottom: 24),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 9),
                          itemBuilder: (context, i) => _SignalRow(
                            signal: list[i],
                            selected: list[i].id == selected?.id,
                            onTap: () => setState(() => _selectedId = list[i].id),
                          ),
                        ),
                ),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: selected == null
                      ? Panel(
                          child: EmptyState(
                            icon: Icons.inbox_outlined,
                            title: 'Nothing selected',
                            body: 'Pick a message on the left to see what we read out of it.',
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: _SignalDetail(
                            key: ValueKey(selected.id),
                            signal: selected,
                            onNavigate: widget.onNavigate,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) => EmptyState(
        icon: Icons.done_all_rounded,
        title: 'Nothing waiting',
        body: _filter == _Filter.needsYou
            ? 'Every message has been reviewed. New bank and broker alerts land here '
                'automatically as they arrive.'
            : 'No messages match this filter.',
        action: _filter == _Filter.needsYou
            ? AppButton(
                label: 'Show everything',
                tone: ButtonTone.secondary,
                dense: true,
                onPressed: () => setState(() => _filter = _Filter.all),
              )
            : null,
      );

  void _openSheet(BuildContext context, Signal s) {
    final c = context.palette;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.canvas,
      barrierColor: c.overlay,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.xl)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        maxChildSize: 0.96,
        builder: (context, controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              _SignalDetail(signal: s, onNavigate: widget.onNavigate, inSheet: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Inbox on a real account: no detected messages, and the way to add
/// things by hand instead.
class _ComingLater extends StatelessWidget {
  const _ComingLater({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('inbox-coming-later'),
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Panel(
              child: AutoCaptureComingLater(
                action: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    AppButton(
                      key: const ValueKey('inbox-add-holding'),
                      label: 'Add a holding',
                      tone: ButtonTone.primary,
                      icon: Icons.add_rounded,
                      onPressed: () => showHoldingForm(context),
                    ),
                    AppButton(
                      label: 'Open portfolio',
                      icon: Icons.north_east_rounded,
                      onPressed: () => onNavigate(Destination.portfolio),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({
    required this.filter,
    required this.onFilter,
    required this.counts,
    required this.onNavigate,
  });

  final _Filter filter;
  final ValueChanged<_Filter> onFilter;
  final Map<_Filter, int> counts;
  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final connected = demoSources.where((s) => s.connected).length;
    final compact = Breakpoints.isCompact(context);

    return Panel(
      padding: const EdgeInsets.all(Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeaderBar(
            compact: compact,
            controls: Wrap(
              spacing: Insets.md,
              runSpacing: Insets.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _CaptureModeControl(app: app, compact: compact),
                Tag(
                  compact ? '$connected sources' : '$connected sources connected',
                  icon: Icons.hub_outlined,
                  color: c.lapis,
                  tooltip: demoSources
                      .where((s) => s.connected)
                      .map((s) => s.name)
                      .join(' · '),
                ),
                Tag(
                  'Parsing on device',
                  icon: Icons.lock_outline_rounded,
                  color: c.positive,
                  tooltip: 'SMS never leaves your phone. Only the fields you confirm are '
                      'written to your portfolio, and the message body is not stored.',
                ),
              ],
            ),
            actions: Wrap(
              spacing: Insets.sm,
              runSpacing: Insets.sm,
              alignment: WrapAlignment.end,
              children: [
                AppButton(
                  label: 'Add manually',
                  tone: ButtonTone.secondary,
                  dense: true,
                  icon: Icons.add_rounded,
                  onPressed: () => _manualEntryDialog(context),
                ),
                AppButton(
                  label: compact ? 'Confirm 90%+' : 'Confirm all above 90%',
                  tone: ButtonTone.primary,
                  dense: true,
                  icon: Icons.done_all_rounded,
                  onPressed: app.pendingCount == 0 ? null : app.confirmAllHighConfidence,
                ),
              ],
            ),
          ),
          const SizedBox(height: Insets.md),
          const Hairline(),
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _Filter.values)
                Pressable(
                  onTap: () => onFilter(f),
                  semanticLabel: '${_label(f)}, ${counts[f]} items',
                  child: AnimatedContainer(
                    duration: context.motion(Motion.quick),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: f == filter ? c.jadeSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(Corners.pill),
                      border: Border.all(color: f == filter ? c.jade.withValues(alpha: 0.4) : c.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _label(f),
                          style: AppType.body(
                            f == filter ? c.jade : c.inkMuted,
                            size: 12,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${counts[f] ?? 0}',
                          style: AppType.mono(
                            f == filter ? c.jade : c.inkFaint,
                            size: 11,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _label(_Filter f) => switch (f) {
        _Filter.needsYou => 'Needs you',
        _Filter.all => 'Everything',
        _Filter.sms => 'SMS',
        _Filter.email => 'Email',
        _Filter.done => 'Handled',
      };
}

/// Controls and actions sit side by side when there is room and stack when
/// there is not. A phone cannot carry a segmented control and two buttons on
/// one line without one of them being squeezed to nothing.
class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.compact,
    required this.controls,
    required this.actions,
  });

  final bool compact;
  final Widget controls;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          controls,
          const SizedBox(height: Insets.md),
          Align(alignment: Alignment.centerLeft, child: actions),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: controls),
        const SizedBox(width: Insets.md),
        actions,
      ],
    );
  }
}

/// Manual entry is the *base* option, not a fallback. A user who never grants
/// SMS access must be able to run their whole financial life in this app.
void _manualEntryDialog(BuildContext context) {
  final c = context.palette;
  showDialog<void>(
    context: context,
    barrierColor: c.overlay,
    builder: (dialogContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Material(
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading(
                  title: 'Add something manually',
                  eyebrow: 'Manual entry',
                  subtitle: 'Auto-capture is a convenience. This is the guarantee: '
                      'anything that leaves no digital trace still belongs in your portfolio.',
                  size: 19,
                ),
                const SizedBox(height: Insets.lg),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ac in AssetClass.values)
                      Tag(ac.label, color: c.assetColor(ac.key), tooltip: ac.blurb),
                  ],
                ),
                const SizedBox(height: Insets.lg),
                const Callout(
                  tone: CalloutTone.info,
                  title: 'What usually needs this',
                  text: 'Gold in a home safe. A committee your cousin organises on WhatsApp. '
                      'Rent paid in cash. A plot file with a transfer still pending. Inherited '
                      'land with no registry entry. None of these produce a message, and all of '
                      'them are real money.',
                ),
                const SizedBox(height: Insets.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppButton(
                      label: 'Close',
                      tone: ButtonTone.ghost,
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                    const SizedBox(width: 10),
                    AppButton(
                      label: 'Start entry',
                      tone: ButtonTone.primary,
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        ScaffoldMessenger.of(context)
                          ..clearSnackBars()
                          ..showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              width: 460,
                              backgroundColor: c.surfaceRaised,
                              content: Text(
                                'Manual entry form is stubbed in this proof of concept.',
                                style: AppType.body(c.ink, size: 13),
                              ),
                            ),
                          );
                      },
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
}

class _CaptureModeControl extends StatelessWidget {
  const _CaptureModeControl({required this.app, this.compact = false});

  final AppState app;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Segmented<CaptureMode>(
      value: app.captureMode,
      options: CaptureMode.values,
      dense: true,
      labels: (m) => switch (m) {
        CaptureMode.manual => compact ? 'Manual' : 'Manual only',
        CaptureMode.review => compact ? 'Review' : 'Review each',
        CaptureMode.trusted => compact ? 'Auto' : 'Auto-confirm trusted',
      },
      icons: (m) => switch (m) {
        CaptureMode.manual => Icons.edit_outlined,
        CaptureMode.review => Icons.rule_rounded,
        CaptureMode.trusted => Icons.verified_outlined,
      },
      tooltips: (m) => m.blurb,
      onChanged: app.setCaptureMode,
    );
  }
}

// ---------------------------------------------------------------------------

class _SignalRow extends StatelessWidget {
  const _SignalRow({required this.signal, required this.selected, required this.onTap});

  final Signal signal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final s = signal;
    final handled = s.status == SignalStatus.confirmed ||
        s.status == SignalStatus.ignored ||
        s.status == SignalStatus.miscellaneous;

    return Opacity(
      opacity: handled ? 0.6 : 1,
      child: HoverCard(
        onTap: onTap,
        accent: selected ? c.jade : null,
        padding: const EdgeInsets.fromLTRB(15, 13, 14, 13),
        semanticLabel: '${s.title}. ${s.channel.label} from ${s.sender}. '
            '${(s.confidence * 100).toStringAsFixed(0)} percent confidence.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_channelIcon(s.channel), size: 13, color: c.inkFaint),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    s.sender,
                    style: AppType.body(c.inkFaint, size: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(Dates.relative(s.receivedAt), style: AppType.body(c.inkFaint, size: 11)),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              s.title,
              style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600, height: 1.35),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _StatusChip(signal: s),
                const Spacer(),
                ConfidenceMeter(value: s.confidence, width: 44, compact: true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static IconData _channelIcon(SignalChannel ch) => switch (ch) {
        SignalChannel.sms => Icons.sms_outlined,
        SignalChannel.email => Icons.alternate_email_rounded,
        SignalChannel.push => Icons.notifications_none_rounded,
        SignalChannel.manual => Icons.edit_outlined,
      };
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.signal});

  final Signal signal;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return switch (signal.status) {
      SignalStatus.confirmed =>
        Tag('Added', color: c.positive, icon: Icons.check_rounded, dense: true),
      SignalStatus.ignored =>
        Tag('Dismissed', color: c.inkFaint, icon: Icons.close_rounded, dense: true),
      SignalStatus.miscellaneous =>
        Tag('Miscellaneous', color: c.inkMuted, icon: Icons.folder_outlined, dense: true),
      SignalStatus.needsInput =>
        Tag('Needs a decision', color: c.caution, icon: Icons.help_outline_rounded, dense: true),
      SignalStatus.pending => Tag(
          signal.kind.label,
          color: signal.targetAssetClass == null
              ? c.inkMuted
              : c.assetColor(signal.targetAssetClass!.key),
          dense: true,
          tooltip: signal.kind.blurb,
        ),
    };
  }
}

// ---------------------------------------------------------------------------

class _SignalDetail extends StatelessWidget {
  const _SignalDetail({
    super.key,
    required this.signal,
    required this.onNavigate,
    this.inSheet = false,
  });

  final Signal signal;
  final NavigateTo onNavigate;
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final s = signal;
    final compactNums = context.prefs.compactNumbers;
    final showWorking = app.explanationMode == ExplanationMode.reasoning;
    final handled = s.status == SignalStatus.confirmed ||
        s.status == SignalStatus.ignored ||
        s.status == SignalStatus.miscellaneous;

    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- header ---------------------------------------------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(_SignalRow._channelIcon(s.channel), size: 13, color: c.inkFaint),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            '${s.channel.label} · ${s.sender}',
                            style: AppType.body(c.inkFaint, size: 11.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(Dates.stamp(s.receivedAt), style: AppType.body(c.inkFaint, size: 11.5)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(s.title, style: AppType.title(c.ink, size: 21)),
                  ],
                ),
              ),
              const SizedBox(width: Insets.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Money.pkr(s.amount, compactStyle: compactNums),
                    style: AppType.number(c.ink, size: 19),
                  ),
                  const SizedBox(height: 8),
                  _StatusChip(signal: s),
                ],
              ),
            ],
          ),
          const SizedBox(height: Insets.md),
          Row(
            children: [
              ConfidenceMeter(value: s.confidence, width: 110),
              const SizedBox(width: 14),
              if (s.targetAssetClass != null)
                Tag(
                  s.targetAssetClass!.label,
                  color: c.assetColor(s.targetAssetClass!.key),
                  dense: true,
                ),
            ],
          ),

          const SizedBox(height: Insets.lg),
          const Hairline(),
          const SizedBox(height: Insets.lg),

          // --- what we read it from -------------------------------------
          Row(
            children: [
              const Eyebrow('The message we read'),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Highlighted text is exactly what each field below was taken from. '
                    'If a value looks wrong, the source is right here to check it against.',
                child: Icon(Icons.info_outline_rounded, size: 12, color: c.inkFaint),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RawTextBlock(
            text: s.rawText,
            highlights: s.fields.map((f) => f.evidence).toList(),
          ),

          const SizedBox(height: Insets.lg),

          // --- extracted fields ------------------------------------------
          const Eyebrow('What we took out of it'),
          const SizedBox(height: 6),
          for (final f in s.fields) _FieldRow(field: f),

          const SizedBox(height: Insets.lg),

          // --- the proposal ----------------------------------------------
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: c.jadeSoft,
              borderRadius: BorderRadius.circular(Corners.md),
              border: Border.all(color: c.jade.withValues(alpha: 0.28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.arrow_forward_rounded, size: 14, color: c.jade),
                    const SizedBox(width: 8),
                    Text(
                      handled ? 'What this did' : 'If you confirm',
                      style: AppType.body(c.jade, size: 11.5, weight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(s.proposal, style: AppType.body(c.ink, size: 13, height: 1.55)),
              ],
            ),
          ),

          if (s.warning != null) ...[
            const SizedBox(height: 12),
            Callout(tone: CalloutTone.warn, title: 'Before you confirm', text: s.warning!),
          ],
          if (s.taxNote != null) ...[
            const SizedBox(height: 12),
            Callout(tone: CalloutTone.info, title: 'Tax & zakat', text: s.taxNote!),
          ],

          // --- the machinery, on request ---------------------------------
          if (showWorking && s.ruleTrace.isNotEmpty) ...[
            const SizedBox(height: Insets.lg),
            _RuleTrace(trace: s.ruleTrace, confidence: s.confidence),
          ],

          const SizedBox(height: Insets.lg),
          const Hairline(),
          const SizedBox(height: Insets.md),

          // --- actions ----------------------------------------------------
          if (handled)
            Row(
              children: [
                Icon(
                  switch (s.status) {
                    SignalStatus.confirmed => Icons.check_circle_outline_rounded,
                    SignalStatus.miscellaneous => Icons.folder_outlined,
                    _ => Icons.remove_circle_outline_rounded,
                  },
                  size: 15,
                  color: s.status == SignalStatus.confirmed ? c.positive : c.inkFaint,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    switch (s.status) {
                      SignalStatus.confirmed => 'Added to your portfolio. Your net worth has moved.',
                      SignalStatus.miscellaneous =>
                        'Filed under Miscellaneous. Nothing was written to your portfolio.',
                      _ => 'Dismissed. Nothing was written to your portfolio.',
                    },
                    style: AppType.body(c.inkMuted, size: 12.5),
                  ),
                ),
                AppButton(
                  label: 'Undo',
                  tone: ButtonTone.ghost,
                  dense: true,
                  icon: Icons.undo_rounded,
                  onPressed: () => app.resetSignal(s.id),
                ),
              ],
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                AppButton(
                  label: s.kind == SignalKind.expense ? 'Log as expense only' : 'Confirm and add',
                  tone: s.kind == SignalKind.expense ? ButtonTone.secondary : ButtonTone.primary,
                  icon: Icons.check_rounded,
                  onPressed: () {
                    app.confirmSignal(s.id);
                    if (inSheet) Navigator.of(context).maybePop();
                  },
                ),
                AppButton(
                  label: 'Edit before adding',
                  tone: ButtonTone.secondary,
                  icon: Icons.tune_rounded,
                  onPressed: () => _editStub(context),
                ),
                AppButton(
                  label: 'Not mine',
                  tone: ButtonTone.ghost,
                  icon: Icons.close_rounded,
                  onPressed: () {
                    app.ignoreSignal(s.id);
                    if (inSheet) Navigator.of(context).maybePop();
                  },
                ),
              ],
            ),

          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, size: 12, color: c.inkFaint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'The message body is parsed on your device and is not uploaded. Only the '
                  'fields you confirm are stored, and you can delete any source at any time.',
                  style: AppType.body(c.inkFaint, size: 11, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _editStub(BuildContext context) {
    final c = context.palette;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 520,
          backgroundColor: c.surfaceRaised,
          content: Text(
            'Field editing is stubbed here — in the product every parsed value is '
            'editable before it is committed.',
            style: AppType.body(c.ink, size: 13),
          ),
        ),
      );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.field});

  final ParsedField field;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final low = field.confidence < 0.8;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 118,
            child: Text(field.label, style: AppType.body(c.inkMuted, size: 12)),
          ),
          Expanded(
            child: Text(
              field.value,
              style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 10),
          Tooltip(
            message: 'Read from: "${field.evidence}"',
            child: Icon(
              low ? Icons.help_outline_rounded : Icons.check_rounded,
              size: 13,
              color: low ? c.caution : c.positive,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(
              '${(field.confidence * 100).toStringAsFixed(0)}%',
              textAlign: TextAlign.right,
              style: AppType.mono(low ? c.caution : c.inkFaint, size: 11),
            ),
          ),
        ],
      ),
    );
  }
}

/// The ordered list of rules that produced this proposal.
///
/// This is the same commitment the agent layer makes, applied to the parser: if
/// the system tells you why, the "why" should be the actual mechanism and not a
/// pleasant summary written afterwards.
class _RuleTrace extends StatelessWidget {
  const _RuleTrace({required this.trace, required this.confidence});

  final List<String> trace;
  final double confidence;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_tree_outlined, size: 13, color: c.lapis),
              const SizedBox(width: 8),
              Text(
                'How the parser got here',
                style: AppType.body(c.ink, size: 12, weight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '${trace.length} steps',
                style: AppType.mono(c.inkFaint, size: 10.5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < trace.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Text(
                      '${i + 1}'.padLeft(2, '0'),
                      style: AppType.mono(c.inkFaint, size: 10.5),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      trace[i],
                      style: AppType.mono(c.inkMuted, size: 11.5, height: 1.55),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AlertsTab extends StatelessWidget {
  const _AlertsTab({required this.onNavigate});

  final NavigateTo onNavigate;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final stale = app.stale();
    final needsAttention = app.signals
        .where((s) => s.status == SignalStatus.needsInput || s.status == SignalStatus.pending)
        .toList();

    if (stale.isEmpty && needsAttention.isEmpty) {
      return Panel(
        padding: const EdgeInsets.all(Insets.lg),
        child: Text(
          'No active alerts. All valuations and captured entries are up to date.',
          style: AppType.body(c.inkMuted, size: 13.5),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (stale.isNotEmpty) ...[
          Text(
            'Stale valuations',
            style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final h in stale) ...[
            Panel(
              padding: const EdgeInsets.all(Insets.md),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 18, color: c.caution),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(h.name, style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600)),
                        Text(
                          'Valuation is ${h.stalenessDays(app.today)} days old',
                          style: AppType.body(c.inkMuted, size: 12.5),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => onNavigate(Destination.portfolio, classKey: h.assetClass.key),
                    child: const Text('Update'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: Insets.md),
        ],
        if (needsAttention.isNotEmpty) ...[
          Text(
            'Pending confirmations (${needsAttention.length})',
            style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final s in needsAttention) ...[
            Panel(
              padding: const EdgeInsets.all(Insets.md),
              child: Row(
                children: [
                  Icon(Icons.notifications_active_outlined, size: 18, color: c.jade),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.sender, style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w600)),
                        Text(
                          s.kind.label,
                          style: AppType.body(c.inkMuted, size: 12.5),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}
