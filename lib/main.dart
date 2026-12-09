import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'app/app_shell.dart';
import 'core/app_state.dart';
import 'core/auth_service.dart';
import 'core/config.dart';
import 'data/repository.dart';
import 'data/supabase_repository.dart';
import 'pages/landing_page.dart';
import 'pages/mfa_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/sign_in_page.dart';
import 'services/mizan_api.dart';
import 'theme/app_theme.dart';
import 'web_utils.dart' if (dart.library.io) 'web_utils_stub.dart';
import 'widgets/load_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // On Flutter Web, the CanvasKit renderer places an accessibility semantics
  // overlay (flt-semantics nodes rendered as <a> tags) above the canvas.
  // Browsers apply default link styling — yellow colour + text-decoration:
  // underline — to those anchor tags, making all text appear yellow and
  // underlined. Inject a <style> into the shadow root that hosts the semantics
  // tree so the fix reaches elements that are isolated from the page CSS.
  if (kIsWeb) {
    injectFlutterWebStyles();
  }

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
  // The agent backend is independent of Supabase (D13): with no
  // MIZAN_API_URL the Agents page stays on its pre-run sessions.
  final agentBase = config.agentApiBase;
  // Debates may live on their own service (MIZAN_DEBATE_URL); without it
  // they go to the same backend.
  final agentApi = agentBase == null ? null : HttpMizanApi(agentBase, debateUrl: config.debateApiBase);
  // Supabase restores a saved session inside `initialize`, so a browser
  // refresh comes back signed in.
  runApp(config.isConfigured
      ? MizanApp(
          auth: SupabaseAuthService(),
          repository: () => SupabaseRepository(SupabaseClientGateway()),
          agentApi: agentApi,
        )
      : MizanApp(agentApi: agentApi));
}

/// On the sign-in page after the session ended without the user signing out.
const String sessionEndedNotice = 'You were signed out because your session expired or was '
    'ended on another device. Sign in again to continue.';

/// On the sign-in page after the server refused the session during a load or
/// a save.
const String sessionRefusedNotice = 'Your session has expired, so your saved data could not '
    'be reached. Sign in again to continue; a change you were making just then was not saved.';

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
/// then onboarding or the app, on the signed-in user's saved data.
class MizanApp extends StatefulWidget {
  const MizanApp({super.key, this.auth, this.repository, this.agentApi});

  /// Null means demo mode.
  final AuthService? auth;

  /// Builds the repository for a signed-in user's data; called again for
  /// every new sign-in. Null means the in-memory demo data.
  final PortfolioRepository Function()? repository;

  /// The agent backend (plan step 9). Null means no live questions: the
  /// Agents page keeps its pre-run sessions.
  final MizanApi? agentApi;

  @override
  State<MizanApp> createState() => _MizanAppState();
}

/// [home] is onboarding or the app shell, decided after the data has loaded;
/// [onboarding] is only entered for a retake from Settings.
enum _Stage { landing, mfa, signIn, home, onboarding }

class _MizanAppState extends State<MizanApp> {
  late AppState _state = _newState();

  /// The user whose data [_state] holds (Supabase mode); null before the
  /// first load and after sign-out.
  String? _loadedFor;
  AppPrefs _prefs = const AppPrefs();
  _Stage _stage = _Stage.landing;
  StreamSubscription<AuthSession?>? _sessionSub;
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// Bumped on sign-out to rebuild the stages from scratch.
  int _generation = 0;

  /// Shown on the sign-in page after the session ended without the user
  /// signing out (expired, revoked, or refused by the server).
  String? _signInNotice;

  /// True while the user's own sign-out runs, so the session stream's "signed
  /// out" is not mistaken for an expired session.
  bool _signingOut = false;

  AuthService? get _auth => widget.auth;

  @override
  void initState() {
    super.initState();
    // Demo data is already in memory. With sign-in, a restored session starts
    // fetching that user's data here; the landing page needs no data, so it
    // shows while this runs.
    final session = _auth?.currentSession;
    if (_auth == null) {
      _state.load();
    } else if (session != null) {
      _startFor(session.userId);
    }
    _sessionSub = _auth?.sessionChanges.listen(_onSessionChanged);
  }

