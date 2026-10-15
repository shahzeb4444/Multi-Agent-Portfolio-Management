import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/demo_data.dart';
import '../theme/app_theme.dart';
import '../widgets/background_painter.dart';
import '../widgets/common_widgets.dart';
import '../widgets/nav_bar.dart';

/// ---------------------------------------------------------------------------
/// Multi-factor verification.
///
/// A Pakistani banking app that skipped this step wouldn't clear its own
/// regulator, so a portfolio manager pretending to be one shouldn't skip it
/// either. Demo data throughout — the code is fixed and shown on screen, and
/// the fingerprint scan is mimed — but the flow is the real shape: a masked
/// channel, a one-time code, a timed resend, and a biometric fallback.
/// ---------------------------------------------------------------------------

const String _demoCode = '123456';

class MfaVerification extends StatefulWidget {
  const MfaVerification({super.key, required this.onVerified});

  final VoidCallback onVerified;

  @override
  State<MfaVerification> createState() => _MfaVerificationState();
}

enum _MfaStage { sending, code, biometric }

class _MfaVerificationState extends State<MfaVerification> {
  _MfaStage _stage = _MfaStage.sending;
  final List<TextEditingController> _digits = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _nodes = List.generate(6, (_) => FocusNode());
  Timer? _resendTimer;
  int _secondsLeft = 30;
  String? _error;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    // Every OTP screen has this beat — a brief "sending" state before the
    // entry appears, which is also what makes the entry feel like it arrived
    // rather than always having been there.
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _stage = _MfaStage.code);
      _startResendTimer();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nodes.first.requestFocus();
      });
    });
  }

  void _startResendTimer() {
    _secondsLeft = 30;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final c in _digits) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _entered => _digits.map((c) => c.text).join();

  void _onDigitChanged(int i, String v) {
    if (v.isNotEmpty && i < 5) _nodes[i + 1].requestFocus();
    if (_error != null) setState(() => _error = null);
    if (_entered.length == 6) _verify();
  }

  Future<void> _verify() async {
    if (_verifying) return;
    setState(() => _verifying = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    if (_entered == _demoCode) {
      widget.onVerified();
      return;
    }
    setState(() {
      _verifying = false;
      _error = 'That code doesn\'t match. This is a demo — try $_demoCode.';
    });
    for (final c in _digits) {
      c.clear();
    }
    _nodes.first.requestFocus();
  }

  void _resend() {
    for (final c in _digits) {
      c.clear();
    }
    setState(() => _error = null);
    _nodes.first.requestFocus();
    _startResendTimer();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    // This stage sits directly under MaterialApp with no Scaffold in between
    // (unlike everything inside AppShell), so the OTP TextField needs its own
    // Material ancestor for cursor/selection painting.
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
                        AnimatedSwitcher(
                          duration: context.motion(Motion.quick),
                          child: switch (_stage) {
                            _MfaStage.sending =>
                              const _SendingCard(key: ValueKey('mfa-sending')),
                            _MfaStage.code => _CodeCard(
                                key: const ValueKey('mfa-code'),
                                digits: _digits,
                                nodes: _nodes,
                                onChanged: _onDigitChanged,
                                secondsLeft: _secondsLeft,
                                onResend: _secondsLeft == 0 ? _resend : null,
                                onBiometric: () =>
                                    setState(() => _stage = _MfaStage.biometric),
                                error: _error,
                                verifying: _verifying,
                              ),
                            _MfaStage.biometric => _BiometricCard(
                                key: const ValueKey('mfa-biometric'),
                                onBack: () => setState(() => _stage = _MfaStage.code),
                                onVerified: widget.onVerified,
                              ),
                          },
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
}

class _SendingCard extends StatelessWidget {
  const _SendingCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      padding: const EdgeInsets.all(Insets.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.jade),
          ),
          const SizedBox(height: Insets.md),
          Text(
            'Sending a verification code to ${Persona.phoneMasked}…',
            textAlign: TextAlign.center,
            style: AppType.body(c.inkMuted, size: 13, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    super.key,
    required this.digits,
    required this.nodes,
    required this.onChanged,
    required this.secondsLeft,
    required this.onResend,
    required this.onBiometric,
    required this.error,
    required this.verifying,
  });

  final List<TextEditingController> digits;
  final List<FocusNode> nodes;
  final void Function(int, String) onChanged;
  final int secondsLeft;
  final VoidCallback? onResend;
  final VoidCallback onBiometric;
  final String? error;
  final bool verifying;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final borderColor = error != null ? c.negative : c.border;

    return Panel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 15, color: c.jade),
              const SizedBox(width: 8),
              const Eyebrow('Verify it\'s you'),
            ],
          ),
          const SizedBox(height: 12),
          Text('Enter the code we sent', style: AppType.title(c.ink, size: 21)),
          const SizedBox(height: 6),
          Text(
            'A 6-digit code was sent by SMS to ${Persona.phoneMasked}.',
            style: AppType.body(c.inkFaint, size: 12.5, height: 1.5),
          ),
          const SizedBox(height: Insets.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 6; i++)
                SizedBox(
                  width: 44,
                  height: 54,
                  child: TextField(
                    controller: digits[i],
                    focusNode: nodes[i],
                    enabled: !verifying,
                    autofocus: false,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    maxLength: 1,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppType.number(c.ink, size: 20),
                    cursorColor: c.jade,
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: c.surfaceSunken,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Corners.md),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Corners.md),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Corners.md),
                        borderSide: BorderSide(color: c.jade, width: 2),
                      ),
                    ),
                    onChanged: (v) => onChanged(i, v),
                  ),
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: AppType.body(c.negative, size: 12, height: 1.4)),
          ],
          const SizedBox(height: Insets.md),
          Row(
            children: [
              if (verifying) ...[
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(strokeWidth: 1.8, color: c.jade),
                ),
                const SizedBox(width: 9),
                Text('Verifying…', style: AppType.body(c.inkFaint, size: 12)),
              ] else
                Expanded(
                  child: Text(
                    secondsLeft > 0 ? 'Resend code in ${secondsLeft}s' : 'Didn\'t get it?',
                    style: AppType.body(c.inkFaint, size: 12),
                  ),
                ),
              if (!verifying && onResend != null)
                AppButton(
                  label: 'Resend code',
                  tone: ButtonTone.ghost,
                  dense: true,
                  onPressed: onResend,
                ),
            ],
          ),
          const SizedBox(height: Insets.md),
          const Hairline(),
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Icon(Icons.fingerprint_rounded, size: 17, color: c.lapis),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Or verify with your fingerprint or face',
                  style: AppType.body(c.inkMuted, size: 12.5),
                ),
              ),
              AppButton(
                label: 'Use biometrics',
                tone: ButtonTone.secondary,
                dense: true,
                onPressed: onBiometric,
              ),
            ],
          ),
          const SizedBox(height: Insets.md),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(Corners.md),
              border: Border.all(color: c.hairline),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 13, color: c.inkFaint),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Demo mode — the code is $_demoCode.',
                    style: AppType.body(c.inkFaint, size: 11, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Mimed rather than modeled — this proof of concept has no device sensor to
/// call, so it shows the shape of a biometric prompt (scan, confirm, proceed)
/// and resolves it on a timer instead of a real fingerprint or Face ID read.
class _BiometricCard extends StatefulWidget {
  const _BiometricCard({super.key, required this.onBack, required this.onVerified});

  final VoidCallback onBack;
  final VoidCallback onVerified;

  @override
  State<_BiometricCard> createState() => _BiometricCardState();
}

class _BiometricCardState extends State<_BiometricCard> {
  bool _scanned = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _scanned = true);
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) widget.onVerified();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Panel(
      padding: const EdgeInsets.all(Insets.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: _scanned ? c.jadeSoft : c.surfaceSunken,
              shape: BoxShape.circle,
              border: Border.all(color: _scanned ? c.jade : c.border, width: 2),
            ),
            alignment: Alignment.center,
            child: Icon(
              _scanned ? Icons.check_rounded : Icons.fingerprint_rounded,
              size: 40,
              color: _scanned ? c.jade : c.inkMuted,
            ),
          ),
          const SizedBox(height: Insets.lg),
          Text(
            _scanned ? 'Verified' : 'Hold to scan…',
            style: AppType.body(c.ink, size: 14, weight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Simulated for this demo — a real device would use its own '
            'fingerprint or Face ID sensor here.',
            textAlign: TextAlign.center,
            style: AppType.body(c.inkFaint, size: 11.5, height: 1.5),
          ),
          const SizedBox(height: Insets.lg),
          AppButton(
            label: 'Use a code instead',
            tone: ButtonTone.ghost,
            dense: true,
            onPressed: widget.onBack,
          ),
        ],
      ),
    );
  }
}
