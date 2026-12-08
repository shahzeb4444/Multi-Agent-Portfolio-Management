import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// The menu switch: which models run the debate agents (Local, Claude or
/// Codex; D15). In the side menu (and the phone drawer) it is a three-way
/// segmented control; on the collapsed rail it is one button with a menu.
class ModelBackendSwitch extends StatelessWidget {
  const ModelBackendSwitch({super.key, required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final current = app.modelBackend;

    if (!expanded) {
      return Tooltip(
        message: 'AI models: ${current.label}',
        child: PopupMenuButton<ModelBackend>(
          key: const Key('model-backend-menu'),
          initialValue: current,
          onSelected: app.setModelBackend,
          itemBuilder: (_) => [
            for (final b in ModelBackend.values)
              CheckedPopupMenuItem(value: b, checked: b == current, child: Text(b.label)),
          ],
          child: SizedBox(
            height: 40,
            child: Center(child: Icon(Icons.memory_rounded, size: 18, color: c.inkMuted)),
          ),
        ),
      );
    }

    return Column(
      key: const Key('model-backend-switch'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('AI MODELS', style: AppType.eyebrow(c.inkFaint, size: 10)),
        const SizedBox(height: 6),
        Segmented<ModelBackend>(
          value: current,
          options: ModelBackend.values,
          dense: true,
          expand: true,
          labels: (b) => b.label,
          tooltips: (b) => b.description,
          onChanged: app.setModelBackend,
        ),
        if (app.modelBackendError != null) ...[
          const SizedBox(height: 6),
          Text(app.modelBackendError!, style: AppType.body(c.negative, size: 10.5, height: 1.4)),
        ],
        if (current == ModelBackend.codex) ...[
          const SizedBox(height: 10),
          Text('CODEX EFFORT', style: AppType.eyebrow(c.inkFaint, size: 10)),
          const SizedBox(height: 6),
          const ReasoningEffortControl(),
        ],
      ],
    );
  }
}

/// Codex's reasoning effort: Default, Low, Medium or High. Lower is faster
/// and cheaper; the choice is sent with each debate and lookup and shows in
/// the run details.
class ReasoningEffortControl extends StatelessWidget {
  const ReasoningEffortControl({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return KeyedSubtree(
      key: const Key('reasoning-effort'),
      child: Segmented<ReasoningEffort>(
        value: app.reasoningEffort,
        options: ReasoningEffort.values,
        dense: true,
        expand: true,
        labels: (e) => e.label,
        tooltips: (e) => e.description,
        onChanged: app.setReasoningEffort,
      ),
    );
  }
}

/// Settings: the same choice with what each option means and, when the
/// debate service is reachable, whether it has that backend set up.
class ModelBackendPanel extends StatefulWidget {
  const ModelBackendPanel({super.key});

  @override
  State<ModelBackendPanel> createState() => _ModelBackendPanelState();
}

class _ModelBackendPanelState extends State<ModelBackendPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = AppScope.read(context);
      if (app.hasLiveAgents && app.backendsState == LookupState.idle) app.checkBackends();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(title: 'AI models for debates', eyebrow: 'Agents', size: 19),
          const SizedBox(height: 6),
          Text(
            'The bull, the bear, the judge and the faithfulness checks all run on the models you pick here. '
            'Claude and Codex run through the Claude Code and Codex logins on the machine that runs the debate service.',
            style: AppType.body(c.inkMuted, size: 12, height: 1.5),
          ),
          const SizedBox(height: Insets.md),
          for (final b in ModelBackend.values) _option(context, b),
          if (app.modelBackendError != null) ...[
            const SizedBox(height: 6),
            Text(app.modelBackendError!, style: AppType.body(c.negative, size: 11.5, height: 1.4)),
          ],
          if (app.modelBackend == ModelBackend.codex) ...[
            const SizedBox(height: Insets.sm),
            Text('Codex reasoning effort', style: AppType.body(c.ink, size: 13, weight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
              'How long Codex thinks before each answer. Lower is faster and cheaper; check the answers and the faithfulness scores before you rely on a low setting. Kept for this session only.',
              style: AppType.body(c.inkFaint, size: 11, height: 1.45),
            ),
            const SizedBox(height: 6),
            const ReasoningEffortControl(),
          ],
          const SizedBox(height: Insets.sm),
          if (!app.hasLiveAgents)
            Text('Demo mode: no debate service is connected, so nothing is sent. Your choice is still kept.',
                style: AppType.body(c.inkFaint, size: 11, height: 1.45))
          else
            Row(
              children: [
                Expanded(child: Text(_statusLine(app), style: AppType.body(c.inkFaint, size: 11, height: 1.45))),
                AppButton(
                  label: 'Check again',
                  dense: true,
                  tone: ButtonTone.ghost,
                  icon: Icons.refresh_rounded,
                  onPressed: app.backendsState == LookupState.loading ? null : app.checkBackends,
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _statusLine(AppState app) => switch (app.backendsState) {
        LookupState.loading => 'Asking the debate service which backends are set up...',
        LookupState.error => 'Could not ask the debate service: ${app.backendsError?.title ?? 'no answer'}.',
        LookupState.ready => 'Checked with the debate service. A CLI login is only tested by the first debate.',
        LookupState.idle => '',
      };

  Widget _option(BuildContext context, ModelBackend b) {
    final c = context.palette;
    final app = context.app;
    final selected = app.modelBackend == b;
    final status = app.statusOf(b);
    final String? note = status == null
        ? null
        : status.configured
            ? 'Set up: ${status.provider}${status.model.isEmpty ? ' (default model)' : ', ${status.model}'}'
            : 'Not set up: ${status.problem}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: Key('model-backend-${b.id}'),
        borderRadius: BorderRadius.circular(Corners.md),
        onTap: () => app.setModelBackend(b),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? c.jadeSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(color: selected ? c.jade : c.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  size: 18, color: selected ? c.jade : c.inkMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.label, style: AppType.body(c.ink, size: 13, weight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(b.description, style: AppType.body(c.inkFaint, size: 11, height: 1.45)),
                    if (note != null) ...[
                      const SizedBox(height: 4),
                      Text(note,
                          style: AppType.body(status!.configured ? c.inkMuted : c.caution, size: 11, height: 1.4)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
