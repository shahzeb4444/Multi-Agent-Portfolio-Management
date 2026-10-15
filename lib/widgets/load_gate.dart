import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// Shows [child] once `AppState` has loaded; until then a loading screen, and
/// if the load failed, the reason and a way to try again.
class LoadGate extends StatelessWidget {
  const LoadGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.palette;

    final Widget body = switch (app.loadState) {
      LoadState.ready => child,
      LoadState.loading => Column(
          key: const ValueKey('load-gate-loading'),
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: c.jade),
            ),
            const SizedBox(height: Insets.md),
            Text('Loading your portfolio', style: AppType.body(c.inkMuted, size: 13)),
          ],
        ),
      LoadState.error => ConstrainedBox(
          key: const ValueKey('load-gate-error'),
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Callout(
                tone: CalloutTone.danger,
                title: 'Your portfolio could not be loaded',
                text: 'Nothing on screen would be current, so nothing is shown. '
                    '${app.loadError ?? 'No reason was given.'}',
              ),
              const SizedBox(height: Insets.md),
              AppButton(
                label: 'Try again',
                tone: ButtonTone.primary,
                icon: Icons.refresh_rounded,
                onPressed: app.load,
              ),
            ],
          ),
        ),
    };

    if (app.loadState == LoadState.ready) return body;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(padding: const EdgeInsets.all(Insets.lg), child: body),
        ),
      ),
    );
  }
}

/// A dismissible notice for the last save that failed and was rolled back.
/// Renders nothing when there is no error.
class SaveErrorBanner extends StatelessWidget {
  const SaveErrorBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final message = app.saveError;
    if (message == null) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Insets.page(context).left,
        Insets.sm,
        Insets.page(context).right,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Callout(
              tone: CalloutTone.danger,
              title: 'Not saved',
              text: message,
              dense: true,
            ),
          ),
          const SizedBox(width: Insets.sm),
          AppButton(
            label: 'Dismiss',
            tone: ButtonTone.ghost,
            dense: true,
            onPressed: app.clearSaveError,
          ),
        ],
      ),
    );
  }
}
