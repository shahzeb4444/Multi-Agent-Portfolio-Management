import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import '../data/demo_data.dart';
import '../models/models.dart';
import 'common_widgets.dart';
import 'model_backend_switch.dart';

/// Navigation callback shared by every page. The optional arguments let one
/// page deep-link into a specific part of another — an insight opening the
/// exact agent session it came from, for instance.
typedef NavigateTo = void Function(Destination d, {String? sessionId, String? classKey});

/// Every place you can go, in one list. Used by the rail, the bottom bar and
/// the command palette so the three can never drift apart.
enum Destination {
  overview('Overview', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded,
      'Net worth, allocation and what needs attention'),
  inbox('Inbox', Icons.mark_email_unread_outlined, Icons.mark_email_unread_rounded,
      'Transactions we found in your SMS and email'),
  portfolio('Portfolio', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded,
      'Everything you own and owe, by asset class'),
  markets('Markets', Icons.candlestick_chart_outlined, Icons.candlestick_chart_rounded,
      'Live TradingView charts for PSX, currencies and commodities'),
  agents('Agents', Icons.forum_outlined, Icons.forum_rounded,
      'Ask the analyst team, and audit how it answered'),
  zakat('Zakat & tax', Icons.balance_outlined, Icons.balance_rounded,
      'Zakat worksheet, CGT and filer status'),
  goals('Goals', Icons.flag_outlined, Icons.flag_rounded,
      'What you are saving for, in today\'s money'),
  settings('Sources & settings', Icons.tune_outlined, Icons.tune_rounded,
      'Connected sources, privacy and display');

  const Destination(this.label, this.icon, this.activeIcon, this.blurb);

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String blurb;
}

/// Persistent left rail on wide screens. Expanded shows labels; collapsed is an
/// icon strip with tooltips.
class NavRail extends StatelessWidget {
  const NavRail({
    super.key,
    required this.current,
    required this.onSelect,
    required this.expanded,
    required this.pendingCount,
    required this.onOpenPalette,
  });

  final Destination current;
  final ValueChanged<Destination> onSelect;
  final bool expanded;
  final int pendingCount;
  final VoidCallback onOpenPalette;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      width: expanded ? 236 : 68,
      decoration: BoxDecoration(
        color: const Color(0xFF1E2220),
        border: Border(right: BorderSide(color: c.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(expanded ? 20 : 14, 22, expanded ? 20 : 14, 16),
            child: Wordmark(compact: !expanded, onDarkSurface: true),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: expanded ? 14 : 10),
            child: _SearchStub(expanded: expanded, onTap: onOpenPalette),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 10),
              children: [
                for (final d in Destination.values) ...[
                  if (d == Destination.settings) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 0, vertical: 8),
                      child: const Hairline(),
                    ),
                  ],
                  _RailItem(
                    destination: d,
                    selected: d == current,
                    expanded: expanded,
                    badge: d == Destination.inbox && pendingCount > 0 ? pendingCount : null,
                    onTap: () => onSelect(d),
                  ),
                ],
              ],
            ),
          ),
          // The main-menu switch for which models run the debate agents (D15).
          Padding(
            padding: EdgeInsets.fromLTRB(expanded ? 16 : 10, 8, expanded ? 16 : 10, expanded ? 4 : 14),
            child: ModelBackendSwitch(expanded: expanded),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Text(
                context.app.isDemoMode
                    ? 'Demo data. Nothing here is connected to a real bank.'
                    : 'Saved to your account. Nothing here is connected to a real bank.',
                style: AppType.body(c.inkFaint, size: 10.5, height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}

class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.expanded,
    required this.onTap,
    this.badge,
  });

  final Destination destination;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;
  final int? badge;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final d = widget.destination;
    final active = widget.selected;

    Widget body = AnimatedContainer(
      duration: context.motion(Motion.quick),
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.symmetric(horizontal: widget.expanded ? 11 : 0, vertical: 10),
      decoration: BoxDecoration(
        color: active
            ? const Color(0x2E4A6B5D)
            : (_hover ? const Color(0x14F4F3EF) : Colors.transparent),
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: _focus ? c.focus : Colors.transparent, width: 2),
      ),
      child: Row(
        mainAxisAlignment:
            widget.expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                active ? d.activeIcon : d.icon,
                size: 18,
                color: active ? const Color(0xFFF4F3EF) : (_hover ? const Color(0xFFF4F3EF) : const Color(0xFF8D9A90)),
              ),
              // Collapsed, there is no room for a count beside the icon, so the
              // badge becomes a dot the tooltip explains.
              if (widget.badge != null && !widget.expanded)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: c.brass, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
          if (widget.expanded) ...[
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                d.label,
                style: AppType.body(
                  active ? const Color(0xFFF4F3EF) : const Color(0xFF8D9A90),
                  size: 13,
                  weight: active ? FontWeight.w600 : FontWeight.w500,
                  height: 1.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.badge != null)
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: c.brass,
                  borderRadius: BorderRadius.circular(Corners.pill),
                ),
                child: Text(
                  '${widget.badge}',
                  style: AppType.mono(
                    c.isDark ? const Color(0xFF1A1206) : Colors.white,
                    size: 10,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ],
      ),
    );

    if (!widget.expanded) {
      final badge = widget.badge == null ? '' : '\n${widget.badge} waiting';
      body = Tooltip(message: '${d.label} — ${d.blurb}$badge', child: body);
    }

    return Semantics(
      button: true,
      selected: active,
      label: d.label,
      hint: d.blurb,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap();
            return null;
          }),
        },
        child: GestureDetector(onTap: widget.onTap, child: body),
      ),
    );
  }
}

