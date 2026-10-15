import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/background_painter.dart';
import '../widgets/common_widgets.dart';
import '../widgets/final_cta_section.dart';
import '../widgets/footer_section.dart';
import '../widgets/hero_section.dart';
import '../widgets/how_it_works_section.dart';
import '../widgets/multi_agent_section.dart';
import '../widgets/problem_section.dart';
import '../widgets/product_preview_section.dart';

/// ---------------------------------------------------------------------------
/// The landing page.
///
/// Four bands and out. The previous version had nine sections and painted an
/// animated blurred background on every frame; this one is roughly two and a
/// half screens, paints its background once, and puts the product one click
/// away from the first thing you read. A demo argues better than a landing page.
/// ---------------------------------------------------------------------------

class LandingPage extends StatefulWidget {
  const LandingPage({
    super.key,
    required this.onEnter,
    this.enterLabel = 'Open the demo',
    this.enterLabelCompact = 'Demo',
    this.accounts = false,
  });

  final VoidCallback onEnter;

  /// True when the app runs with sign-in and saved data (Supabase mode):
  /// the copy then says what is true there, not what the demo shows.
  final bool accounts;

  /// The main button's text: the demo, or "Get started" when there is
  /// sign-in. [enterLabelCompact] is the nav bar's on a phone.
  final String enterLabel;
  final String enterLabelCompact;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _keys = {
    'why': GlobalKey(),
    'how': GlobalKey(),
    'faith': GlobalKey(),
  };

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _jump(String key) {
    final ctx = _keys[key]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: context.motion(const Duration(milliseconds: 520)),
      curve: Motion.emphasised,
      alignment: 0.06,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final compact = Breakpoints.isCompact(context);
    final hPad = compact ? 18.0 : 40.0;
    final bandGap = compact ? 64.0 : 104.0;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          Column(
            children: [
              LandingNav(
                onEnter: widget.onEnter,
                onJump: _jump,
                enterLabel: widget.enterLabel,
                enterLabelCompact: widget.enterLabelCompact,
              ),
              Expanded(
                child: ScrollConfiguration(
                  behavior: const _WebScroll(),
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: hPad),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LandingHero(
                                onEnter: widget.onEnter,
                                onHow: () => _jump('how'),
                                enterLabel: widget.enterLabel,
                                accounts: widget.accounts,
                              ),
                              SizedBox(height: bandGap),
                              FadeIn(
                                child: Container(
                                  key: _keys['why'],
                                  child: BuiltForPakistanBand(accounts: widget.accounts),
                                ),
                              ),
                              SizedBox(height: bandGap),
                              FadeIn(
                                child: Container(
                                  key: _keys['how'],
                                  child: HowItWorksBand(accounts: widget.accounts),
                                ),
                              ),
                              SizedBox(height: bandGap),
                              FadeIn(
                                child: Container(
                                  key: _keys['faith'],
                                  child: FaithfulnessBand(onEnter: widget.onEnter),
                                ),
                              ),
                              SizedBox(height: bandGap),
                              FinalCtaBand(
                                onEnter: widget.onEnter,
                                enterLabel: widget.enterLabel,
                                accounts: widget.accounts,
                              ),
                              const SizedBox(height: Insets.xxl),
                              LandingFooter(accounts: widget.accounts),
                              const SizedBox(height: Insets.xl),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Trackpads and mice should both drag on the web.
class _WebScroll extends MaterialScrollBehavior {
  const _WebScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
