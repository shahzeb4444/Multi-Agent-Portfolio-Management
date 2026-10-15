import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_shell.dart';
import 'core/app_state.dart';
import 'core/config.dart';
import 'pages/landing_page.dart';
import 'pages/mfa_page.dart';
import 'pages/onboarding_page.dart';
import 'theme/app_theme.dart';
import 'widgets/load_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const config = AppConfig.fromEnvironment;
  // No keys means demo mode: nothing is initialised and the app runs as before.
  if (config.isConfigured) {
    try {
      await Supabase.initialize(url: config.supabaseUrl, publishableKey: config.supabaseAnonKey);
    } catch (e) {
      runApp(StartupErrorApp(message: e.toString()));
      return;
    }
  }
  runApp(const MizanApp());
}

/// Shown instead of a crash when Supabase is configured but cannot start.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mizan could not start',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  const Text('The Supabase connection failed to initialise. '
                      'Check SUPABASE_URL and SUPABASE_ANON_KEY, or run without keys for demo mode.'),
                  const SizedBox(height: 12),
                  SelectableText(message),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
  void initState() {
    super.initState();
    // Demo data is already in memory; a real repository fetches here. The
    // landing page needs no data, so it shows while this runs.
    _state.load();
  }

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
              // Past this point the pages need data: show loading or the load
              // error (with a retry) until AppState is ready.
              _Stage.onboarding => LoadGate(
                  key: const ValueKey('onboarding'),
                  child: RiskOnboardingFlow(
                    onComplete: (profile, islamicOnly) {
                      _state.completeOnboarding(profile);
                      _state.setIslamicOnly(islamicOnly);
                      setState(() => _stage = _Stage.app);
                    },
                  ),
                ),
              _Stage.app => LoadGate(
                  key: const ValueKey('app'),
                  child: AppShell(
                    onExit: () => setState(() => _stage = _Stage.landing),
                    onRetakeRiskQuiz: () => setState(() => _stage = _Stage.onboarding),
                  ),
                ),
            },
          ),
        ),
      ),
    );
  }
}