class _SearchStub extends StatelessWidget {
  const _SearchStub({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Open command palette. Keyboard shortcut Control K.',
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: expanded ? 11 : 0, vertical: 9),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(Corners.md),
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Icon(Icons.search_rounded, size: 15, color: c.inkFaint),
            if (expanded) ...[
              const SizedBox(width: 8),
              Expanded(child: Text('Search or jump', style: AppType.body(c.inkFaint, size: 12.5))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c.hairline),
                ),
                child: Text('Ctrl K', style: AppType.mono(c.inkFaint, size: 9.5)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The brand. A serif wordmark with the Urdu gloss underneath — the product is
/// for Pakistan and says so in the first thing you read.
class Wordmark extends StatelessWidget {
  const Wordmark({
    super.key,
    this.compact = false,
    this.size = 21,
    this.gloss = true,
    this.onDarkSurface = false,
  });

  final bool compact;
  final double size;

  /// The Urdu gloss. Dropped on narrow bars, where the name has to win.
  final bool gloss;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final ink = onDarkSurface ? const Color(0xFFF4F3EF) : c.ink;
    final dividerColor = onDarkSurface ? const Color(0x33F4F3EF) : c.border;
    if (compact) {
      return Tooltip(
        message: 'Mizan',
        child: Container(
          height: 30,
          alignment: Alignment.center,
          child: Text('M', style: AppType.title(c.jade, size: 22, tracking: 0)),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text('Mizan', style: AppType.title(ink, size: size, tracking: -0.6)),
        if (gloss) ...[
          const SizedBox(width: 8),
          Container(width: 1, height: size * 0.72, color: dividerColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'میزان',
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: AppType.body(c.inkFaint, size: size * 0.62, height: 1.1),
            ),
          ),
        ],
      ],
    );
  }
}

/// Top bar. Carries the two controls that change how the whole app behaves:
/// how much reasoning you see, and light versus dark.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onOpenPalette,
    this.showWordmark = false,
    this.onMenu,
  });

  final String title;
  final String subtitle;
  final VoidCallback onOpenPalette;
  final bool showWordmark;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final theme = AppTheme.of(context);
    final compact = Breakpoints.isCompact(context);

    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 16 : 26, 14, compact ? 12 : 26, 14),
      decoration: BoxDecoration(
        color: c.canvas,
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          if (onMenu != null) ...[
            _IconAction(icon: Icons.menu_rounded, tooltip: 'Menu', onTap: onMenu!),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showWordmark)
                  const Wordmark(size: 17)
                else ...[
                  Semantics(
                    header: true,
                    child: Text(title, style: AppType.title(c.ink, size: compact ? 17 : 19)),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppType.body(c.inkFaint, size: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (!compact) ...[
            _ExplanationToggle(app: app),
            const SizedBox(width: 12),
          ],
          _IconAction(
            icon: c.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            tooltip: c.isDark ? 'Switch to light' : 'Switch to dark',
            onTap: () => theme.setPrefs(
              theme.prefs.copyWith(
                brightness: c.isDark ? AppBrightness.light : AppBrightness.dark,
              ),
            ),
          ),
          if (compact) ...[
            const SizedBox(width: 6),
            _IconAction(icon: Icons.search_rounded, tooltip: 'Search', onTap: onOpenPalette),
          ],
          const SizedBox(width: 12),
          const _Avatar(),
        ],
      ),
    );
  }
}