  AppState _newState() => AppState(repository: widget.repository?.call(), agentApi: widget.agentApi)
    ..addListener(_onStateChanged);

  /// The server refused the session during a load or a save: end it here
  /// too and ask for a fresh sign-in rather than keep failing.
  void _onStateChanged() {
    if (_auth == null || !_state.sessionExpired || !mounted) return;
    if (_stage == _Stage.signIn) return;
    // A restored session can be refused while the landing page shows; the
    // message then waits for the sign-in page.
    _endSession(notice: sessionRefusedNotice, stayOnLanding: _stage == _Stage.landing);
    // Clears the stored session; its "signed out" event finds the gate
    // already on the sign-in page and does nothing more.
    _auth!.signOut();
  }

  /// Makes [_state] hold [userId]'s data: loads it the first time, and swaps
  /// in a fresh state if another user's data is loaded.
  void _startFor(String userId) {
    if (_loadedFor == userId) return;
    if (_loadedFor != null) {
      final old = _state;
      _state = _newState();
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _loadedFor = userId;
    _state.load();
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
      // Nothing past the landing page may stay on screen. The user's own
      // sign-out goes to the landing page; a session that expired or was
      // ended elsewhere goes to sign-in, saying why.
      if (_stage != _Stage.landing && _stage != _Stage.signIn) {
        _endSession(notice: _signingOut ? null : sessionEndedNotice);
      }
    } else if (_loadedFor != null && session.userId != _loadedFor) {
      // A different account signed in elsewhere in this browser: drop the
      // last one's data rather than show it under the new session.
      _endSession();
    } else if (_stage == _Stage.signIn) {
      _goHome(session);
    }
  }

  void _goHome(AuthSession session) => setState(() {
        _startFor(session.userId);
        _stage = _Stage.home;
        _signInNotice = null;
      });

  /// Back to the landing page (or, with a [notice], to sign-in showing it)
  /// with a fresh [AppState], so whatever the last account had in memory is
  /// gone before anyone else signs in.
  void _endSession({String? notice, bool stayOnLanding = false}) {
    final old = _state;
    old.removeListener(_onStateChanged);
    setState(() {
      _state = _newState();
      if (_auth == null) _state.load();
      _loadedFor = null;
      _stage = notice == null || stayOnLanding ? _Stage.landing : _Stage.signIn;
      _signInNotice = notice;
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
    _signingOut = true;
    final AuthResult result;
    try {
      result = await _auth!.signOut();
    } finally {
      _signingOut = false;
    }
    if (result.isSuccess && mounted && _stage != _Stage.landing) _endSession();
    return result;
  }

  void _onEnter() => setState(() {
        // A session that is still valid (same tab, or restored after a
        // refresh) skips the login.
        final session = _auth?.currentSession;
        if (session != null) _startFor(session.userId);
        if (_signedIn) {
          _stage = _Stage.home;
        } else {
          _stage = _auth == null ? _Stage.mfa : _Stage.signIn;
        }
      });

  Widget _onboarding() => RiskOnboardingFlow(
        onComplete: (profile, islamicOnly, investor) {
          _state.completeOnboarding(profile, islamicOnly: islamicOnly, investor: investor);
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
              _Stage.landing => LandingPage(
                  key: const ValueKey('landing'),
                  onEnter: _onEnter,
                  // With sign-in the button leads to an account, not the demo.
                  enterLabel: _auth == null ? 'Open the demo' : 'Get started',
                  enterLabelCompact: _auth == null ? 'Demo' : 'Start',
                  accounts: _auth != null,
                ),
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
                  notice: _signInNotice,
                  onSignedIn: () {
                    final session = _auth?.currentSession;
                    if (_stage == _Stage.signIn && session != null) _goHome(session);
                  },
                  onBack: () => setState(() {
                    _stage = _Stage.landing;
                    _signInNotice = null;
                  }),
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
