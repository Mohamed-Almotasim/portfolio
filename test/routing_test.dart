import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/features/automation/automation_shell.dart';

import 'package:portfolio/features/landing/landing_page.dart';
import 'package:portfolio/features/not_found/not_found_page.dart';
import 'package:portfolio/shared/layout/app_shell.dart';
import 'package:portfolio/shared/layout/locale_transition_host.dart';
import 'package:portfolio/shared/layout/page_turn_effects.dart';
import 'package:portfolio/shared/layout/snapshot_transition.dart';

import 'helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('/ is the Flutter landing page in the Flutter shell', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byType(LandingPage), findsOneWidget);
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(AutomationShell), findsNothing);
  });

  testWidgets('/flutter redirects to /', (tester) async {
    final router = await pumpApp(tester, path: '/flutter');
    expect(router.state.uri.path, '/');
    expect(find.byType(LandingPage), findsOneWidget);
  });

  testWidgets('/automation uses the Automation shell only', (tester) async {
    await pumpApp(tester, path: '/automation');
    expect(find.byType(AutomationShell), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('unknown automation route 404s inside the Automation shell', (
    tester,
  ) async {
    await pumpApp(tester, path: '/automation/nope');
    expect(find.byType(AutomationShell), findsOneWidget);
    expect(find.text('No automation page at /automation/nope'), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('unknown route 404s inside the Flutter shell', (tester) async {
    await pumpApp(tester, path: '/nope');
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(NotFoundPage), findsOneWidget);
  });

  testWidgets('/automation/playground redirects to the lab', (tester) async {
    final router = await pumpApp(tester, path: '/automation/playground');
    expect(router.state.uri.path, '/automation');
    expect(find.byType(AutomationShell), findsOneWidget);
  });

  testWidgets('the selected language remains across both experiences', (
    tester,
  ) async {
    Future<void> waitForTransition() async {
      var sawOverlay = false;
      for (var i = 0; i < 30; i++) {
        final visible = find
            .byKey(SnapshotTransitionHost.overlayKey)
            .evaluate()
            .isNotEmpty;
        if (visible) sawOverlay = true;
        if (sawOverlay && !visible) {
          return;
        }
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(SnapshotTransitionHost.overlayKey), findsNothing);
    }

    final router = await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LocaleTransitionHost)),
    );
    container.read(localeProvider.notifier).set(const Locale('ar'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    await tester.tap(find.bySemanticsLabel('الانتقال إلى مختبر الأتمتة'));
    await tester.pump();
    await waitForTransition();
    expect(router.state.uri.path, '/automation');
    expect(container.read(localeProvider), const Locale('ar'));
    await tester.tap(find.bySemanticsLabel('الانتقال إلى هندسة Flutter'));
    await tester.pump();
    await waitForTransition();
    expect(router.state.uri.path, '/');
    expect(container.read(localeProvider), const Locale('ar'));
    expect(find.text('أعمال مختارة'), findsOneWidget);
  });

  experienceSwitching();

  testWidgets('old redirects still resolve', (tester) async {
    final router = await pumpApp(tester, path: '/ui-showcase');
    expect(router.state.uri.path, '/playground');
  });
}

void experienceSwitching() {
  Finder overlay() => find.byKey(SnapshotTransitionHost.overlayKey);
  Finder toLab() => find.bySemanticsLabel('Switch to Automation Laboratory');
  Finder toFlutter() => find.bySemanticsLabel('Switch to Flutter Engineering');

  SnapshotEffect? effect(WidgetTester tester) => tester
      .state<SnapshotTransitionHostState>(find.byType(SnapshotTransitionHost))
      .effect;

  // Long enough for either page turn to finish.
  Future<void> turn(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  group('switching experience', () {
    testWidgets('the Flutter page rolls away over the live laboratory', (
      tester,
    ) async {
      final router = await pumpApp(tester);
      await tester.tap(toLab());
      await tester.pump();
      // The destination is live underneath before anything is uncovered.
      expect(router.state.uri.path, '/automation');
      expect(effect(tester), isA<PageRollEffect>());
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(AutomationShell), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      expect(overlay(), findsOneWidget);
      // A second press while it runs does nothing.
      await tester.tap(toFlutter(), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 600));
      expect(router.state.uri.path, '/automation');
      await turn(tester);
      expect(overlay(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the bench turns over to Flutter, again and again', (
      tester,
    ) async {
      final router = await pumpApp(tester, path: '/automation');
      for (var i = 0; i < 3; i++) {
        await tester.tap(toFlutter());
        await tester.pump();
        expect(effect(tester), isA<PageFlipEffect>());
        await turn(tester);
        expect(router.state.uri.path, '/');
        expect(find.byType(LandingPage), findsOneWidget);
        expect(overlay(), findsNothing);

        await tester.tap(toLab());
        await tester.pump();
        expect(effect(tester), isA<PageRollEffect>());
        await turn(tester);
        expect(router.state.uri.path, '/automation');
        expect(overlay(), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion: a short crossfade instead of the turn', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final router = await pumpApp(tester);
      await tester.tap(toLab());
      await tester.pump();
      expect(effect(tester), isA<CrossfadeEffect>());
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(overlay(), findsNothing);
      expect(router.state.uri.path, '/automation');
    });

    testWidgets('keyboard: the corner is a focusable button', (tester) async {
      final router = await pumpApp(tester);
      final focus = Focus.of(
        tester.element(
          find
              .descendant(
                of: find.byKey(const Key('page-corner-control')),
                matching: find.byType(Listener),
              )
              .last,
        ),
      );
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await turn(tester);
      expect(router.state.uri.path, '/automation');
    });

    testWidgets('back returns to Flutter with nothing left on screen', (
      tester,
    ) async {
      final router = await pumpApp(tester);
      await tester.tap(toLab());
      await turn(tester);
      router.go('/');
      await settle(tester);
      expect(find.byType(LandingPage), findsOneWidget);
      expect(overlay(), findsNothing);
    });
  });
}