/// The answer-versus-working switch. This is the product's position on
/// explainability: not a debug flag, a control the user owns.
class _ExplanationToggle extends StatelessWidget {
  const _ExplanationToggle({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Segmented<ExplanationMode>(
      value: app.explanationMode,
      options: ExplanationMode.values,
      dense: true,
      labels: (m) => m.label,
      icons: (m) => m == ExplanationMode.answer
          ? Icons.bolt_outlined
          : Icons.account_tree_outlined,
      tooltips: (m) => m.blurb,
      onChanged: app.setExplanationMode,
    );
  }
}

class _IconAction extends StatefulWidget {
  const _IconAction({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_IconAction> createState() => _IconActionState();
}

class _IconActionState extends State<_IconAction> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (v) => setState(() => _hover = v),
          onShowFocusHighlight: (v) => setState(() => _focus = v),
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              widget.onTap();
              return null;
            }),
          },
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: context.motion(Motion.quick),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _hover ? c.surfaceRaised : Colors.transparent,
                borderRadius: BorderRadius.circular(Corners.md),
                border: Border.all(color: _focus ? c.focus : c.border),
              ),
              child: Icon(widget.icon, size: 17, color: c.inkMuted),
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // The persona is the demo's; a real account shows no invented name.
    if (!context.app.isDemoMode) {
      return Tooltip(
        message: 'Signed in. Your account is in Sources & settings.',
        child: Container(
          key: const ValueKey('account-avatar'),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: c.jadeSoft,
            shape: BoxShape.circle,
            border: Border.all(color: c.jade.withValues(alpha: 0.4)),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.person_outline_rounded, size: 17, color: c.jade),
        ),
      );
    }
    return Tooltip(
      message: '${Persona.name} · ${Persona.city}\n${Persona.occupation}',
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: c.jadeSoft,
          shape: BoxShape.circle,
          border: Border.all(color: c.jade.withValues(alpha: 0.4)),
        ),
        alignment: Alignment.center,
        child: Text(
          Persona.initials,
          style: AppType.body(c.jade, size: 12.5, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Bottom navigation for phones. Five destinations plus a "more" sheet, so no
/// destination is ever more than two taps away.
class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.current,
    required this.onSelect,
    required this.pendingCount,
  });

  final Destination current;
  final ValueChanged<Destination> onSelect;
  final int pendingCount;

  static const List<Destination> _primary = [
    Destination.overview,
    Destination.inbox,
    Destination.portfolio,
    Destination.markets,
    Destination.agents,
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.hairline)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              for (final d in _primary)
                Expanded(
                  child: Pressable(
                    onTap: () => onSelect(d),
                    semanticLabel: d.label,
                    child: Container(
                      color: Colors.transparent,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                d == current ? d.activeIcon : d.icon,
                                size: 20,
                                color: d == current ? c.jade : c.inkFaint,
                              ),
                              if (d == Destination.inbox && pendingCount > 0)
                                Positioned(
                                  right: -6,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: c.brass,
                                      borderRadius: BorderRadius.circular(Corners.pill),
                                    ),
                                    child: Text(
                                      '$pendingCount',
                                      style: AppType.mono(
                                        c.isDark ? const Color(0xFF1A1206) : Colors.white,
                                        size: 9,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            d == Destination.zakat ? 'Zakat' : d.label,
                            style: AppType.body(
                              d == current ? c.ink : c.inkFaint,
                              size: 10,
                              weight: d == current ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Command palette. Filters destinations and a handful of actions, driven
/// entirely from the keyboard: arrows to move, Enter to run, Escape to close.
class CommandPalette extends StatefulWidget {
  const CommandPalette({
    super.key,
    required this.onNavigate,
    required this.actions,
  });

  final ValueChanged<Destination> onNavigate;
  final List<PaletteAction> actions;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class PaletteAction {
  const PaletteAction({required this.label, required this.hint, required this.icon, required this.run});

  final String label;
  final String hint;
  final IconData icon;
  final VoidCallback run;
}

class _CommandPaletteState extends State<CommandPalette> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<_Entry> get _entries {
    final q = _controller.text.trim().toLowerCase();
    final all = <_Entry>[
      for (final d in Destination.values)
        _Entry(d.label, d.blurb, d.icon, () {
          Navigator.of(context).pop();
          widget.onNavigate(d);
        }),
      for (final a in widget.actions)
        _Entry(a.label, a.hint, a.icon, () {
          Navigator.of(context).pop();
          a.run();
        }),
    ];
    if (q.isEmpty) return all;
    return all
        .where((e) => e.label.toLowerCase().contains(q) || e.hint.toLowerCase().contains(q))
        .toList();
  }

  void _move(int delta) {
    final n = _entries.length;
    if (n == 0) return;
    setState(() => _selected = (_selected + delta) % n < 0 ? n - 1 : (_selected + delta) % n);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final entries = _entries;
    final sel = entries.isEmpty ? 0 : _selected.clamp(0, entries.length - 1);

    return Align(
      alignment: const Alignment(0, -0.55),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Material(
            color: Colors.transparent,
            child: Shortcuts(
              shortcuts: const {
                SingleActivator(LogicalKeyboardKey.arrowDown): _MoveIntent(1),
                SingleActivator(LogicalKeyboardKey.arrowUp): _MoveIntent(-1),
              },
              child: Actions(
                actions: {
                  _MoveIntent: CallbackAction<_MoveIntent>(onInvoke: (i) {
                    _move(i.delta);
                    return null;
                  }),
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: c.surfaceRaised,
                    borderRadius: BorderRadius.circular(Corners.xl),
                    border: Border.all(color: c.borderStrong),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.34), blurRadius: 44),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, size: 17, color: c.inkFaint),
                            const SizedBox(width: 11),
                            Expanded(
                              child: TextField(
                                controller: _controller,
                                focusNode: _focus,
                                onChanged: (_) => setState(() => _selected = 0),
                                onSubmitted: (_) {
                                  if (entries.isNotEmpty) entries[sel].run();
                                },
                                style: AppType.body(c.ink, size: 15),
                                cursorColor: c.jade,
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  hintText: 'Jump to a page, or run something',
                                  hintStyle: AppType.body(c.inkFaint, size: 15),
                                ),
                              ),
                            ),
                            Text('ESC', style: AppType.mono(c.inkFaint, size: 10)),
                          ],
                        ),
                      ),
                      const Hairline(),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: entries.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(28),
                                child: Text('Nothing matches.',
                                    style: AppType.body(c.inkFaint, size: 13)),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(8),
                                itemCount: entries.length,
                                itemBuilder: (context, i) {
                                  final e = entries[i];
                                  final active = i == sel;
                                  return Pressable(
                                    onTap: e.run,
                                    semanticLabel: e.label,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: active ? c.jadeSoft : Colors.transparent,
                                        borderRadius: BorderRadius.circular(Corners.md),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(e.icon,
                                              size: 16, color: active ? c.jade : c.inkFaint),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  e.label,
                                                  style: AppType.body(c.ink,
                                                      size: 13, weight: FontWeight.w600),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  e.hint,
                                                  style: AppType.body(c.inkFaint, size: 11.5),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (active)
                                            Text('↵', style: AppType.mono(c.jade, size: 13)),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Entry {
  const _Entry(this.label, this.hint, this.icon, this.run);

  final String label;
  final String hint;
  final IconData icon;
  final VoidCallback run;
}

class _MoveIntent extends Intent {
  const _MoveIntent(this.delta);

  final int delta;
}

/// Thin strip of live market numbers. Deliberately not animated — a ticker that
/// slides is a distraction on a page where the user is making decisions.
class MarketRail extends StatelessWidget {
  const MarketRail({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final rates = context.app.effectiveRates;
    // Fixed demo quotes. Outside demo mode the Overview labels them "Sample
    // data" above the rail. Gold, USD/PKR and the policy rate show the
    // user's own rate when set (D10), marked "yours" instead of a change.
    EffectiveRate? mine(MarketQuote q) {
      final r = switch (q.symbol) {
        'GOLD' => rates.goldPerTola,
        'USD/PKR' => rates.usdPkr,
        'SBP RATE' => rates.policyRate,
        _ => null,
      };
      return r == null || r.isSample ? null : r;
    }

    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: demoQuotes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final q = demoQuotes[i];
          final own = mine(q);
          final value = own?.value ?? q.value;
          final up = q.changePct >= 0;
          final tint = q.changePct == 0 ? c.inkMuted : (up ? c.positive : c.negative);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(Corners.md),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(q.symbol, style: AppType.eyebrow(c.inkFaint, size: 9.5)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          q.unit == '%'
                              ? '${value.toStringAsFixed(2)}%'
                              : Money.bare(value, compactStyle: value > 100000),
                          style: AppType.mono(c.ink, size: 12.5, weight: FontWeight.w600),
                        ),
                        const SizedBox(width: 7),
                        if (own != null)
                          Text('yours',
                              key: ValueKey('rail-mine-${q.symbol}'),
                              style: AppType.mono(c.jade, size: 11))
                        else
                          Text(
                            q.changePct == 0 ? '—' : Money.pct(q.changePct, decimals: 2),
                            style: AppType.mono(tint, size: 11),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(width: 11),
              ],
            ),
          );
        },
      ),
    );
  }
}
