import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/validation.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/background_painter.dart';
import '../widgets/common_widgets.dart';
import '../widgets/entry_form.dart';
import '../widgets/holding_form.dart';
import '../widgets/nav_bar.dart';
import '../widgets/psx_demo_preview.dart';
import '../widgets/starter_preview.dart';

/// ---------------------------------------------------------------------------
/// First-run risk assessment.
///
/// Five short questions before the dashboard, not because a five-page quiz is
/// exciting, but because "buy", "hold" and "trim" mean something different to
/// someone protecting a retirement fund than to someone with a decade to ride
/// out a bad year. The agents don't get smarter for asking; the app just stops
/// pretending it wasn't supposed to ask.
///
/// Plan F1 adds the investor questions (goal, horizon, amount, top-up,
/// experience) after the Shariah question, and then a choice: a suggested
/// starter portfolio (only with the debate service), the stocks you already
/// own, the PSX demo stocks, or skip.
/// ---------------------------------------------------------------------------

class RiskOnboardingFlow extends StatefulWidget {
  const RiskOnboardingFlow({super.key, required this.onComplete});

  /// Called once with the computed profile, the Islamic-screen preference
  /// and the investor answers (null when none was given, D18).
  final void Function(RiskProfile profile, bool islamicOnly, InvestorProfile? investor) onComplete;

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

/// After the questions: the result and the four choices, then the screen of
/// the choice made (plan F1).
enum _After { choices, starter, ownStocks, psx }

class _RiskOnboardingFlowState extends State<RiskOnboardingFlow> {
  int _step = 0;
  final List<int?> _riskScores = List.filled(_riskQuestions.length, null);
  int? _islamicChoice;

  // The investor answers (D18). Horizon and experience start from the
  // matching risk answers; every one can be changed.
  InvestGoal? _goal;
  InvestHorizon? _horizon;
  InvestExperience? _experience;
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _topup = TextEditingController();
  final GlobalKey<FormState> _amountForm = GlobalKey<FormState>();
  bool _amountTried = false;

  _After _after = _After.choices;

  /// Stocks added with "I already own stocks" during this flow.
  final List<String> _ownAdded = [];

  static const int _shariahStep = 4;
  static const int _goalStep = 5;
  static const int _horizonStep = 6;
  static const int _amountStep = 7;
  static const int _experienceStep = 8;
  static int get _totalQuestionSteps => _experienceStep + 1;
  bool get _onResult => _step == _totalQuestionSteps;

  bool _prefilled = false;

  /// On "Retake the quiz" the saved investor answers are the starting point.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final saved = AppScope.read(context).investor;
    _goal = saved.goal;
    _horizon = saved.horizon;
    _experience = saved.experience;
    if (saved.investableAmount != null) _amount.text = formatAmount(saved.investableAmount!);
    if (saved.monthlyTopup != null) _topup.text = formatAmount(saved.monthlyTopup!);
  }

  @override
  void dispose() {
    _amount.dispose();
    _topup.dispose();
    super.dispose();
  }

  bool get _canAdvance {
    if (_step < _riskQuestions.length) return _riskScores[_step] != null;
    return switch (_step) {
      _shariahStep => _islamicChoice != null,
      _goalStep => _goal != null,
      _horizonStep => _horizon != null,
      _amountStep => true,
      _experienceStep => _experience != null,
      _ => true,
    };
  }

  RiskProfile get _computedProfile {
    final sum = _riskScores.whereType<int>().fold<int>(0, (a, b) => a + b);
    if (sum <= 4) return RiskProfile.conservative;
    if (sum <= 8) return RiskProfile.balanced;
    return RiskProfile.growth;
  }

  bool get _islamicOnly => _islamicOptions[_islamicChoice ?? 0].islamicOnly;

  InvestorProfile get _investor => InvestorProfile(
    goal: _goal,
    horizon: _horizon,
    investableAmount: validateInvestAmount(_amount.text) == null ? parseAmount(_amount.text) : null,
    monthlyTopup: validateTopup(_topup.text) == null ? parseAmount(_topup.text) : null,
    experience: _experience,
  );

