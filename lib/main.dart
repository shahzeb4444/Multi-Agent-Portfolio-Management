import 'package:flutter/material.dart';

import 'app/app_shell.dart';
import 'core/app_state.dart';
import 'pages/landing_page.dart';
import 'pages/mfa_page.dart';
import 'pages/onboarding_page.dart';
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

enum _Stage { landing, mfa, onboarding, app }

class _MizanAppState extends State<MizanApp> {
  final AppState _state = AppState();
  AppPrefs _prefs = const AppPrefs();
  _Stage _stage = _Stage.landing;

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  /// Where to land once authentication is out of the way — the risk quiz on
  /// a first-time session, straight into the app on a repeat one.
  _Stage get _postAuthStage => _state.riskProfile == null ? _Stage.onboarding : _Stage.app;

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
            child: switch (_stage) {
              _Stage.landing => LandingPage(
                  key: const ValueKey('landing'),
                  // A same-session return skips a login already cleared.
                  onEnter: () => setState(
                    () => _stage = _state.isAuthenticated ? _postAuthStage : _Stage.mfa,
                  ),
                ),
              _Stage.mfa => MfaVerification(
                  key: const ValueKey('mfa'),
                  onVerified: () {
                    _state.completeAuthentication();
                    setState(() => _stage = _postAuthStage);
                  },
                ),
              _Stage.onboarding => RiskOnboardingFlow(
                  key: const ValueKey('onboarding'),
                  onComplete: (profile, islamicOnly) {
                    _state.completeOnboarding(profile);
                    _state.setIslamicOnly(islamicOnly);
                    setState(() => _stage = _Stage.app);
                  },
                ),
              _Stage.app => AppShell(
                  key: const ValueKey('app'),
                  onExit: () => setState(() => _stage = _Stage.landing),
                  onRetakeRiskQuiz: () => setState(() => _stage = _Stage.onboarding),
                ),
            },
          ),
        ),
      ),
    );
  }
}
