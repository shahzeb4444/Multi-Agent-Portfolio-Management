import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/background_painter.dart';
import '../widgets/common_widgets.dart';
import '../widgets/nav_bar.dart';

/// ---------------------------------------------------------------------------
/// First-run risk assessment.
///
/// Five short questions before the dashboard, not because a five-page quiz is
/// exciting, but because "buy", "hold" and "trim" mean something different to
/// someone protecting a retirement fund than to someone with a decade to ride
/// out a bad year. The agents don't get smarter for asking; the app just stops
/// pretending it wasn't supposed to ask.
/// ---------------------------------------------------------------------------

class RiskOnboardingFlow extends StatefulWidget {
  const RiskOnboardingFlow({super.key, required this.onComplete});

  /// Called once with the computed profile and the Islamic-screen preference.
  final void Function(RiskProfile profile, bool islamicOnly) onComplete;

  @override
  State<RiskOnboardingFlow> createState() => _RiskOnboardingFlowState();
}

class _Option {
  const _Option(this.label, this.detail, this.score);
  final String label;
  final String detail;
  final int score;
}

class _Question {
  const _Question(this.prompt, this.hint, this.options);
  final String prompt;
  final String? hint;
  final List<_Option> options;
}

const List<_Question> _riskQuestions = [
  _Question(
    'Your portfolio drops 20% in a month. What do you actually do?',
    'Not what you\'d like to do — what you actually did last time something fell hard.',
    [
      _Option('Sell what I can, fast', 'Stopping the bleeding matters more than the reason for it', 0),
      _Option('Sell some of it', 'Cut the position, keep the rest', 1),
      _Option('Hold and wait it out', 'A drop isn\'t a decision by itself', 2),
      _Option('Buy more while it\'s cheap', 'If the thesis hasn\'t changed, the price did', 3),
    ],
  ),
  _Question(
    'How soon might you actually need this money?',
    'Not the goal date on paper — when a real emergency would make you reach for it.',
    [
      _Option('Within a year', 'This has to be there when I need it', 0),
      _Option('1 to 3 years', 'A near-term plan, not an emergency fund', 1),
      _Option('3 to 7 years', 'Room to ride out a bad stretch', 2),
      _Option('7 years or more', 'This is money I can forget about for a while', 3),
    ],
  ),
  _Question(
    'Which sounds more like you?',
    null,
    [
      _Option('Protect what I\'ve already built', 'Losing it would hurt more than missing a gain', 0),
      _Option('Steady growth, nothing dramatic', 'Beat inflation, sleep fine', 1),
      _Option('Grow it meaningfully — some risk is fine', 'I can stomach a rough quarter', 2),
      _Option('Grow it aggressively', 'I can handle real volatility for a bigger number later', 3),
    ],
  ),
  _Question(
    'How much investing experience do you have?',
    null,
    [
      _Option('None — this is new to me', 'First time actually managing this myself', 0),
      _Option('Some — I\'ve dabbled', 'A savings account and maybe one fund', 1),
      _Option('A fair amount — I follow markets', 'I know what KIBOR and CGT mean', 2),
      _Option('Experienced — I\'ve been through a few cycles', 'I\'ve held through at least one bad year', 3),
    ],
  ),
];

class _IslamicOption {
  const _IslamicOption(this.label, this.detail, this.islamicOnly);
  final String label;
  final String detail;
  final bool islamicOnly;
}

const List<_IslamicOption> _islamicOptions = [
  _IslamicOption('Yes, strictly', 'Screen everything — flag conventional banks and failing ratios', true),
  _IslamicOption('Prefer it, not a hard rule', 'Flag it, but don\'t hide anything from me', true),
  _IslamicOption('No preference', 'Don\'t apply a Shariah screen by default', false),
];

class _RiskOnboardingFlowState extends State<RiskOnboardingFlow> {
  int _step = 0;
  final List<int?> _riskScores = List.filled(_riskQuestions.length, null);
  int? _islamicChoice;