  /// "Skip for now" on the risk and Shariah questions does what it always
  /// did. On the investor questions the risk answers are already given, so it
  /// goes on to the choices with what was answered.
  void _skip() {
    if (_step <= _shariahStep) {
      widget.onComplete(RiskProfile.balanced, true, null);
      return;
    }
    setState(() {
      _step = _totalQuestionSteps;
      _after = _After.choices;
    });
  }

  void _finish() {
    final investor = _investor;
    widget.onComplete(_computedProfile, _islamicOnly, investor.isEmpty ? null : investor);
  }

  void _next() {
    if (!_canAdvance) return;
    if (_step == _amountStep) {
      setState(() => _amountTried = true);
      if (!(_amountForm.currentState?.validate() ?? false)) return;
    }
    setState(() {
      _step++;
      // Start horizon and experience from the risk answers that asked the same.
      if (_step == _horizonStep && _horizon == null) {
        _horizon = switch (_riskScores[1]) {
          0 => InvestHorizon.underOneYear,
          1 => InvestHorizon.oneToThree,
          2 || 3 => InvestHorizon.threePlus,
          _ => null,
        };
      }
      if (_step == _experienceStep && _experience == null) {
        _experience = switch (_riskScores[3]) {
          0 || 1 => InvestExperience.beginner,
          2 => InvestExperience.intermediate,
          3 => InvestExperience.expert,
          _ => null,
        };
      }
    });
  }

  void _back() => setState(() => _step--);

  // --- choices ------------------------------------------------------------

  void _suggestStarter() {
    final app = AppScope.read(context);
    final request = StarterRequest.fromAnswers(_computedProfile, _investor, backend: app.modelBackend.id);
    if (request == null) return;
    app.clearStarter();
    app.requestStarter(request);
    setState(() => _after = _After.starter);
  }

  void _starterNotNow() {
    // "Not now" keeps nothing (D20): the preview is closed and forgotten.
    final app = AppScope.read(context);
    app.clearStarter();
    app.clearSaveError();
    setState(() => _after = _After.choices);
  }

  Future<void> _addOwnStock() async {
    final app = AppScope.read(context);
    final before = {for (final h in app.holdings) h.id};
    setState(() => _after = _After.ownStocks);
    await showHoldingForm(context, initialClass: AssetClass.equity);
    if (!mounted) return;
    final added = [
      for (final h in app.holdings)
        if (!before.contains(h.id)) h.name,
    ];
    if (added.isNotEmpty) setState(() => _ownAdded.addAll(added));
  }

