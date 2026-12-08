import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/auth_service.dart';
import '../data/agents.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/agent_network.dart';
import '../widgets/common_widgets.dart';
import '../widgets/model_backend_switch.dart';
import '../widgets/rates_panel.dart';

/// Sources, privacy and display.
///
/// The privacy copy here is not boilerplate. Asking a Pakistani user for SMS
/// access is asking for the single most sensitive stream on their phone — OTPs,
/// balances, the lot. If the product cannot explain exactly what it reads and
/// where the reading happens, it does not deserve the permission.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    this.onExit,
    this.onRetakeRiskQuiz,
    this.account,
    this.onSignOut,
  });

  final VoidCallback? onExit;
  final VoidCallback? onRetakeRiskQuiz;

  /// Supabase mode only: who is signed in, and how to sign out. With no
  /// [onSignOut] (demo mode) the account panel is not shown.
  final AuthSession? account;
  final Future<AuthResult> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.lg,
        Insets.page(context).right,
        Insets.xxl,
      ),
      children: [
        Responsive(
          flexes: const [7, 5],
          gap: Insets.md,
          children: [
            Column(
              children: [
                if (onSignOut != null) ...[
                  _AccountPanel(account: account, onSignOut: onSignOut!),
                  const SizedBox(height: Insets.md),
                ],
                _RiskProfilePanel(onRetake: onRetakeRiskQuiz),
                const SizedBox(height: Insets.md),
                // Demo mode reads the sample rates the demo is written around
                // and is unchanged; a saved account can set its own (D10).
                if (!context.app.isDemoMode) ...[
                  const MyRatesPanel(),
                  const SizedBox(height: Insets.md),
                ],
                const _Sources(),
              ],
            ),
            Column(
              children: [
                const ModelBackendPanel(),
                const SizedBox(height: Insets.md),
                const _Privacy(),
                const SizedBox(height: Insets.md),
                _Display(onExit: onExit),
              ],
            ),
          ],
        ),
        const SizedBox(height: Insets.lg),
        const _Roster(),
      ],
    );
  }
}

/// Who is signed in, a way out, and, while the data is still the in-memory
/// demo repository, a plain statement that nothing is being saved.
class _AccountPanel extends StatefulWidget {
  const _AccountPanel({required this.account, required this.onSignOut});

  final AuthSession? account;
  final Future<AuthResult> Function() onSignOut;

  @override
  State<_AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<_AccountPanel> {
  bool _busy = false;
  String? _error;

  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onSignOut();
    // On success the gate has already moved to the landing page.
    if (!mounted || result.isSuccess) return;
    setState(() {
      _busy = false;
      _error = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: widget.account?.email ?? 'Signed in',
            eyebrow: 'Account',
            subtitle: 'Signed in with email and password.',
            size: 19,
            trailing: AppButton(
              label: _busy ? 'Signing out…' : 'Sign out',
              tone: ButtonTone.secondary,
              dense: true,
              icon: Icons.logout_rounded,
              onPressed: _busy ? null : _signOut,
            ),
          ),
          // The data still comes from the demo repository: say so rather than
          // let a signed-in user assume their changes are kept.
          if (app.isDemoMode) ...[
            const SizedBox(height: Insets.md),
            const Callout(
              key: ValueKey('data-not-saved-note'),
              tone: CalloutTone.warn,
              title: 'Your data is not saved yet',
              text: 'You are signed in, but the portfolio shown is the demo data and '
                  'changes are lost when you sign out or refresh. Saving to your '
                  'account comes in the next step.',
              dense: true,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: Insets.md),
            Callout(
              tone: CalloutTone.danger,
              title: 'Could not sign out',
              text: _error!,
              dense: true,
            ),
          ],
        ],
      ),
    );
  }
}

/// The one-time risk read, surfaced somewhere it can be revisited rather than
/// asked once and forgotten.
class _RiskProfilePanel extends StatelessWidget {
  const _RiskProfilePanel({required this.onRetake});

