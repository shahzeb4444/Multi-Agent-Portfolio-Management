import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// The pipeline, drawn as four stages left to right.
///
/// This is not decoration: it is the object the faithfulness harness operates
/// on. Being able to point at "the bear's second turn" and delete it only makes
/// sense if the user can see that the transcript has that shape.
class AgentPipeline extends StatelessWidget {
  const AgentPipeline({
    super.key,
    required this.session,
    this.highlightRole,
    this.mutedRoles = const {},
    this.onSelectRole,
  });

  final DebateSession session;
  final AgentRole? highlightRole;

  /// Roles struck out by the currently applied perturbation.
  final Set<AgentRole> mutedRoles;
  final ValueChanged<AgentRole>? onSelectRole;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final stages = <DebateStage, List<AgentRole>>{};
    for (final t in session.turns) {
      stages.putIfAbsent(t.stage, () => []);
      if (!stages[t.stage]!.contains(t.role)) stages[t.stage]!.add(t.role);
    }

    final entries = DebateStage.values
        .where((s) => stages.containsKey(s))
        .map((s) => (stage: s, roles: stages[s]!))
        .toList();

    return LayoutBuilder(
      builder: (context, box) {
        final vertical = box.maxWidth < 720;
        final children = <Widget>[];
        for (var i = 0; i < entries.length; i++) {
          if (i > 0) children.add(_Connector(vertical: vertical));
          children.add(
            vertical
                ? _StageBlock(
                    stage: entries[i].stage,
                    roles: entries[i].roles,
                    highlightRole: highlightRole,
                    mutedRoles: mutedRoles,
                    onSelectRole: onSelectRole,
                  )
                : Expanded(
                    child: _StageBlock(
                      stage: entries[i].stage,
                      roles: entries[i].roles,
                      highlightRole: highlightRole,
                      mutedRoles: mutedRoles,
                      onSelectRole: onSelectRole,
                    ),
                  ),
          );
        }

        final flow = vertical
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);

        return Container(
          padding: const EdgeInsets.all(Insets.md),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: BorderRadius.circular(Corners.lg),
            border: Border.all(color: c.hairline),
          ),
          child: flow,
        );
      },
    );
  }
}

class _StageBlock extends StatelessWidget {
  const _StageBlock({
    required this.stage,
    required this.roles,
    required this.highlightRole,
    required this.mutedRoles,
    this.onSelectRole,
  });

  final DebateStage stage;
  final List<AgentRole> roles;
  final AgentRole? highlightRole;
  final Set<AgentRole> mutedRoles;
  final ValueChanged<AgentRole>? onSelectRole;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(_stageLabel(stage), color: c.inkFaint),
        const SizedBox(height: 10),
        for (final r in roles)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _AgentChip(
              role: r,
              highlighted: r == highlightRole,
              muted: mutedRoles.contains(r),
              onTap: onSelectRole == null ? null : () => onSelectRole!(r),
            ),
          ),
      ],
    );
  }

  static String _stageLabel(DebateStage s) => switch (s) {
        DebateStage.analysis => '1 · Analysis',
        DebateStage.debate => '2 · Debate',
        DebateStage.proposal => '3 · Proposal',
        DebateStage.decision => '4 · Decision',
      };
}

class _AgentChip extends StatelessWidget {
  const _AgentChip({
    required this.role,
    required this.highlighted,
    required this.muted,
    this.onTap,
  });

  final AgentRole role;
  final bool highlighted;
  final bool muted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = agentTint(c, role);

    final chip = AnimatedContainer(
      duration: context.motion(Motion.quick),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlighted ? tint.withValues(alpha: c.isDark ? 0.16 : 0.1) : c.surface,
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(
          color: highlighted ? tint.withValues(alpha: 0.55) : c.border,
        ),
      ),
      child: Row(
        children: [
          Icon(agentIcon(role), size: 13, color: muted ? c.inkFaint : tint),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _shortLabel(role),
              style: AppType.body(
                muted ? c.inkFaint : c.ink,
                size: 11.5,
                weight: FontWeight.w600,
                height: 1.2,
              ).copyWith(
                decoration: muted ? TextDecoration.lineThrough : null,
                decorationColor: c.negative,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    final wrapped = Tooltip(
      message: muted
          ? '${role.label} — removed by the current intervention'
          : '${role.label}\n${role.blurb}',
      child: chip,
    );

    return onTap == null
        ? wrapped
        : Pressable(onTap: onTap!, semanticLabel: role.label, child: wrapped);
  }

  static String _shortLabel(AgentRole r) => switch (r) {
        AgentRole.fundamental => 'Fundamental',
        AgentRole.technical => 'Technical',
        AgentRole.sentiment => 'Sentiment',
        AgentRole.macro => 'Macro',
        AgentRole.shariah => 'Shariah',
        AgentRole.tax => 'Tax & Zakat',
        AgentRole.bull => 'Bull',
        AgentRole.bear => 'Bear',
        AgentRole.trader => 'Trader',
        AgentRole.risk => 'Risk Manager',
      };
}

class _Connector extends StatelessWidget {
  const _Connector({required this.vertical});

  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    if (vertical) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Icon(Icons.arrow_downward_rounded, size: 15, color: c.inkFaint),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 26, 10, 0),
      child: Icon(Icons.arrow_forward_rounded, size: 15, color: c.inkFaint),
    );
  }
}

/// Shared role styling so the pipeline, the transcript and the roster all agree.
Color agentTint(AppPalette c, AgentRole r) => switch (r) {
      AgentRole.fundamental => c.seriesAt(0),
      AgentRole.technical => c.seriesAt(6),
      AgentRole.sentiment => c.seriesAt(4),
      AgentRole.macro => c.seriesAt(2),
      AgentRole.shariah => c.jade,
      AgentRole.tax => c.brass,
      AgentRole.bull => c.positive,
      AgentRole.bear => c.negative,
      AgentRole.trader => c.seriesAt(1),
      AgentRole.risk => c.ink,
    };

IconData agentIcon(AgentRole r) => switch (r) {
      AgentRole.fundamental => Icons.description_outlined,
      AgentRole.technical => Icons.show_chart_rounded,
      AgentRole.sentiment => Icons.newspaper_outlined,
      AgentRole.macro => Icons.public_rounded,
      AgentRole.shariah => Icons.verified_outlined,
      AgentRole.tax => Icons.balance_rounded,
      AgentRole.bull => Icons.trending_up_rounded,
      AgentRole.bear => Icons.trending_down_rounded,
      AgentRole.trader => Icons.swap_horiz_rounded,
      AgentRole.risk => Icons.gavel_rounded,
    };