  void _loadPsx() {
    final app = AppScope.read(context);
    app.clearSaveError();
    app.preparePsxDemoStocks();
    setState(() => _after = _After.psx);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final wide = _onResult && _after == _After.starter;
    // The flow is shown outside the shell's Scaffold; the amount fields need a
    // Material ancestor.
    return Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        color: c.canvas,
        child: Stack(
          children: [
            const Positioned.fill(child: AmbientBackground()),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 760 : 560),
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
                            key: ValueKey('$_step-${_after.name}'),
                            child: !_onResult
                                ? _buildQuestion(context)
                                : switch (_after) {
                                    _After.choices => _buildResult(context),
                                    _After.starter => StarterPreview(onAccepted: _finish, onNotNow: _starterNotNow),
                                    _After.ownStocks => _buildOwnStocks(context),
                                    _After.psx => PsxDemoPreview(
                                      onAdded: _finish,
                                      onBack: () => setState(() => _after = _After.choices),
                                    ),
                                  },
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
      ),
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final c = context.palette;
    final isRisk = _step < _riskQuestions.length;
    final (String prompt, String? hint) = isRisk
        ? (_riskQuestions[_step].prompt, _riskQuestions[_step].hint)
        : switch (_step) {
            _shariahStep => (
              'One more — Islamic-only investments?',
              'This sets the Shariah screen everywhere else in the app. You can change it later in Settings.',
            ),
            _goalStep => ('What is this money for?', 'A starter portfolio is weighted for this goal.'),
            _horizonStep => (
              'How long can it stay invested?',
              'Started from your earlier answer about when you might need it. Change it if that is wrong.',
            ),
            _amountStep => (
              'How much do you want to invest?',
              'Optional. Needed only if you want a starter portfolio suggested. Nothing is moved or bought.',
            ),
            _ => (
              'How would you describe your experience?',
              'Started from your earlier answer. Beginners are offered fewer, steadier stocks and buying in steps.',
            ),
          };

    Widget options() {
      Widget row(String label, String detail, bool selected, VoidCallback onTap, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.only(bottom: 8),
        child: _OptionRow(label: label, detail: detail, selected: selected, onTap: onTap),
      );
      if (isRisk) {
        return Column(
          children: [
            for (final o in _riskQuestions[_step].options)
              row(o.label, o.detail, _riskScores[_step] == o.score, () => setState(() => _riskScores[_step] = o.score)),
          ],
        );
      }
      return switch (_step) {
        _shariahStep => Column(
          children: [
            for (var i = 0; i < _islamicOptions.length; i++)
              row(
                _islamicOptions[i].label,
                _islamicOptions[i].detail,
                _islamicChoice == i,
                () => setState(() => _islamicChoice = i),
              ),
          ],
        ),
        _goalStep => Column(
          children: [
            for (final g in InvestGoal.values)
              row(g.label, g.blurb, _goal == g, () => setState(() => _goal = g), key: ValueKey('goal-${g.id}')),
          ],
        ),
        _horizonStep => Column(
          children: [
            for (final h in InvestHorizon.values)
              row(
                h.label,
                h.blurb,
                _horizon == h,
                () => setState(() => _horizon = h),
                key: ValueKey('horizon-${h.id}'),
              ),
          ],
        ),
        _experienceStep => Column(
          children: [
            for (final e in InvestExperience.values)
              row(
                e.label,
                e.blurb,
                _experience == e,
                () => setState(() => _experience = e),
                key: ValueKey('experience-${e.id}'),
              ),
          ],
        ),
        _ => Form(
          key: _amountForm,
          autovalidateMode: _amountTried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EntryField(
                key: const ValueKey('invest-amount'),
                controller: _amount,
                label: 'Amount to invest, PKR (optional)',
                hint: 'e.g. 5,00,000',
                number: true,
                validator: validateInvestAmount,
              ),
              const SizedBox(height: 12),
              EntryField(
                key: const ValueKey('invest-topup'),
                controller: _topup,
                label: 'Monthly top-up, PKR (optional)',
                hint: 'e.g. 20,000',
                help: 'What you could add each month, if anything.',
                number: true,
                validator: validateTopup,
              ),
            ],
          ),
        ),
      };
    }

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
              options(),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        // Wraps on a phone: the three buttons did not fit in one row at 390 px
        // (found by the layout test added with plan F1).
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_step > 0)
              AppButton(label: 'Back', tone: ButtonTone.ghost, icon: Icons.arrow_back_rounded, onPressed: _back),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  AppButton(label: 'Skip for now', tone: ButtonTone.ghost, onPressed: _skip),
                  AppButton(
                    label: 'Next',
                    tone: ButtonTone.primary,
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _canAdvance ? _next : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResult(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final profile = _computedProfile;
    final investor = _investor;
    final n = context.prefs.compactNumbers;
    final answers = [
      if (investor.goal != null) 'Goal: ${investor.goal!.label}',
      if (investor.horizon != null) 'Horizon: ${investor.horizon!.label}',
      if (investor.investableAmount != null) 'To invest: ${Money.pkr(investor.investableAmount!, compactStyle: n)}',
      if (investor.monthlyTopup != null) 'Monthly top-up: ${Money.pkr(investor.monthlyTopup!, compactStyle: n)}',
      if (investor.experience != null) 'Experience: ${investor.experience!.label}',
    ];
    final starterReady = investor.readyForStarter;

    return Column(
      key: const ValueKey('onboarding-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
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
              if (answers.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  answers.join(' · '),
                  key: const ValueKey('onboarding-answers'),
                  style: AppType.body(c.inkMuted, size: 12, height: 1.5),
                ),
              ],
              const SizedBox(height: Insets.md),
              AppButton(label: 'Change an answer', tone: ButtonTone.ghost, onPressed: () => setState(() => _step = 0)),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        Panel(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Eyebrow('What next?'),
              const SizedBox(height: 10),
              // (a) only when the debate service is set up (D19).
              if (app.canSuggestStarter)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _OptionRow(
                    key: const ValueKey('choice-starter'),
                    label: 'Suggest a starter portfolio',
                    detail: starterReady
                        ? 'PSX stocks for your amount, checked by the debate agents. You see it before anything is added.'
                        : 'Needs your goal, horizon, amount and experience: use "Change an answer" to add them.',
                    selected: false,
                    onTap: starterReady ? _suggestStarter : () {},
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OptionRow(
                  key: const ValueKey('choice-own'),
                  label: 'I already own stocks: add them',
                  detail: 'Enter each stock you hold by hand, with its PSX ticker.',
                  selected: false,
                  onTap: _addOwnStock,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OptionRow(
                  key: const ValueKey('choice-psx'),
                  label: 'Load PSX demo stocks',
                  detail: 'Seven KSE-100 stocks with demo quantities, to try the app. Prices shown before adding.',
                  selected: false,
                  onTap: _loadPsx,
                ),
              ),
              _OptionRow(
                key: const ValueKey('choice-skip'),
                label: 'Skip for now: enter Mizan',
                detail: 'You can add holdings any time from the Portfolio page.',
                selected: false,
                onTap: _finish,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOwnStocks(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final equities = [
      for (final h in app.holdings)
        if (h.assetClass == AssetClass.equity) h,
    ];
    return Panel(
      key: const ValueKey('own-stocks'),
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('Your stocks'),
          const SizedBox(height: 8),
          Text('Add the stocks you already own', style: AppType.title(c.ink, size: 20)),
          const SizedBox(height: 6),
          Text(
            'One at a time, with the quantity and the price you value it at. Each is saved to your account and '
            'dated today as a value you entered.',
            style: AppType.body(c.inkFaint, size: 12.5, height: 1.5),
          ),
          const SizedBox(height: Insets.md),
          if (_ownAdded.isEmpty)
            Text('Nothing added yet.', style: AppType.body(c.inkMuted, size: 12.5))
          else
            Text(
              'Added: ${_ownAdded.join(', ')}',
              key: const ValueKey('own-stocks-added'),
              style: AppType.body(c.ink, size: 12.5, height: 1.5),
            ),
          if (equities.length > _ownAdded.length) ...[
            const SizedBox(height: 4),
            Text(
              '${equities.length} stocks in your account in all.',
              style: AppType.body(c.inkFaint, size: 11.5, height: 1.4),
            ),
          ],
          if (app.saveError != null) ...[
            const SizedBox(height: 10),
            Callout(tone: CalloutTone.danger, title: 'Not saved', text: app.saveError!),
          ],
          const SizedBox(height: Insets.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                label: 'Back',
                tone: ButtonTone.ghost,
                icon: Icons.arrow_back_rounded,
                onPressed: () => setState(() => _after = _After.choices),
              ),
              AppButton(
                key: const ValueKey('own-stocks-add'),
                label: _ownAdded.isEmpty ? 'Add a stock' : 'Add another',
                icon: Icons.add_rounded,
                onPressed: _addOwnStock,
              ),
              AppButton(
                key: const ValueKey('own-stocks-done'),
                label: 'Done: enter Mizan',
                tone: ButtonTone.primary,
                icon: Icons.arrow_forward_rounded,
                onPressed: _finish,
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
    super.key,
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