  final VoidCallback? onRetake;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final profile = app.riskProfile;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: profile?.label ?? 'Not answered yet',
            eyebrow: 'Risk profile',
            subtitle: profile?.blurb ?? 'The onboarding quiz sets this. Take it whenever you like.',
            size: 19,
            trailing: AppButton(
              label: profile == null ? 'Take the quiz' : 'Retake',
              tone: ButtonTone.secondary,
              dense: true,
              icon: Icons.replay_rounded,
              onPressed: onRetake,
            ),
          ),
        ],
      ),
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;

    // The sources listed below are the demo's (D2). A real account has none,
    // and nothing to connect yet.
    if (!app.isDemoMode) {
      return const Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeading(
              title: 'Connected sources',
              eyebrow: 'Auto-capture',
              subtitle: 'Pakistan has no open-banking API, so there is nothing to plug into. '
                  'The plan is to read the messages your institutions already send you.',
              size: 19,
            ),
            SizedBox(height: Insets.md),
            AutoCaptureComingLater(),
          ],
        ),
      );
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'Connected sources',
            eyebrow: 'Auto-capture',
            subtitle: 'Pakistan has no open-banking API, so there is nothing to plug into. '
                'What we do instead is read the messages your institutions already send you.',
            size: 19,
            trailing: AppButton(
              label: 'Add a source',
              tone: ButtonTone.secondary,
              dense: true,
              icon: Icons.add_rounded,
              onPressed: () {},
            ),
          ),
          const SizedBox(height: Insets.md),
          Segmented<CaptureMode>(
            value: app.captureMode,
            options: CaptureMode.values,
            expand: true,
            dense: true,
            labels: (m) => switch (m) {
              CaptureMode.manual => 'Manual only',
              CaptureMode.review => 'Review each',
              CaptureMode.trusted => 'Auto-confirm trusted',
            },
            tooltips: (m) => m.blurb,
            onChanged: app.setCaptureMode,
          ),
          const SizedBox(height: 10),
          Text(
            app.captureMode.blurb,
            style: AppType.body(c.inkMuted, size: 12, height: 1.5),
          ),
          const SizedBox(height: Insets.lg),
          for (final s in demoSources)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SourceRow(source: s),
            ),
          const SizedBox(height: 4),
          const Callout(
            tone: CalloutTone.info,
            title: 'Why National Savings is not on this list',
            text: 'CDNS does not send transaction alerts at all. Certificates have to be '
                'entered and updated by hand, which is exactly why manual entry is a '
                'first-class path in this product rather than a fallback. The same is true of '
                'most committees, cash rent, and any plot file still awaiting transfer.',
          ),
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source});

  final SourceConnection source;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final s = source;
    final low = s.connected && s.accuracyPct < 80;

    return HoverCard(
      padding: const EdgeInsets.fromLTRB(15, 12, 13, 12),
      child: Row(
        children: [
          Icon(
            switch (s.channel) {
              SignalChannel.sms => Icons.sms_outlined,
              SignalChannel.email => Icons.alternate_email_rounded,
              SignalChannel.push => Icons.notifications_none_rounded,
              SignalChannel.manual => Icons.edit_outlined,
            },
            size: 15,
            color: s.connected ? c.jade : c.inkFaint,
          ),
          const SizedBox(width: 13),
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.name,
                  style: AppType.body(c.ink, size: 13, weight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(s.detail, style: AppType.body(c.inkFaint, size: 11.5)),
                if (s.connected && Breakpoints.isCompact(context)) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${s.signalsThisMonth} this month · '
                    '${s.accuracyPct.toStringAsFixed(1)}% accurate',
                    style: AppType.mono(low ? c.caution : c.inkFaint, size: 10.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (s.connected) ...[
            if (!Breakpoints.isCompact(context)) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${s.signalsThisMonth} this month',
                    style: AppType.mono(c.inkMuted, size: 11),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.accuracyPct.toStringAsFixed(1)}% accurate',
                    style: AppType.mono(low ? c.caution : c.inkFaint, size: 10.5),
                  ),
                ],
              ),
              const SizedBox(width: 12),
            ],
            if (s.onDevice)
              Tag('On device', color: c.positive, dense: true,
                  tooltip: 'Parsed on your phone. The message never reaches a server.')
            else
              Tag('Server-side', color: c.caution, dense: true,
                  tooltip: 'Email parsing needs a server. We fetch only from the senders '
                      'you allow-list, and store the extracted fields rather than the message.'),
          ] else
            AppButton(
              label: 'Connect',
              tone: ButtonTone.ghost,
              dense: true,
              onPressed: () {},
            ),
        ],
      ),
    );
  }
}

