import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'app/app_shell.dart';
import 'core/app_state.dart';
import 'core/auth_service.dart';
import 'core/config.dart';
import 'pages/landing_page.dart';
import 'pages/mfa_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/sign_in_page.dart';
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
  // Supabase restores a saved session inside `initialize`, so a browser
  // refresh comes back signed in.
  runApp(MizanApp(auth: config.isConfigured ? SupabaseAuthService() : null));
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
/// Proof of concept: demo data throughout. With no [auth] (no dart-define
/// keys) it is the demo: landing, fake MFA, onboarding, app. With [auth] it is
/// the Supabase flow (D5): landing, email sign-in when there is no session,
/// then onboarding or the app.
class MizanApp extends StatefulWidget {
  const MizanApp({super.key, this.auth});

  /// Null means demo mode.
  final AuthService? auth;

  @override
  State<MizanApp> createState() => _MizanAppState();
}

/// [home] is onboarding or the app shell, decided after the data has loaded;
/// [onboarding] is only entered for a retake from Settings.
enum _Stage { landing, mfa, signIn, home, onboarding }

class _MizanAppState extends State<MizanApp> {
  AppState _state = AppState();
  AppPrefs _prefs = const AppPrefs();
  _Stage _stage = _Stage.landing;
  StreamSubscription<AuthSession?>? _sessionSub;
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// Bumped on sign-out to rebuild the stages from scratch.
  int _generation = 0;

  AuthService? get _auth => widget.auth;

  @override
  void initState() {
    super.initState();
    // Demo data is already in memory; a real repository fetches here. The
    // landing page needs no data, so it shows while this runs.
    _state.load();
    _sessionSub = _auth?.sessionChanges.listen(_onSessionChanged);
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    _state.dispose();
    super.dispose();
  }

  bool get _signedIn => _auth == null ? _state.isAuthenticated : _auth!.currentSession != null;

  void _onSessionChanged(AuthSession? session) {
    if (!mounted) return;
    if (session == null) {
      // Signed out here or elsewhere, or the session expired: nothing past
      // the landing page may stay on screen.
      if (_stage != _Stage.landing && _stage != _Stage.signIn) _toLandingSignedOut();
    } else if (_stage == _Stage.signIn) {
      setState(() => _stage = _Stage.home);
    }
  }

  /// Back to the landing page with a fresh [AppState], so whatever the last
  /// account had in memory is gone before anyone else signs in.
  void _toLandingSignedOut() {
    final old = _state;
    setState(() {
      _state = AppState()..load();
      _stage = _Stage.landing;
      // A hard cut rather than a fade: nothing of the last account stays on
      // screen, and its pages are gone before the dialogs below are closed.
      _generation++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Dialogs (the auto-log prompts, the command palette) live on the root
      // navigator, not inside a stage, so they would outlive the switch.
      // Closed after the frame, once the page that opened them is gone and
      // cannot queue the next one.
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      old.dispose();
    });
  }

  Future<AuthResult> _signOut() async {
    final result = await _auth!.signOut();
    if (result.isSuccess && mounted && _stage != _Stage.landing) _toLandingSignedOut();
    return result;
  }

  void _onEnter() => setState(() {
        // A session that is still valid (same tab, or restored after a
        // refresh) skips the login.
        if (_signedIn) {
          _stage = _Stage.home;
        } else {
          _stage = _auth == null ? _Stage.mfa : _Stage.signIn;
        }
      });

  Widget _onboarding() => RiskOnboardingFlow(
        onComplete: (profile, islamicOnly) {
          _state.completeOnboarding(profile);
          _state.setIslamicOnly(islamicOnly);
          setState(() => _stage = _Stage.home);
        },
      );

  Widget _shell() {
    final session = _auth?.currentSession;
    return AppShell(
      onExit: () => setState(() => _stage = _Stage.landing),
      onRetakeRiskQuiz: () => setState(() => _stage = _Stage.onboarding),
      account: session,
      onSignOut: _auth == null ? null : _signOut,
    );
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
          navigatorKey: _navigatorKey,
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
            key: ValueKey(_generation),
            duration: _prefs.reduceMotion ? Duration.zero : Motion.standard,
            child: switch (_stage) {
              _Stage.landing => LandingPage(key: const ValueKey('landing'), onEnter: _onEnter),
              _Stage.mfa => MfaVerification(
                  key: const ValueKey('mfa'),
                  onVerified: () {
                    _state.completeAuthentication();
                    setState(() => _stage = _Stage.home);
                  },
                ),
              _Stage.signIn => SignInPage(
                  key: const ValueKey('sign-in'),
                  auth: _auth!,
                  onSignedIn: () {
                    if (_stage == _Stage.signIn) setState(() => _stage = _Stage.home);
                  },
                  onBack: () => setState(() => _stage = _Stage.landing),
                ),
              // Past this point the pages need data: show loading or the load
              // error (with a retry) until AppState is ready. Only then is the
              // risk profile known, so only then is onboarding vs app decided:
              // the quiz on a first-time session, the app on a repeat one.
              _Stage.home => LoadGate(
                  key: const ValueKey('home'),
                  child: Builder(
                    builder: (context) => AnimatedSwitcher(
                      duration: context.motion(Motion.standard),
                      child: context.app.riskProfile == null
                          ? KeyedSubtree(key: const ValueKey('onboarding'), child: _onboarding())
                          : KeyedSubtree(key: const ValueKey('app'), child: _shell()),
                    ),
                  ),
                ),
              _Stage.onboarding => LoadGate(
                  key: const ValueKey('retake'),
                  child: _onboarding(),
                ),
            },
          ),
        ),
      ),
    );
  }
}