  static int get _totalQuestionSteps => _riskQuestions.length + 1;
  bool get _onResult => _step == _totalQuestionSteps;

  bool get _canAdvance {
    if (_step < _riskQuestions.length) return _riskScores[_step] != null;
    if (_step == _riskQuestions.length) return _islamicChoice != null;
    return true;
  }

  RiskProfile get _computedProfile {
    final sum = _riskScores.whereType<int>().fold<int>(0, (a, b) => a + b);
    if (sum <= 4) return RiskProfile.conservative;
    if (sum <= 8) return RiskProfile.balanced;
    return RiskProfile.growth;
  }

  bool get _islamicOnly => _islamicOptions[_islamicChoice ?? 0].islamicOnly;

  void _skip() => widget.onComplete(RiskProfile.balanced, true);

  void _next() {
    if (!_canAdvance) return;
    setState(() => _step++);
  }

  void _back() => setState(() => _step--);

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ColoredBox(
      color: c.canvas,
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: Wordmark(size: 19)),
                      const SizedBox(height: 30),
                      if (!_onResult) ...[
                        _ProgressDots(current: _step, total: _totalQuestionSteps),
                        const SizedBox(height: 22),
                      ],
                      AnimatedSwitcher(
                        duration: context.motion(Motion.quick),
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: _onResult ? _buildResult(context) : _buildQuestion(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final c = context.palette;
    final isRisk = _step < _riskQuestions.length;
    final prompt = isRisk ? _riskQuestions[_step].prompt : 'One more — Islamic-only investments?';
    final hint = isRisk
        ? _riskQuestions[_step].hint
        : 'This sets the Shariah screen everywhere else in the app. You can change it later in Settings.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow('Question ${_step + 1} of $_totalQuestionSteps'),
              const SizedBox(height: 12),
              Text(prompt, style: AppType.title(c.ink, size: 22)),
              if (hint != null) ...[
                const SizedBox(height: 8),
                Text(hint, style: AppType.body(c.inkFaint, size: 12.5, height: 1.5)),
              ],
              const SizedBox(height: Insets.lg),
              if (isRisk)
                for (final o in _riskQuestions[_step].options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _OptionRow(
                      label: o.label,
                      detail: o.detail,
                      selected: _riskScores[_step] == o.score,
                      onTap: () => setState(() => _riskScores[_step] = o.score),
                    ),
                  )
              else
                for (var i = 0; i < _islamicOptions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _OptionRow(
                      label: _islamicOptions[i].label,
                      detail: _islamicOptions[i].detail,
                      selected: _islamicChoice == i,
                      onTap: () => setState(() => _islamicChoice = i),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        Row(
          children: [
            if (_step > 0)
              AppButton(label: 'Back', tone: ButtonTone.ghost, icon: Icons.arrow_back_rounded, onPressed: _back)
            else
              const SizedBox.shrink(),
            const Spacer(),
            AppButton(label: 'Skip for now', tone: ButtonTone.ghost, onPressed: _skip),
            const SizedBox(width: 10),
            AppButton(
              label: 'Next',
              tone: ButtonTone.primary,
              icon: Icons.arrow_forward_rounded,
              onPressed: _canAdvance ? _next : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResult(BuildContext context) {
    final c = context.palette;
    final profile = _computedProfile;
    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Your risk profile'),
          const SizedBox(height: 10),
          Text(profile.label, style: AppType.title(c.jade, size: 30)),
          const SizedBox(height: 10),
          Text(profile.blurb, style: AppType.body(c.inkMuted, size: 13.5, height: 1.6)),
          const SizedBox(height: Insets.md),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(Corners.md),
              border: Border.all(color: c.hairline),
            ),
            child: Row(
              children: [
                Icon(Icons.balance_rounded, size: 15, color: c.brass),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _islamicOnly
                        ? 'Shariah screen: on. Conventional banks and failing ratios will be flagged.'
                        : 'Shariah screen: off. You can turn it on anytime in Settings.',
                    style: AppType.body(c.inkMuted, size: 12, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Insets.lg),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Change an answer',
                  tone: ButtonTone.ghost,
                  onPressed: () => setState(() => _step = 0),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Enter Mizan',
                  tone: ButtonTone.primary,
                  expand: true,
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => widget.onComplete(profile, _islamicOnly),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OptionRow extends StatefulWidget {
  const _OptionRow({
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_OptionRow> createState() => _OptionRowState();
}

class _OptionRowState extends State<_OptionRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final selected = widget.selected;

    // Gradient fill on the selected card: a vivid jade wash that makes the
    // choice unmistakable without being garish.
    final decoration = BoxDecoration(
      gradient: selected
          ? LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                c.jade.withValues(alpha: c.isDark ? 0.18 : 0.12),
                c.jade.withValues(alpha: c.isDark ? 0.06 : 0.04),
              ],
            )
          : null,
      color: selected ? null : (_hover ? c.surfaceRaised : c.surface),
      borderRadius: BorderRadius.circular(Corners.lg),
      border: Border.all(
        color: selected ? c.jade.withValues(alpha: 0.55) : (_hover ? c.borderStrong : c.border),
        width: selected ? 1.5 : 1,
      ),
      // A subtle jade glow on the selected card to draw the eye.
      boxShadow: selected && c.isDark
          ? [BoxShadow(color: c.jade.withValues(alpha: 0.12), blurRadius: 14, spreadRadius: 0)]
          : null,
    );

    return Semantics(
      button: true,
      label: '${widget.label}. ${widget.detail}',
      selected: selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
            decoration: decoration,
            child: Row(
              children: [
                // Accent strip on the left edge of selected cards.
                if (selected)
                  Container(
                    width: 3,
                    height: 34,
                    margin: const EdgeInsets.only(right: 13),
                    decoration: BoxDecoration(
                      color: c.jade,
                      borderRadius: BorderRadius.circular(Corners.pill),
                      boxShadow: [
                        BoxShadow(
                          color: c.jade.withValues(alpha: 0.45),
                          blurRadius: 6,
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.label,
                        style: AppType.body(
                          selected ? c.jade : c.ink,
                          size: 13.5,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.detail,
                        style: AppType.body(
                          selected ? c.jade.withValues(alpha: 0.7) : c.inkFaint,
                          size: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                // Check indicator on the right.
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: selected
                      ? Container(
                          key: const ValueKey('checked'),
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: c.jade,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.check_rounded, size: 12,
                              color: c.isDark ? const Color(0xFF04140D) : Colors.white),
                        )
                      : Icon(
                          key: const ValueKey('unchecked'),
                          Icons.circle_outlined,
                          size: 20,
                          color: c.inkFaint,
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

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final progress = (current + 1) / total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Step label
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Step ${current + 1} of $total',
              style: AppType.body(c.inkFaint, size: 11.5, weight: FontWeight.w600),
            ),
            Text(
              '${((progress) * 100).toStringAsFixed(0)}%',
              style: AppType.body(c.jade, size: 11.5, weight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Sleek progress bar replacing the dots.
        ClipRRect(
          borderRadius: BorderRadius.circular(Corners.pill),
          child: Stack(
            children: [
              // Track
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(Corners.pill),
                ),
              ),
              // Fill
              AnimatedContainer(
                duration: context.motion(Motion.standard),
                curve: Curves.easeOutCubic,
                height: 4,
                width: double.infinity,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress.clamp(0.04, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c.jade, c.jade.withValues(alpha: 0.65)],
                      ),
                      borderRadius: BorderRadius.circular(Corners.pill),
                      boxShadow: [
                        BoxShadow(
                          color: c.jade.withValues(alpha: 0.40),
                          blurRadius: 8,
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
