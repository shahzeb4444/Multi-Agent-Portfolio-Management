import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../data/demo_data.dart';
import '../data/validation.dart';
import '../theme/app_theme.dart';
import '../theme/formatters.dart';
import 'common_widgets.dart';
import 'entry_form.dart';

/// "My rates" in Settings (D10): the user's own gold and silver price per
/// tola, USD/PKR and SBP policy rate. There is no live feed, so a rate left
/// empty uses the built-in sample and says so. Saving goes through
/// `AppState.saveRates`, which rolls back and reports a failed save.
class MyRatesPanel extends StatefulWidget {
  const MyRatesPanel({super.key});

  @override
  State<MyRatesPanel> createState() => _MyRatesPanelState();
}

class _MyRatesPanelState extends State<MyRatesPanel> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _gold, _silver, _usd, _policy;
  bool _busy = false;
  bool _saved = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = AppScope.read(context).effectiveRates;
    // Only the user's own rates fill the fields; a sample leaves it empty.
    String own(EffectiveRate x) => x.isSample ? '' : formatAmount(x.value);
    _gold = TextEditingController(text: own(r.goldPerTola));
    _silver = TextEditingController(text: own(r.silverPerTola));
    _usd = TextEditingController(text: own(r.usdPkr));
    _policy = TextEditingController(text: own(r.policyRate));
    for (final c in [_gold, _silver, _usd, _policy]) {
      c.addListener(_edited);
    }
  }

  void _edited() {
    if (_saved || _error != null) {
      setState(() {
        _saved = false;
        _error = null;
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_gold, _silver, _usd, _policy]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final app = AppScope.read(context);
    setState(() {
      _busy = true;
      _saved = false;
      _error = null;
    });
    final ok = await app.saveRates(
      goldPerTola: parseAmount(_gold.text),
      silverPerTola: parseAmount(_silver.text),
      usdPkr: parseAmount(_usd.text),
      policyRate: parseAmount(_policy.text.replaceAll('%', '')),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _saved = ok;
      _error = ok ? null : (app.saveError ?? 'Your rates were not saved.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final app = context.app;
    final r = app.effectiveRates;
    final updated = r.updatedAt;

    Widget field({
      required String key,
      required TextEditingController controller,
      required String label,
      required EffectiveRate rate,
      required String sample,
      required FormFieldValidator<String> validator,
    }) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EntryField(
              key: ValueKey('rate-$key'),
              controller: controller,
              label: label,
              number: true,
              help: 'Empty uses the sample: $sample.',
              validator: validator,
            ),
            const SizedBox(height: 6),
            RateSourceLabel(
              key: ValueKey('rate-$key-source'),
              sample: rate.isSample,
              updatedAt: updated,
            ),
          ],
        );

    return Panel(
      key: const ValueKey('my-rates-panel'),
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeading(
              title: 'My rates',
              eyebrow: 'Reference rates',
              subtitle: 'The prices behind your nisab, gold and foreign-currency figures. There '
                  'is no live feed: enter what your jeweller or bank quotes you. Leave a field '
                  'empty to use the sample rate.',
              size: 19,
            ),
            const SizedBox(height: Insets.md),
            FieldPair(
              first: field(
                key: 'gold',
                controller: _gold,
                label: 'Gold, PKR per tola',
                rate: r.goldPerTola,
                sample: Money.group(Rates.goldPerTola),
                validator: validateRatePrice,
              ),
              second: field(
                key: 'silver',
                controller: _silver,
                label: 'Silver, PKR per tola',
                rate: r.silverPerTola,
                sample: Money.group(Rates.silverPerTola),
                validator: validateRatePrice,
              ),
            ),
            const SizedBox(height: Insets.md),
            FieldPair(
              first: field(
                key: 'usd',
                controller: _usd,
                label: 'USD/PKR',
                rate: r.usdPkr,
                sample: formatAmount(Rates.usdPkr),
                validator: validateRatePrice,
              ),
              second: field(
                key: 'policy',
                controller: _policy,
                label: 'SBP policy rate, %',
                rate: r.policyRate,
                sample: '${formatAmount(Rates.policyRate)}%',
                validator: validatePolicyRate,
              ),
            ),
            const SizedBox(height: Insets.md),
            Wrap(
              spacing: Insets.md,
              runSpacing: Insets.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppButton(
                  key: const ValueKey('rates-save'),
                  label: _busy ? 'Saving…' : 'Save rates',
                  tone: ButtonTone.primary,
                  dense: true,
                  icon: Icons.check_rounded,
                  onPressed: _busy ? null : _save,
                ),
                Text(
                  updated == null ? 'Not set yet: every rate is a sample' : 'Last updated ${Dates.long(updated)}',
                  key: const ValueKey('rates-updated'),
                  style: AppType.body(c.inkFaint, size: 12),
                ),
                if (_saved)
                  Text(
                    'Saved',
                    key: const ValueKey('rates-saved'),
                    style: AppType.body(c.positive, size: 12, weight: FontWeight.w600),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: Insets.md),
              Callout(
                key: const ValueKey('rates-error'),
                tone: CalloutTone.danger,
                title: 'Not saved',
                text: '$_error The rates in use are the ones shown by the labels above.',
                dense: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
