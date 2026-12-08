import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/auth_service.dart';
import '../pages/agents_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/goals_page.dart';
import '../pages/inbox_page.dart';
import '../pages/markets_page.dart';
import '../pages/portfolio_page.dart';
import '../pages/settings_page.dart';
import '../pages/zakat_page.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../widgets/load_gate.dart';
import '../widgets/nav_bar.dart';

/// The signed-in application. One shell, seven destinations, and a keyboard
/// model that works without ever touching the mouse.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initial = Destination.overview,
    this.onExit,
    this.onRetakeRiskQuiz,
    this.account,
    this.onSignOut,
  });

  final Destination initial;
  final VoidCallback? onExit;
  final VoidCallback? onRetakeRiskQuiz;

  /// Supabase mode only; both null in demo mode.
  final AuthSession? account;
  final Future<AuthResult> Function()? onSignOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late Destination _current = widget.initial;
  bool _menuHidden = false;

  /// Deep links between pages — e.g. an insight on the dashboard opening the
  /// exact agent session it came from.
  String? _agentSessionId;
  String? _portfolioClassKey;

  void _go(Destination d, {String? sessionId, String? classKey}) {
    setState(() {
      _current = d;
      if (sessionId != null) _agentSessionId = sessionId;
      if (classKey != null) _portfolioClassKey = classKey;
    });
  }

  void _openPalette() {
    final app = AppScope.read(context);
    final theme = AppTheme.of(context);
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close command palette',
      barrierColor: context.palette.overlay,
      transitionDuration: context.motion(Motion.quick),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionBuilder: (dialogContext, anim, _, _) => FadeTransition(
        opacity: anim,
        child: CommandPalette(
          onNavigate: _go,
          actions: [
            // Detected entries exist only in the demo (D2).
            if (app.isDemoMode)
              PaletteAction(
                label: 'Confirm all high-confidence entries',
                hint: 'Applies every pending item above 90% confidence',
                icon: Icons.done_all_rounded,
                run: app.confirmAllHighConfidence,
              ),
            PaletteAction(
              label: app.explanationMode == ExplanationMode.answer
                  ? 'Show the agents\' working'
                  : 'Show answers only',
              hint: 'Switches how much reasoning every page displays',
              icon: Icons.account_tree_outlined,
              run: () => app.setExplanationMode(
                app.explanationMode == ExplanationMode.answer
                    ? ExplanationMode.reasoning
                    : ExplanationMode.answer,
              ),
            ),
            for (final b in ModelBackend.values)
              if (b != app.modelBackend)
                PaletteAction(
                  label: 'Use ${b.label} models for debates',
                  hint: b.description,
                  icon: Icons.memory_rounded,
                  run: () => app.setModelBackend(b),
                ),
            PaletteAction(
              label: theme.palette.isDark ? 'Switch to light theme' : 'Switch to dark theme',
              hint: 'Changes the appearance of the whole app',
              icon: Icons.contrast_rounded,
              run: () => theme.setPrefs(
                theme.prefs.copyWith(
                  brightness:
                      theme.palette.isDark ? AppBrightness.light : AppBrightness.dark,
                ),
              ),
            ),
            PaletteAction(
              label: theme.prefs.compactNumbers
                  ? 'Show full rupee figures'
                  : 'Show lakh and crore',
              hint: 'PKR 4,62,13,600 versus PKR 4.62 Cr',
              icon: Icons.tag_rounded,
              run: () => theme.setPrefs(
                theme.prefs.copyWith(compactNumbers: !theme.prefs.compactNumbers),
              ),
            ),
            if (app.isDemoMode)
              PaletteAction(
                label: 'Reset the demo',
                hint: 'Puts every confirmed entry back in the inbox',
                icon: Icons.restart_alt_rounded,
                run: app.resetDemo,
              ),
            if (widget.onExit != null)
              PaletteAction(
                label: 'Back to the landing page',
                hint: app.isDemoMode ? 'Leaves the demo' : 'You stay signed in',
                icon: Icons.logout_rounded,
                run: widget.onExit!,
              ),
          ],
        ),
      ),
    );
  }

  Widget get _page => switch (_current) {
        Destination.overview => DashboardPage(onNavigate: _go),
        Destination.inbox => InboxPage(onNavigate: _go),
        Destination.portfolio =>
          PortfolioPage(initialClassKey: _portfolioClassKey, onNavigate: _go),
        Destination.markets => const MarketsPage(),
        Destination.agents => AgentsPage(initialSessionId: _agentSessionId),
        Destination.zakat => ZakatPage(onNavigate: _go),
        Destination.goals => const GoalsPage(),
        Destination.settings =>
          SettingsPage(
            onExit: widget.onExit,
            onRetakeRiskQuiz: widget.onRetakeRiskQuiz,
            account: widget.account,
            onSignOut: widget.onSignOut,
          ),
      };

  ({String title, String subtitle}) _heading(AppState app) => switch (_current) {
        Destination.overview => (
            title: 'Overview',
            subtitle: '${Dates.full(app.today)} · everything in one place'
          ),
        Destination.inbox => (
            title: 'Inbox',
            subtitle: app.isDemoMode
                ? 'Transactions found in your SMS and email, waiting for you to confirm'
                : 'Auto-capture: coming later'
          ),
        Destination.portfolio => (
            title: 'Portfolio',
            subtitle: 'Every asset and liability, priced and sourced'
          ),
        Destination.markets => (
            title: 'Markets',
            subtitle: 'Live TradingView charts for PSX, currencies and commodities'
          ),
        Destination.agents => (
            title: 'Agents',
            subtitle: 'Ask the analyst team — and audit whether its reasons are the real ones'
          ),
        Destination.zakat => (
            title: 'Zakat & tax',
            subtitle: 'Nisab, hawl, CGT and your filer status'
          ),
        Destination.goals => (
            title: 'Goals',
            subtitle: 'Targets repriced for inflation, not frozen in today\'s rupees'
          ),
        Destination.settings => (
            title: 'Sources & settings',
            subtitle: 'What we read, what stays on your device, and how things look'
          ),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < Breakpoints.compact;
    // A first-time user gets labelled nav sooner — an icon-only rail asks
    // someone who has never seen the product to guess what each glyph means.
    final railExpanded = width >= Breakpoints.wide;
    final h = _heading(app);

    final body = Column(
      children: [
        TopBar(
          title: h.title,
          subtitle: h.subtitle,
          onOpenPalette: _openPalette,
          showWordmark: compact,
          onMenu: compact ? _openDrawer : null,
        ),
        const SaveErrorBanner(),
        Expanded(
          child: Focus(
            autofocus: true,
            child: AnimatedSwitcher(
              duration: context.motion(Motion.standard),
              switchInCurve: Motion.enter,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: context.reduceMotion
                    ? child
                    : SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.012),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(parent: anim, curve: Motion.enter)),
                        child: child,
                      ),
              ),
              child: KeyedSubtree(key: ValueKey(_current), child: _page),
            ),
          ),
        ),
      ],
    );

    return Shortcuts(
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): const _PaletteIntent(),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): const _PaletteIntent(),
        for (var i = 0; i < Destination.values.length; i++)
          SingleActivator(
            LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i),
            alt: true,
          ): _JumpIntent(Destination.values[i]),
      },
      child: Actions(
        actions: {
          _PaletteIntent: CallbackAction<_PaletteIntent>(onInvoke: (_) {
            _openPalette();
            return null;
          }),
          _JumpIntent: CallbackAction<_JumpIntent>(onInvoke: (i) {
            _go(i.destination);
            return null;
          }),
        },
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: c.canvas,
          drawer: compact
              ? Drawer(
                  backgroundColor: c.surfaceSunken,
                  width: 262,
                  child: SafeArea(
                    child: NavRail(
                      current: _current,
                      expanded: true,
                      pendingCount: app.pendingCount,
                      onOpenPalette: () {
                        Navigator.of(context).pop();
                        _openPalette();
                      },
                      onSelect: (d) {
                        Navigator.of(context).pop();
                        _go(d);
                      },
                    ),
                  ),
                )
              : null,
          bottomNavigationBar: compact
              ? BottomNav(
                  current: _current,
                  onSelect: (d) => _go(d),
                  pendingCount: app.pendingCount,
                )
              : null,
          body: compact
              ? SafeArea(bottom: false, child: body)
              : SafeArea(
                  child: Row(
                    children: [
                      if (!_menuHidden)
                        NavRail(
                          current: _current,
                          expanded: railExpanded,
                          pendingCount: app.pendingCount,
                          onOpenPalette: _openPalette,
                          onSelect: (d) => _go(d),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Tooltip(
                                  message: _menuHidden ? 'Show menu' : 'Hide menu',
                                  child: IconButton(
                                    icon: Icon(
                                      _menuHidden ? Icons.menu_rounded : Icons.menu_open_rounded,
                                      size: 18,
                                      color: context.palette.inkMuted,
                                    ),
                                    onPressed: () => setState(() => _menuHidden = !_menuHidden),
                                    style: IconButton.styleFrom(
                                      backgroundColor: context.palette.surface.withValues(alpha: 0.9),
                                      side: BorderSide(color: context.palette.border),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(child: body),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();
}

class _PaletteIntent extends Intent {
  const _PaletteIntent();
}

class _JumpIntent extends Intent {
  const _JumpIntent(this.destination);

  final Destination destination;
}
