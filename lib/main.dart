import 'package:flutter/material.dart';

import 'app/app_shell.dart';
import 'core/app_state.dart';
import 'pages/landing_page.dart';
import 'theme/app_theme.dart';

void main() => runApp(const MizanApp());

/// Mizan — میزان, "the balance". A portfolio manager for a Pakistani financial
/// life, and a testbed for whether a multi-agent system's explanations are
/// causally honest.
///
/// Proof of concept: front end only, demo data throughout, no backend.
class MizanApp extends StatefulWidget {
  const MizanApp({super.key});

  @override
  State<MizanApp> createState() => _MizanAppState();
}

class _MizanAppState extends State<MizanApp> {
  final AppState _state = AppState();
  AppPrefs _prefs = const AppPrefs();
  bool _inApp = false;

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _prefs.brightness == AppBrightness.dark ? AppPalette.dark : AppPalette.light;

    return AppTheme(
      palette: palette,
      prefs: _prefs,
      setPrefs: (p) => setState(() => _prefs = p),
      child: AppScope(
        state: _state,
        child: MaterialApp(
          title: 'Mizan — your whole financial life, in balance',
          debugShowCheckedModeBanner: false,
          theme: buildMaterialTheme(palette),
          builder: (context, child) {
            // Respect the OS text scale, then apply the in-app "larger text"
            // preference on top of it. Clamped so the layout never breaks
            // outright — an unreadable page and a broken page are both failures.
            final os = MediaQuery.textScalerOf(context).scale(14) / 14;
            final scale = (os * (_prefs.largeText ? 1.18 : 1.0)).clamp(0.85, 1.45);
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: AnimatedSwitcher(
            duration: _prefs.reduceMotion ? Duration.zero : Motion.standard,
            child: _inApp
                ? AppShell(
                    key: const ValueKey('app'),
                    onExit: () => setState(() => _inApp = false),
                  )
                : LandingPage(
                    key: const ValueKey('landing'),
                    onEnter: () => setState(() => _inApp = true),
                  ),
          ),
        ),
      ),
    );
  }
}