class _Privacy extends StatelessWidget {
  const _Privacy();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // The demo describes the planned SMS and email capture; a real account
    // gets what is true of it today.
    final points = context.app.isDemoMode ? _demoPoints : _accountPoints;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'What we can and cannot see',
            eyebrow: 'Privacy',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(p.$1, size: 15, color: c.jade),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.$2,
                          style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(p.$3, style: AppType.body(c.inkMuted, size: 12, height: 1.55)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static const _accountPoints = [
    (
      Icons.edit_outlined,
      'Only what you enter',
      'Holdings, liabilities, goals and your committee are what you typed in. Nothing is '
          'read from your phone, your email or your bank.'
    ),
    (
      Icons.lock_outline_rounded,
      'Only you can read it',
      'Your entries are saved to your account, and the database only returns rows that '
          'belong to the signed-in user.'
    ),
    (
      Icons.history_rounded,
      'Every change is logged',
      'Adds, edits and deletes are written to your activity log with the time they happened.'
    ),
  ];

  static const _demoPoints = [
    (
      Icons.phone_android_rounded,
      'SMS is parsed on the device',
      'Message bodies never leave your phone. The parser runs locally and only the '
          'fields you confirm are stored.'
    ),
    (
      Icons.filter_alt_outlined,
      'Only the senders you allow',
      'We match against a list of bank, broker and AMC short codes. Personal messages '
          'are never read, and OTP messages are discarded before parsing.'
    ),
    (
      Icons.visibility_off_outlined,
      'Nothing is posted without you',
      'Auto-capture proposes; you decide. Even in auto-confirm mode every entry is '
          'reversible and shows the message it came from.'
    ),
    (
      Icons.delete_outline_rounded,
      'Disconnect deletes',
      'Removing a source erases everything derived from it. There is no shadow copy.'
    ),
];
}

class _Display extends StatelessWidget {
  const _Display({this.onExit});

  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final theme = AppTheme.of(context);
    final p = theme.prefs;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'Display & accessibility',
            eyebrow: 'Preferences',
            size: 19,
          ),
          const SizedBox(height: Insets.md),
          _Setting(
            label: 'Theme',
            hint: 'Both themes are designed, not inverted.',
            control: Segmented<AppBrightness>(
              value: p.brightness,
              options: AppBrightness.values,
              dense: true,
              labels: (b) => b == AppBrightness.dark ? 'Dark' : 'Light',
              icons: (b) => b == AppBrightness.dark
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              onChanged: (b) => theme.setPrefs(p.copyWith(brightness: b)),
            ),
          ),
          _Setting(
            label: 'Number format',
            hint: 'South Asian grouping, the way rupees are actually spoken.',
            control: Segmented<bool>(
              value: p.compactNumbers,
              options: const [true, false],
              dense: true,
              labels: (v) => v ? '4.62 Cr' : '4,62,13,600',
              onChanged: (v) => theme.setPrefs(p.copyWith(compactNumbers: v)),
            ),
          ),
          _Setting(
            label: 'Reduce motion',
            hint: 'Removes every transition. Also honoured from your OS setting.',
            control: Switch(
              value: p.reduceMotion,
              activeThumbColor: c.jade,
              onChanged: (v) => theme.setPrefs(p.copyWith(reduceMotion: v)),
            ),
          ),
          _Setting(
            label: 'Larger text',
            hint: 'Scales the whole interface, not just body copy.',
            control: Switch(
              value: p.largeText,
              activeThumbColor: c.jade,
              onChanged: (v) => theme.setPrefs(p.copyWith(largeText: v)),
            ),
          ),
          const SizedBox(height: Insets.sm),
          const Hairline(),
          const SizedBox(height: Insets.sm),
          _Setting(
            label: 'Explanations',
            hint: 'How much of the agents\' working every page shows by default.',
            control: Segmented<ExplanationMode>(
              value: app.explanationMode,
              options: ExplanationMode.values,
              dense: true,
              labels: (m) => m.label,
              tooltips: (m) => m.blurb,
              onChanged: app.setExplanationMode,
            ),
          ),
          _Setting(
            label: 'Islamic-only screen',
            hint: 'Flags conventional banks, interest-bearing deposits and failing ratios.',
            control: Switch(
              value: app.islamicOnly,
              activeThumbColor: c.jade,
              onChanged: app.setIslamicOnly,
            ),
          ),
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              // Demo mode only: against saved data a reset would disagree with it (D8).
              if (app.isDemoMode)
                AppButton(
                  label: 'Reset the demo',
                  tone: ButtonTone.secondary,
                  dense: true,
                  icon: Icons.restart_alt_rounded,
                  onPressed: app.resetDemo,
                ),
              if (onExit != null)
                AppButton(
                  label: 'Exit to landing',
                  tone: ButtonTone.ghost,
                  dense: true,
                  icon: Icons.logout_rounded,
                  onPressed: onExit,
                ),
            ],
          ),
          const SizedBox(height: Insets.md),
          Text(
            'Keyboard: Ctrl K opens the command palette, Alt+1 to Alt+7 jump between pages, '
            'Tab moves through every control with a visible focus ring.',
            style: AppType.body(c.inkFaint, size: 11, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _Setting extends StatelessWidget {
  const _Setting({required this.label, required this.hint, required this.control});

  final String label;
  final String hint;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600)),
        const SizedBox(height: 3),
        Text(hint, style: AppType.body(c.inkFaint, size: 11, height: 1.45)),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: LayoutBuilder(
        builder: (context, box) {
          // Segmented controls carrying full rupee figures need real room.
          // Below that, stack rather than squeeze.
          if (box.maxWidth < 400) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: control),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: text),
              const SizedBox(width: Insets.md),
              control,
            ],
          );
        },
      ),
    );
  }
}

