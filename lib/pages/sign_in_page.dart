import 'package:flutter/material.dart';

import '../core/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/background_painter.dart';
import '../widgets/common_widgets.dart';
import '../widgets/nav_bar.dart';

/// ---------------------------------------------------------------------------
/// Email and password sign-in, used only when the app runs against Supabase
/// (D5). Demo mode keeps the fake MFA screen instead.
///
/// The page only talks to an [AuthService]; it never decides where to go next.
/// [onSignedIn] fires when a call produced a session, and the gate in main.dart
/// also follows the service's session stream.
/// ---------------------------------------------------------------------------
class SignInPage extends StatefulWidget {
  const SignInPage({
    super.key,
    required this.auth,
    required this.onSignedIn,
    this.onBack,
    this.notice,
  });

  final AuthService auth;
  final VoidCallback onSignedIn;
  final VoidCallback? onBack;

  /// Shown above the form on arrival, e.g. why the last session ended.
  final String? notice;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

enum _Mode { signIn, create }

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  bool _submitted = false;
  bool _obscure = true;
  String? _error;
  String? _notice;

  /// Why the last session ended; cleared once the user tries again.
  late String? _sessionNotice = widget.notice;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Supabase's default minimum. A stricter project rule comes back from the
  /// server as a weak-password error and is shown as such.
  static const _minPassword = 6;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validateEmail(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(s)) return 'That does not look like an email address.';
    return null;
  }

  String? _validatePassword(String? v) {
    final s = v ?? '';
    if (s.isEmpty) return 'Enter your password.';
    if (_mode == _Mode.create && s.length < _minPassword) {
      return 'Use at least $_minPassword characters.';
    }
    return null;
  }

  void _setMode(_Mode m) {
    if (_busy || m == _mode) return;
    setState(() {
      _mode = m;
      _error = null;
      _notice = null;
    });
    if (_submitted) _form.currentState?.validate();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _submitted = true;
      _error = null;
      _notice = null;
      _sessionNotice = null;
    });
    if (!(_form.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    final email = _email.text.trim();
    final password = _password.text;
    final result = _mode == _Mode.signIn
        ? await widget.auth.signIn(email: email, password: password)
        : await widget.auth.signUp(email: email, password: password);
    if (!mounted) return;

    switch (result.outcome) {
      case AuthOutcome.success:
        setState(() => _busy = false);
        widget.onSignedIn();
      case AuthOutcome.needsConfirmation:
        // The account exists but cannot sign in until the link is opened, so
        // the next thing the user does here is sign in.
        _password.clear();
        setState(() {
          _busy = false;
          _submitted = false;
          _mode = _Mode.signIn;
          _notice = result.message;
        });
      case AuthOutcome.failure:
        setState(() {
          _busy = false;
          _error = result.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final creating = _mode == _Mode.create;

    // Like the MFA stage this sits directly under MaterialApp, so the text
    // fields need their own Material ancestor.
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
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: Wordmark(size: 19)),
                        const SizedBox(height: 30),
                        Panel(
                          padding: const EdgeInsets.all(Insets.lg),
                          child: Form(
                            key: _form,
                            autovalidateMode: _submitted
                                ? AutovalidateMode.onUserInteraction
                                : AutovalidateMode.disabled,
                            child: AutofillGroup(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.lock_outline_rounded, size: 15, color: c.jade),
                                      const SizedBox(width: 8),
                                      const Eyebrow('Your account'),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    creating ? 'Create your Mizan account' : 'Welcome back',
                                    style: AppType.title(c.ink, size: 21),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    creating
                                        ? 'An email and a password. Nothing else is asked for.'
                                        : 'Sign in with the email and password you registered.',
                                    style: AppType.body(c.inkFaint, size: 12.5, height: 1.5),
                                  ),
                                  const SizedBox(height: Insets.md),
                                  Segmented<_Mode>(
                                    value: _mode,
                                    options: _Mode.values,
                                    expand: true,
                                    dense: true,
                                    labels: (m) => m == _Mode.signIn ? 'Sign in' : 'Create account',
                                    onChanged: _setMode,
                                  ),
                                  const SizedBox(height: Insets.md),
                                  _Field(
                                    key: const ValueKey('sign-in-email'),
                                    controller: _email,
                                    label: 'Email',
                                    enabled: !_busy,
                                    keyboardType: TextInputType.emailAddress,
                                    autofillHints: const [AutofillHints.email],
                                    textInputAction: TextInputAction.next,
                                    validator: _validateEmail,
                                  ),
                                  const SizedBox(height: Insets.sm),
                                  _Field(
                                    key: const ValueKey('sign-in-password'),
                                    controller: _password,
                                    label: 'Password',
                                    enabled: !_busy,
                                    obscure: _obscure,
                                    autofillHints: [
                                      creating ? AutofillHints.newPassword : AutofillHints.password,
                                    ],
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _submit(),
                                    validator: _validatePassword,
                                    suffix: IconButton(
                                      tooltip: _obscure ? 'Show password' : 'Hide password',
                                      icon: Icon(
                                        _obscure
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 17,
                                        color: c.inkFaint,
                                      ),
                                      onPressed: () => setState(() => _obscure = !_obscure),
                                    ),
                                  ),
                                  if (_error != null) ...[
                                    const SizedBox(height: Insets.md),
                                    Callout(
                                      key: const ValueKey('sign-in-error'),
                                      tone: CalloutTone.danger,
                                      title: creating
                                          ? 'Account not created'
                                          : 'Could not sign you in',
                                      text: _error!,
                                      dense: true,
                                    ),
                                  ],
                                  if (_sessionNotice != null) ...[
                                    const SizedBox(height: Insets.md),
                                    Callout(
                                      key: const ValueKey('session-notice'),
                                      tone: CalloutTone.warn,
                                      title: 'Signed out',
                                      text: _sessionNotice!,
                                      dense: true,
                                    ),
                                  ],
                                  if (_notice != null) ...[
                                    const SizedBox(height: Insets.md),
                                    Callout(
                                      key: const ValueKey('sign-in-notice'),
                                      tone: CalloutTone.good,
                                      title: 'Almost there',
                                      text: _notice!,
                                      dense: true,
                                    ),
                                  ],
                                  const SizedBox(height: Insets.md),
                                  if (_busy)
                                    Row(
                                      key: const ValueKey('sign-in-busy'),
                                      children: [
                                        SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.8,
                                            color: c.jade,
                                          ),
                                        ),
                                        const SizedBox(width: 9),
                                        Text(
                                          creating ? 'Creating your account…' : 'Signing in…',
                                          style: AppType.body(c.inkFaint, size: 12),
                                        ),
                                      ],
                                    )
                                  else
                                    AppButton(
                                      label: creating ? 'Create my account' : 'Sign in to Mizan',
                                      tone: ButtonTone.primary,
                                      icon: Icons.arrow_forward_rounded,
                                      expand: true,
                                      onPressed: _submit,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (widget.onBack != null) ...[
                          const SizedBox(height: Insets.md),
                          Center(
                            child: AppButton(
                              label: 'Back to the landing page',
                              tone: ButtonTone.ghost,
                              dense: true,
                              icon: Icons.arrow_back_rounded,
                              onPressed: _busy ? null : widget.onBack,
                            ),
                          ),
                        ],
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
}

/// A labelled text field in the app's input style (same borders as the MFA
/// code boxes), with its validation message underneath.
class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.enabled = true,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final bool enabled;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(Corners.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.body(c.ink, size: 12.5, weight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          validator: validator,
          style: AppType.body(c.ink, size: 14),
          cursorColor: c.jade,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.surfaceSunken,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            suffixIcon: suffix,
            errorStyle: AppType.body(c.negative, size: 11.5, height: 1.3),
            errorMaxLines: 2,
            border: border(c.border),
            enabledBorder: border(c.border),
            disabledBorder: border(c.hairline),
            focusedBorder: border(c.jade, 2),
            errorBorder: border(c.negative),
            focusedErrorBorder: border(c.negative, 2),
          ),
        ),
      ],
    );
  }
}
