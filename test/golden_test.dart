@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:portfolio_app/app/app_shell.dart';
import 'package:portfolio_app/core/app_state.dart';
import 'package:portfolio_app/pages/landing_page.dart';
import 'package:portfolio_app/theme/app_theme.dart';
import 'package:portfolio_app/widgets/nav_bar.dart';

/// Reference renders.
///
/// These are not assertions about pixels — the test environment has none of the
/// app's webfonts, so the type is a fallback. They exist so the composition,
/// colour balance and density of every screen can be looked at without a
/// browser. Regenerate with:
///
///     flutter test test/golden_test.dart --update-goldens

Future<void> _shot(
  WidgetTester tester,
  Widget home,
  String name, {
  Size size = const Size(1440, 1000),
  AppBrightness brightness = AppBrightness.dark,
  Future<void> Function(WidgetTester)? after,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final palette = brightness == AppBrightness.dark ? AppPalette.dark : AppPalette.light;

  await tester.pumpWidget(
    AppTheme(
      palette: palette,
      // Reduce motion so every render is deterministic and fully settled.
      prefs: AppPrefs(brightness: brightness, reduceMotion: true),
      setPrefs: (_) {},
      child: AppScope(
        state: AppState(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildMaterialTheme(palette),
          home: home,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 900));
  if (after != null) await after(tester);

  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  testWidgets('landing dark', (t) async {
    await _shot(t, LandingPage(onEnter: () {}), 'landing-dark');
  });

  testWidgets('landing light', (t) async {
    await _shot(t, LandingPage(onEnter: () {}), 'landing-light',
        brightness: AppBrightness.light);
  });

  testWidgets('overview dark', (t) async {
    await _shot(t, const AppShell(), 'overview-dark');
  });

  testWidgets('overview light', (t) async {
    await _shot(t, const AppShell(), 'overview-light', brightness: AppBrightness.light);
  });

  testWidgets('inbox dark', (t) async {
    await _shot(t, const AppShell(initial: Destination.inbox), 'inbox-dark');
  });

  testWidgets('portfolio dark', (t) async {
    await _shot(t, const AppShell(initial: Destination.portfolio), 'portfolio-dark');
  });

  testWidgets('agents answer', (t) async {
    await _shot(t, const AppShell(initial: Destination.agents), 'agents-answer');
  });

  testWidgets('agents faithfulness lab', (t) async {
    await _shot(
      t,
      const AppShell(initial: Destination.agents),
      'agents-faithfulness',
      after: (t) async {
        final technical = find.text('Technical').first;
        await t.ensureVisible(technical);
        await t.pump();
        await t.tap(technical);
        await t.pumpAndSettle();
        final faithfulnessTab = find.text('Faithfulness lab').first;
        await t.ensureVisible(faithfulnessTab);
        await t.pump();
        await t.tap(faithfulnessTab);
        await t.pumpAndSettle();
        final runAll = find.textContaining('Run all').first;
        await t.ensureVisible(runAll);
        await t.pump(const Duration(milliseconds: 200));
        await t.tap(runAll);
        await t.pump(const Duration(milliseconds: 900));
        await t.pump(const Duration(milliseconds: 900));
      },
    );
  });

  testWidgets('zakat light', (t) async {
    await _shot(t, const AppShell(initial: Destination.zakat), 'zakat-light',
        brightness: AppBrightness.light);
  });

  testWidgets('goals dark', (t) async {
    await _shot(t, const AppShell(initial: Destination.goals), 'goals-dark');
  });

  testWidgets('phone overview', (t) async {
    await _shot(t, const AppShell(), 'phone-overview', size: const Size(390, 844));
  });

  testWidgets('phone inbox', (t) async {
    await _shot(t, const AppShell(initial: Destination.inbox), 'phone-inbox',
        size: const Size(390, 844));
  });
}