/// The agent directory. Each entry says what the agent reads and — the part
/// that matters for this product — what had to change for it to work here.
class _Roster extends StatelessWidget {
  const _Roster();

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'The agent team',
            eyebrow: 'Under the hood',
            subtitle: 'Ten agents. Four of them exist because a portfolio in Pakistan '
                'raises questions a US framework never has to answer.',
            size: 19,
          ),
          const SizedBox(height: Insets.lg),
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth > 1080 ? 2 : 1;
              const gap = Insets.md;
              final w = (box.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final a in agentRoster)
                    SizedBox(width: w, child: _AgentCard(spec: a)),
                ],
              );
            },
          ),
          const SizedBox(height: Insets.lg),
          const Callout(
            tone: CalloutTone.info,
            title: 'Local models or a hosted LLM?',
            text: 'Undecided, and the architecture is deliberately not committing yet. The '
                'agents talk to a single provider interface, so a hosted model and an '
                'on-device one are a swap rather than a rewrite. The trade is real: SMS '
                'content and a full balance sheet are about as sensitive as consumer data '
                'gets, and Pakistani bandwidth and cost sensitivity both argue for local. '
                'Debate quality argues the other way. The faithfulness harness is how we '
                'will decide it with evidence instead of taste.',
          ),
        ],
      ),
    );
  }
}

class _AgentCard extends StatelessWidget {
  const _AgentCard({required this.spec});

  final AgentSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final tint = agentTint(c, spec.role);

    return HoverCard(
      padding: const EdgeInsets.all(Insets.md),
      accent: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(agentIcon(spec.role), size: 15, color: tint),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  spec.role.label,
                  style: AppType.body(c.ink, size: 13.5, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(spec.output, style: AppType.body(c.inkMuted, size: 12.5, height: 1.5)),
          const SizedBox(height: 11),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in spec.inputs) Tag(i, dense: true, color: c.inkFaint, filled: false),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(Corners.sm),
              border: Border.all(color: c.hairline),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🇵🇰', style: AppType.body(c.ink, size: 11)),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    spec.pakistanNote,
                    style: AppType.body(c.inkMuted, size: 11.5, height: 1.5),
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
