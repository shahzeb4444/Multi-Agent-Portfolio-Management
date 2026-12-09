import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/demo_data.dart' show kToday;
import '../data/validation.dart' show formatDay;
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';

/// ---------------------------------------------------------------------------
/// "Load PSX demo stocks" (plan F1, D21): the seven demo equities with their
/// fixed quantities, each price shown with its date and source before
/// anything is added. A price the debate service could not give is the demo
/// data's, labelled "Demo price" with the reason.
/// ---------------------------------------------------------------------------

class PsxDemoPreview extends StatelessWidget {
  const PsxDemoPreview({super.key, required this.onAdded, required this.onBack});

  final VoidCallback onAdded;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.palette;
    final stocks = app.psxDemoStocks;
    final loading = app.psxDemoState == LookupState.loading;
    final total = stocks.fold<double>(0, (a, s) => a + s.value);
    final demoPriced = stocks.where((s) => !s.fromBackend).length;

    return Panel(
      key: const ValueKey('psx-demo-preview'),
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('PSX demo stocks'),
          const SizedBox(height: 8),
          Text('Seven KSE-100 stocks to try the app with', style: AppType.title(c.ink, size: 20)),
          const SizedBox(height: 6),
          Text(
            'Fixed demo quantities, not a recommendation and not bought. They are added to your account as holdings '
            'so the portfolio, zakat and agent pages have something to work on. Delete them any time.',
            style: AppType.body(c.inkFaint, size: 12.5, height: 1.5),
          ),
          const SizedBox(height: Insets.md),
          if (loading)
            Row(
              key: const ValueKey('psx-demo-loading'),
              children: [
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: c.jade)),
                const SizedBox(width: 10),
                Expanded(child: Text('Fetching dated prices…', style: AppType.body(c.inkMuted, size: 12.5))),
              ],
            )
          else if (stocks.isEmpty)
            Callout(
              key: const ValueKey('psx-demo-empty'),
              text: 'Your account already holds all seven PSX demo stocks, so there is nothing to add.',
            )
          else ...[
            if (demoPriced > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Callout(
                  key: const ValueKey('psx-demo-fallback'),
                  tone: CalloutTone.warn,
                  title: '$demoPriced of ${stocks.length} at demo prices',
                  text: 'These prices come from Mizan\'s sample data, dated ${Dates.long(kToday)}, not from the market. '
                      'They are labelled "Demo price" in your portfolio.',
                ),
              ),
            for (final (i, s) in stocks.indexed) ...[
              if (i > 0) Divider(height: 20, color: c.hairline),
              Column(
                key: ValueKey('psx-demo-${s.ticker}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(s.ticker, style: AppType.title(c.ink, size: 15)),
                      Text(s.name, style: AppType.body(c.inkMuted, size: 12)),
                      if (!s.fromBackend) Tag('Demo price', color: c.caution, dense: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${Money.group(s.quantity)} shares × PKR ${Money.exact(s.price)} = PKR ${Money.exact(s.value)}. '
                    'Close of ${formatDay(s.priceDate)}, ${s.source}.',
                    style: AppType.body(c.ink, size: 12, height: 1.45),
                  ),
                  if (s.fallbackReason != null)
                    Text(s.fallbackReason!, style: AppType.body(c.inkFaint, size: 11.5, height: 1.4)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            DetailRow(label: 'Total', value: 'PKR ${Money.exact(total)}'),
          ],
          if (app.saveError != null) ...[
            const SizedBox(height: 10),
            Callout(key: const ValueKey('psx-demo-error'), tone: CalloutTone.danger, title: 'Not saved', text: app.saveError!),
          ],
          const SizedBox(height: Insets.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                key: const ValueKey('psx-demo-back'),
                label: 'Back',
                tone: ButtonTone.ghost,
                icon: Icons.arrow_back_rounded,
                onPressed: onBack,
              ),
              AppButton(
                key: const ValueKey('psx-demo-add'),
                label: 'Add ${stocks.length} stocks',
                tone: ButtonTone.primary,
                icon: Icons.add_rounded,
                onPressed: loading || stocks.isEmpty
                    ? null
                    : () async {
                        if (await AppScope.read(context).addPsxDemoStocks()) onAdded();
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
