import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/content/automation_projects.dart';
import 'package:portfolio/core/state/automation_projects_provider.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/core/theme/app_typography.dart';
import 'package:portfolio/features/automation/automation_home_page.dart';
import 'package:portfolio/features/automation/automation_pages.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/automate_timings.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';
import 'package:portfolio/features/automation/lab/lab_widgets.dart';
import 'package:portfolio/features/automation/lab/race_stage.dart';
import 'package:portfolio/features/automation/lab/site_sequence.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';
import 'package:portfolio/shared/layout/inspectable.dart';
import 'package:portfolio/shared/layout/transition_region.dart';

import 'helpers/pump_app.dart';

class _Arabic extends LocaleNotifier {
  @override
  Locale build() => const Locale('ar');
}

void main() {
  setUpAll(loadAppFonts);

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(AutomationPage)));

  LabState lab(WidgetTester tester) =>
      container(tester).read(labControllerProvider);

  LabController race(WidgetTester tester) =>
      container(tester).read(labControllerProvider.notifier);

  StageState stage(WidgetTester tester) =>
      container(tester).read(stageControllerProvider);

  SiteSequenceState seq(WidgetTester tester) =>
      container(tester).read(siteSequenceProvider);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pump();
  }

  /// Lets real (test) time pass in frame-sized steps, so the race ticker
  /// and the sequence's timers run as they would in a browser.
  Future<void> run(WidgetTester tester, Duration total) async {
    const step = Duration(milliseconds: 100);
    for (var t = Duration.zero; t < total; t += step) {
      await tester.pump(step);
    }
  }

  /// Runs until [done] holds, at most [limit].
  Future<void> until(
    WidgetTester tester,
    bool Function() done, {
    Duration limit = const Duration(seconds: 40),
  }) async {
    const step = Duration(milliseconds: 100);
    for (var t = Duration.zero; t < limit && !done(); t += step) {
      await tester.pump(step);
    }
    expect(done(), isTrue, reason: 'condition not met within $limit');
  }

  void reduceMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Rect panelRect(WidgetTester tester, StagePanel p) =>
      tester.getRect(find.byKey(Key('stage-panel-${p.name}')));

  bool onScreen(WidgetTester tester, StagePanel p) {
    final r = panelRect(tester, p);
    final screen = Offset.zero & tester.view.physicalSize;
    return screen.contains(r.center);
  }

  group('the bench', () {
    testWidgets('first screen: the board, the console, the tools at rest and '
        'the fixtures; nothing open, no navbar', (tester) async {
      await pumpApp(tester, path: '/automation');
      expect(find.byType(RaceStage), findsOneWidget);
      expect(find.text('Race'), findsOneWidget);
      expect(find.text('Automate it'), findsOneWidget);
      expect(find.text('At the starting line'), findsNWidgets(2));
      expect(find.bySemanticsLabel('Time 0 units'), findsOneWidget);
      expect(lab(tester).workflow.isBaseline, isTrue, reason: 'baseline');
      expect(stage(tester).panel, isNull);
      for (final p in StagePanel.values) {
        expect(onScreen(tester, p), isFalse, reason: '$p waits off screen');
      }
      for (final key in [
        'tab-process',
        'tab-results',
        'tab-projects',
        'nameplate',
        'lamp-chain',
        'contact-tag',
        'page-corner',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      // Everything that matters is in the first desktop viewport.
      for (final key in ['start-experiment', 'automate-it', 'contact-tag']) {
        final r = tester.getRect(find.byKey(Key(key)));
        expect(r.bottom, lessThanOrEqualTo(900), reason: key);
      }
      expect(find.byKey(const Key('automation-hire-me')), findsNothing);
      expect(find.byType(Inspectable), findsNothing);
    });

    testWidgets('the laboratory has its own theme, not the Flutter one', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      final theme = Theme.of(tester.element(find.byType(AutomationPage)));
      expect(theme.extension<LabTokens>(), isNotNull);
      expect(theme.scaffoldBackgroundColor, LabTokens.light.ground);
      for (final style in [
        theme.textTheme.headlineLarge,
        theme.textTheme.displayLarge,
      ]) {
        expect(style!.fontFamily, isNot(AppTypography.displayFamily));
      }
    });

    testWidgets('nothing moves while the vans wait', (tester) async {
      await pumpApp(tester, path: '/automation');
      await tester.pump(const Duration(seconds: 2));
      expect(tester.hasRunningAnimations, isFalse);
      expect(lab(tester).elapsed, 0);
    });

    testWidgets('the lamp chain switches the theme, and says so', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      Brightness brightness() =>
          Theme.of(tester.element(find.byType(AutomationPage))).brightness;
      final before = brightness();
      expect(find.bySemanticsLabel(RegExp('^Desk lamp: ')), findsOneWidget);
      await tap(tester, find.byKey(const Key('lamp-chain')));
      await settle(tester);
      expect(brightness(), isNot(before));
      final dark = Theme.of(tester.element(find.byType(AutomationPage)));
      expect(
        dark.extension<LabTokens>()!.night,
        brightness() == Brightness.dark,
      );
    });

    testWidgets('the brass tag opens the contact card; elsewhere it opens '
        'the contact page', (tester) async {
      final router = await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const Key('contact-tag')));
      await settle(tester);
      expect(stage(tester).panel, StagePanel.contact);
      expect(find.byType(AutomationContactActions), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Hire me')), findsOneWidget);

      router.go('/automation/contact');
      await settle(tester);
      router.go('/automation/nothing-here');
      await settle(tester);
      await tester.tap(find.byKey(const Key('contact-tag')));
      await settle(tester);
      expect(router.state.uri.path, '/automation/contact');
    });

    testWidgets('the portal: the bench page corner goes to Flutter, the '
        'Flutter page corner comes back', (tester) async {
      final router = await pumpApp(tester, path: '/automation');
      expect(find.bySemanticsLabel('Switch to Flutter Engineering'), findsOne);
      await tester.tap(find.byKey(const Key('page-corner-control')));
      await settle(tester);
      await settle(tester); // the page turn runs 1.5 s
      expect(router.state.uri.path, '/');
      await tester.tap(
        find.bySemanticsLabel('Switch to Automation Laboratory'),
      );
      await settle(tester);
      expect(router.state.uri.path, '/automation');
    });

    testWidgets('the Flutter portal shows through underlying content at rest '
        'and becomes solid on focus', (tester) async {
      await pumpApp(tester);
      final artwork = find.byKey(const Key('page-corner-artwork'));
      expect(tester.widget<AnimatedOpacity>(artwork).opacity, 0.72);

      final control = find.byKey(const Key('page-corner-control'));
      final pointer = tester.getCenter(control);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: pointer);
      await mouse.moveTo(pointer);
      await tester.pump();

      expect(tester.widget<AnimatedOpacity>(artwork).opacity, 1);
      await mouse.removePointer();
    });

    testWidgets('Flutter side: the page corner is reachable on a small phone', (
      tester,
    ) async {
      final router = await pumpApp(tester, size: const Size(320, 800));
      await tester.tap(
        find.bySemanticsLabel('Switch to Automation Laboratory'),
      );
      await settle(tester);
      expect(router.state.uri.path, '/automation');
    });
  });

  group('the race', () {
    testWidgets('baseline race: both vans run the same process and tie', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const Key('start-experiment')));
      expect(lab(tester).phase, LabPhase.running);
      await run(tester, const Duration(seconds: 2));
      expect(find.text('At the starting line'), findsNothing);
      await run(tester, const Duration(seconds: 8));
      final result = lab(tester).lastResult!;
      expect(result.manualTotal, result.workflowTotal);
      expect(
        find.text('A tie: ${result.manualTotal} units each.'),
        findsWidgets,
      );
      expect(find.text('Race again'), findsOneWidget);
      expect(seq(tester).phase, SitePhase.idle, reason: 'race alone');
    });

    testWidgets('each tool comes in from its own side; the board makes room', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      const size = Size(1280, 900);
      final full = tester.getRect(find.byType(RaceStage));

      await tap(tester, find.byKey(const Key('tab-process')));
      await settle(tester);
      final process = panelRect(tester, StagePanel.process);
      expect(process.center.dx, lessThan(size.width / 2));
      expect(
        tester.getRect(find.byType(RaceStage)).left,
        greaterThan(process.right),
      );

      await tap(tester, find.byKey(const Key('tab-results')));
      await settle(tester);
      final results = panelRect(tester, StagePanel.results);
      expect(results.center.dx, greaterThan(size.width / 2));
      expect(
        tester.getRect(find.byType(RaceStage)).right,
        lessThan(results.left),
      );
      expect(onScreen(tester, StagePanel.process), isFalse);
      expect(find.text('Race first.'), findsOneWidget);

      await tap(tester, find.byKey(const Key('tab-projects')));
      await settle(tester);
      final projects = panelRect(tester, StagePanel.projects);
      expect(projects.center.dy, greaterThan(size.height / 2));
      expect(
        tester.getRect(find.byType(RaceStage)).bottom,
        lessThan(projects.top),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(stage(tester).panel, isNull);
      expect(tester.getRect(find.byType(RaceStage)), full);
    });

    testWidgets('editing the blueprint is what car B races, missing wires '
        'included; the board shows the same hand-overs', (tester) async {
      await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const Key('tab-process')));
      await settle(tester);

      final before = totalOf(race(tester).workflowPlan);
      await tap(tester, find.byKey(const ValueKey('mode-order-automated')));
      await tap(tester, find.byKey(const ValueKey('mode-payment-automated')));
      final modesOnly = totalOf(race(tester).workflowPlan);
      expect(modesOnly, before - (6 - 1) - (5 - 1), reason: 'work, not waits');
      final orderToPayment = race(tester).process.connections.first;
      expect(
        wireStateOf(lab(tester).workflow, orderToPayment),
        WireState.missing,
        reason: 'board: two unplugged ends; graph: not wired',
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('wire-order-payment')),
      );
      await tap(tester, find.byKey(const ValueKey('wire-order-payment')));
      expect(
        wireStateOf(lab(tester).workflow, orderToPayment),
        WireState.flowing,
      );
      expect(totalOf(race(tester).workflowPlan), modesOnly - SimCosts.handover);

      await tap(tester, find.byKey(const Key('start-experiment')));
      await run(tester, const Duration(seconds: 10));
      final result = lab(tester).lastResult!;
      expect(result.workflowTotal, lessThan(result.manualTotal));

      // The race's own wiring, from the blueprint: independent of the
      // website-wide sequence.
      race(tester).reset();
      await tester.pump();
      await tap(tester, find.byKey(const Key('process-auto')));
      expect(lab(tester).phase, LabPhase.automating);
      expect(seq(tester).phase, SitePhase.idle);
      await run(tester, const Duration(seconds: 5));
      expect(lab(tester).phase, LabPhase.ready);

      await tester.ensureVisible(
        find.byKey(const ValueKey('wire-approval-courier')),
      );
      await tap(tester, find.byKey(const ValueKey('wire-approval-courier')));
      final waits = race(
        tester,
      ).workflowPlan.where((l) => l.kind == LegKind.handover);
      expect(waits.map((l) => l.taskId), ['courier']);
      expect(find.text('not wired: B waits'), findsOneWidget);

      await tap(tester, find.byKey(const Key('process-reset')));
      expect(lab(tester).workflow.isBaseline, isTrue);
    });

    testWidgets('pressing a checkpoint on the board opens its node', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const ValueKey('checkpoint-courier')));
      await settle(tester);
      expect(stage(tester).panel, StagePanel.process);
      expect(lab(tester).selectedTaskId, 'courier');
    });

    testWidgets('the receipt prints the real result and the run before it', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      race(tester)
        ..automateIt(instant: true)
        ..start()
        ..finishNow();
      race(tester)
        ..reset()
        ..start()
        ..finishNow();
      await tap(tester, find.byKey(const Key('tab-results')));
      await settle(tester);
      final r = lab(tester).lastResult!;
      expect(
        find.text(
          'Car B wins by ${r.manualTotal - r.workflowTotal} '
          'units.',
        ),
        findsWidgets,
      );
      expect(find.byKey(const Key('result-previous')), findsOneWidget);
      expect(find.text(labUnitsNoteForTest), findsOneWidget);
    });

    testWidgets('the console keeps full result and car labels at 948px', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation', size: const Size(948, 900));
      race(tester)
        ..automateIt(instant: true)
        ..start()
        ..finishNow();
      await tester.pump();
      final result = lab(tester).lastResult!;
      final message =
          'Car B wins by ${result.manualTotal - result.workflowTotal} units.';
      expect(
        tester.widget<Text>(find.byKey(const Key('lab-status'))).data,
        message,
      );
      expect(find.text('Delivered'), findsNWidgets(2));
      expect(
        tester.widget<Text>(find.byKey(const Key('status-Car A'))).maxLines,
        isNull,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('status-Car B'))).maxLines,
        isNull,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('projects', () {
    testWidgets('the drawer reads only the automation archive: empty, and '
        'says so; no Flutter work', (tester) async {
      await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const Key('tab-projects')));
      await settle(tester);
      expect(find.byKey(const Key('projects-empty')), findsOneWidget);
      expect(find.textContaining('Nothing filed yet.'), findsOneWidget);
      for (final flutter in ['Dukkan', 'Recall', 'Attend']) {
        expect(find.text(flutter), findsNothing, reason: flutter);
      }
    });

    testWidgets('a filed project shows as a card and opens in place', (
      tester,
    ) async {
      const project = AutomationProject(
        slug: 'fixture',
        title: 'Fixture project',
        summary: 'One line.',
        description: 'First paragraph.\n\nSecond paragraph.',
        category: 'Test',
        status: AutomationProjectStatus.concept,
        technologies: ['Dart'],
      );
      await pumpApp(
        tester,
        path: '/automation',
        overrides: [
          automationProjectsProvider.overrideWithValue(const [project]),
        ],
      );
      await tap(tester, find.byKey(const Key('tab-projects')));
      await settle(tester);
      expect(find.byKey(const Key('projects-empty')), findsNothing);
      await tap(tester, find.byKey(const Key('project-fixture')));
      await settle(tester);
      expect(find.byKey(const Key('project-detail-fixture')), findsOneWidget);
      expect(find.text('Second paragraph.'), findsOneWidget);
      expect(find.text('Dart'), findsOneWidget);
    });

    testWidgets('old case-study links open the drawer on the bench', (
      tester,
    ) async {
      final router = await pumpApp(tester, path: '/automation/case-studies');
      await settle(tester);
      expect(router.state.uri.path, '/automation');
      expect(stage(tester).panel, StagePanel.projects);
    });
  });

  group('Automate it: the website runs its own workflow', () {
    testWidgets('assemble, connect, arm, then guide through every part and '
        'finish at the results', (tester) async {
      await pumpApp(tester, path: '/automation');
      final c = container(tester);
      final log = <(SitePhase, SiteNode?)>[];
      final sub = c.listen(siteSequenceProvider, (_, s) {
        final entry = (s.phase, s.current);
        if (log.isEmpty || log.last != entry) log.add(entry);
      });
      addTearDown(sub.close);

      await tap(tester, find.byKey(const Key('automate-it')));
      expect(seq(tester).phase, SitePhase.assemble);
      expect(find.byKey(const Key('site-graph')), findsOneWidget);
      expect(
        tester
            .widget<LabButton>(find.byKey(const Key('automate-it')))
            .onPressed,
        isNull,
        reason: 'no second run while one runs',
      );
      expect(
        tester
            .widget<LabButton>(find.byKey(const Key('start-experiment')))
            .onPressed,
        isNull,
      );

      // Nodes appear one by one, then the wires latch.
      await run(tester, const Duration(milliseconds: 700));
      final shown = seq(tester).nodesShown;
      expect(shown, inInclusiveRange(1, SiteNode.values.length - 1));
      await until(tester, () => seq(tester).phase == SitePhase.connect);
      expect(seq(tester).stateOf(SiteNode.contact), NodeState.placed);
      await until(tester, () => seq(tester).phase == SitePhase.arm);
      expect(seq(tester).stateOf(SiteNode.contact), NodeState.armed);

      await until(tester, () => seq(tester).current == SiteNode.process);
      expect(stage(tester).panel, StagePanel.process);
      expect(
        lab(tester).phase,
        LabPhase.automating,
        reason: 'the race does it',
      );
      expect(seq(tester).stateOf(SiteNode.experiment), NodeState.done);
      expect(seq(tester).stateOf(SiteNode.process), NodeState.running);

      await until(tester, () => seq(tester).current == SiteNode.execution);
      expect(stage(tester).panel, isNull, reason: 'the board, whole');
      expect(lab(tester).phase, LabPhase.running);

      await until(tester, () => seq(tester).phase == SitePhase.done);
      expect(log.map((e) => e.$1).toSet(), {
        SitePhase.assemble,
        SitePhase.connect,
        SitePhase.arm,
        SitePhase.guide,
        SitePhase.done,
      });
      expect(
        [
          for (final (p, n) in log)
            if (p == SitePhase.guide) n,
        ],
        SiteNode.values,
        reason: 'every part, in order',
      );
      expect(stage(tester).panel, StagePanel.results, reason: 'ends there');
      final result = lab(tester).lastResult!;
      expect(result.workflowTotal, lessThan(result.manualTotal));
      for (final n in SiteNode.values) {
        expect(seq(tester).stateOf(n), NodeState.done);
      }
      for (final key in [
        'sequence-replay',
        'sequence-back',
        'explore-process',
        'explore-projects',
        'explore-contact',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }

      await tap(tester, find.byKey(const Key('explore-projects')));
      await settle(tester);
      expect(seq(tester).phase, SitePhase.idle);
      expect(stage(tester).panel, StagePanel.projects);
    });

    testWidgets('Next skips each beat; Replay starts over with car B by '
        'hand; Back to the start resets the bench', (tester) async {
      await pumpApp(tester, path: '/automation');
      final s = container(tester).read(siteSequenceProvider.notifier);
      await tap(tester, find.byKey(const Key('automate-it')));
      for (final expected in [
        SitePhase.connect,
        SitePhase.arm,
        SitePhase.guide,
      ]) {
        s.next();
        await tester.pump();
        expect(seq(tester).phase, expected);
      }
      expect(seq(tester).current, SiteNode.experiment);
      s.next();
      await tester.pump();
      expect(lab(tester).phase, LabPhase.automating);
      s.next(); // finishes the wiring at once, races
      await tester.pump();
      expect(seq(tester).current, SiteNode.execution);
      expect(lab(tester).workflow.isBaseline, isFalse);
      s.next(); // finishes the race at once
      await tester.pump();
      expect(lab(tester).phase, LabPhase.finished);
      expect(seq(tester).current, SiteNode.results);
      s
        ..next()
        ..next()
        ..next();
      await tester.pump();
      expect(seq(tester).phase, SitePhase.done);

      await tap(tester, find.byKey(const Key('sequence-replay')));
      expect(seq(tester).phase, SitePhase.assemble);
      expect(lab(tester).workflow.isBaseline, isTrue, reason: 'same story');
      expect(lab(tester).phase, LabPhase.ready);

      s.stop();
      race(tester).automateIt(instant: true);
      await tester.pump();
      s.start(timings: AutomateTimings.instant);
      await tester.pump();
      s.backToStart();
      await tester.pump();
      expect(seq(tester).phase, SitePhase.idle);
      expect(lab(tester).workflow.isBaseline, isTrue);
      expect(stage(tester).panel, isNull);
    });

    testWidgets('Stop or Esc ends it; a race already running finishes on '
        'its own; a tool opened by hand ends it too', (tester) async {
      await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const Key('automate-it')));
      await run(tester, const Duration(seconds: 1));
      await tap(tester, find.byKey(const Key('sequence-stop')));
      expect(seq(tester).phase, SitePhase.idle);
      expect(stage(tester).panel, isNull);
      await settle(tester);
      expect(find.byKey(const Key('site-graph')), findsNothing);

      await tap(tester, find.byKey(const Key('automate-it')));
      await until(tester, () => lab(tester).phase == LabPhase.running);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(seq(tester).phase, SitePhase.idle);
      await run(tester, const Duration(seconds: 10));
      expect(lab(tester).phase, LabPhase.finished);
      expect(stage(tester).panel, isNull, reason: 'no restart');

      await tap(tester, find.byKey(const Key('automate-it')));
      await run(tester, const Duration(milliseconds: 500));
      await tap(tester, find.byKey(const Key('tab-projects')));
      expect(seq(tester).phase, SitePhase.idle);
      expect(stage(tester).panel, StagePanel.projects);
    });

    testWidgets('reduced motion: no animated movement, every step still '
        'readable, replayable', (tester) async {
      reduceMotion(tester);
      await pumpApp(tester, path: '/automation');
      await tap(tester, find.byKey(const Key('automate-it')));
      expect(seq(tester).timings.wireDraw, Duration.zero);
      await until(
        tester,
        () => seq(tester).phase == SitePhase.done,
        limit: const Duration(seconds: 20),
      );
      expect(lab(tester).phase, LabPhase.finished);
      expect(stage(tester).panel, StagePanel.results);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byKey(const Key('sequence-replay')), findsOneWidget);
    });

    testWidgets('leaving the page ends it', (tester) async {
      final router = await pumpApp(tester, path: '/automation');
      final c = container(tester);
      await tap(tester, find.byKey(const Key('automate-it')));
      await run(tester, const Duration(seconds: 1));
      router.go('/automation/contact');
      await settle(tester);
      expect(c.read(siteSequenceProvider).phase, SitePhase.idle);
    });
  });

  group('every screen', () {
    testWidgets('phone: the roads run down the board, tools open as bottom '
        'sheets, no overflow', (tester) async {
      for (final size in const [Size(390, 844), Size(320, 640)]) {
        for (final scale in [1.0, 1.3]) {
          final errors = await collectFlutterErrors(
            () => pumpApp(
              tester,
              path: '/automation',
              size: size,
              textScale: scale,
            ),
          );
          expect(errors, isEmpty, reason: '$size text x$scale');
        }
      }
      final order = tester.getCenter(
        find.byKey(const ValueKey('checkpoint-order')),
      );
      final notify = tester.getCenter(
        find.byKey(const ValueKey('checkpoint-notify')),
      );
      expect(notify.dy, greaterThan(order.dy));
      for (final p in ['process', 'results', 'projects']) {
        final errors = await collectFlutterErrors(() async {
          await tap(tester, find.byKey(Key('tab-$p')));
          await settle(tester);
        });
        expect(errors, isEmpty, reason: p);
        final r = tester.getRect(find.byKey(Key('stage-panel-$p')));
        expect(r.bottom, closeTo(640, 1), reason: '$p: a bottom sheet');
        container(tester).read(stageControllerProvider.notifier).close();
        await settle(tester);
      }
    });

    testWidgets('phone: the whole sequence runs without overflow', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation', size: const Size(390, 844));
      final errors = await collectFlutterErrors(() async {
        await tap(tester, find.byKey(const Key('automate-it')));
        await until(tester, () => seq(tester).phase == SitePhase.done);
      });
      expect(errors, isEmpty);
    });

    testWidgets('right to left: the bench mirrors, nothing overflows', (
      tester,
    ) async {
      final errors = await collectFlutterErrors(
        () => pumpApp(
          tester,
          path: '/automation',
          overrides: [localeProvider.overrideWith(_Arabic.new)],
        ),
      );
      expect(errors, isEmpty);
      final page = tester.element(find.byType(AutomationPage));
      expect(Directionality.of(page), TextDirection.rtl);
      final roll = tester.getCenter(find.byKey(const Key('tab-process')));
      expect(roll.dx, greaterThan(640), reason: 'the start side is the right');
      final corner = tester.getCenter(find.byKey(const Key('page-corner')));
      expect(corner.dx, greaterThan(640));
      await tap(tester, find.byKey(const Key('tab-process')));
      await settle(tester);
      expect(panelRect(tester, StagePanel.process).center.dx, greaterThan(640));
    });

    testWidgets('Tab reaches the Race key and every fixture', (tester) async {
      await pumpApp(tester, path: '/automation');
      final reached = <Key>{};
      final wanted = {
        const Key('start-experiment'),
        const Key('contact-tag'),
        const Key('lamp-chain'),
        const Key('page-corner'),
        const Key('tab-process'),
      };
      for (var i = 0; i < 40 && !reached.containsAll(wanted); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focused = FocusManager.instance.primaryFocus?.context;
        focused?.visitAncestorElements((e) {
          final key = e.widget.key;
          if (key != null && wanted.contains(key)) reached.add(key);
          return true;
        });
      }
      expect(reached, wanted);
    });

    testWidgets('both experiences mark the same transition regions', (
      tester,
    ) async {
      await pumpApp(tester);
      final root = tester.element(find.byType(Navigator).first);
      expect(
        TransitionRegion.locate(root).keys,
        containsAll(TransitionRegionId.values),
      );
      await pumpApp(tester, path: '/automation');
      final regions = TransitionRegion.locate(
        tester.element(find.byType(Navigator).first),
      );
      expect(regions.keys, containsAll(TransitionRegionId.values));
      expect(regions[TransitionRegionId.header]!.top, 0);
    });

    testWidgets('contact actions use the real email and form', (tester) async {
      final router = await pumpApp(tester, path: '/automation/contact');
      expect(find.byType(AutomationContactActions), findsOneWidget);
      await tester.tap(find.text('Open the project form'));
      await settle(tester);
      expect(router.state.uri.path, '/contact');
    });
  });
  group('phone focus', () {
    const phone = Size(390, 844);

    bool hittable(WidgetTester tester, Finder f) {
      if (f.evaluate().isEmpty) return false;
      final r = tester.getRect(f);
      final screen = Offset.zero & tester.view.physicalSize;
      if (!screen.contains(r.center)) return false;
      final target = tester.renderObject(f);
      return tester
          .hitTestOnBinding(r.center)
          .path
          .any((e) => e.target == target);
    }

    Rect board(WidgetTester tester) => tester.getRect(find.byType(RaceStage));

    testWidgets('at rest: the board leads, a short console, the tools in '
        'their tray, the fixtures in reach', (tester) async {
      await pumpApp(tester, path: '/automation', size: phone);
      expect(stage(tester).raceFocused, isFalse);
      expect(find.byKey(const Key('race-focus')), findsOneWidget);
      expect(find.text('Closer'), findsOneWidget);
      // The slates wait for the race view; the clock and status stay.
      expect(find.byKey(const ValueKey('status-Car A')), findsNothing);
      expect(find.byKey(const Key('race-clock')), findsOneWidget);
      expect(find.byKey(const Key('lab-status')), findsOneWidget);
      for (final k in [
        'tab-process',
        'tab-results',
        'tab-projects',
        'contact-tag',
        'lamp-chain',
        'language-key',
        'page-corner',
      ]) {
        final target = k == 'page-corner'
            ? find.byKey(const Key('page-corner-control'))
            : find.byKey(Key(k));
        expect(hittable(tester, target), isTrue, reason: k);
      }
      expect(board(tester).height, greaterThan(844 * 0.55));
    });

    testWidgets('the race brought closer: fixtures fold up, tools slide '
        'away, the slates come back; the race runs; back keeps its state', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation', size: phone);
      final resting = board(tester);
      await tap(tester, find.byKey(const Key('race-focus')));
      await settle(tester);
      expect(stage(tester).raceFocused, isTrue);
      expect(stage(tester).panel, isNull);
      expect(board(tester).height, greaterThan(resting.height + 40));
      expect(hittable(tester, find.byKey(const Key('tab-process'))), isFalse);
      expect(hittable(tester, find.byKey(const Key('contact-tag'))), isFalse);
      expect(
        hittable(tester, find.byKey(const Key('page-corner-control'))),
        isTrue,
        reason: 'the way to Flutter stays',
      );
      expect(find.byKey(const ValueKey('status-Car A')), findsOneWidget);
      expect(find.text('Back to bench'), findsOneWidget);

      // Racing inside the focus does not move the focus.
      await tap(tester, find.byKey(const Key('start-experiment')));
      await until(tester, () => lab(tester).phase == LabPhase.finished);
      expect(stage(tester).raceFocused, isTrue);
      // A tap on the board's rim, clear of every checkpoint.
      final b = board(tester);
      await tester.tapAt(Offset(b.left + 4, b.center.dy));
      await tester.pump();
      expect(stage(tester).raceFocused, isTrue, reason: 'no re-trigger');

      await tap(tester, find.byKey(const Key('race-focus')));
      await settle(tester);
      expect(stage(tester).raceFocused, isFalse);
      final returned = board(tester);
      expect(returned.left, closeTo(resting.left, 1.5));
      expect(returned.top, closeTo(resting.top, 1.5));
      expect(returned.right, closeTo(resting.right, 1.5));
      expect(returned.bottom, closeTo(resting.bottom, 1.5));
      expect(lab(tester).phase, LabPhase.finished, reason: 'race kept');
      expect(hittable(tester, find.byKey(const Key('contact-tag'))), isTrue);
    });

    testWidgets('Esc goes back to the bench', (tester) async {
      await pumpApp(tester, path: '/automation', size: phone);
      container(tester).read(stageControllerProvider.notifier).focusRace();
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(stage(tester).raceFocused, isFalse);
    });

    testWidgets('a tool brought forward: console and tray slide away, the '
        'board recedes behind; one focus at a time', (tester) async {
      await pumpApp(tester, path: '/automation', size: phone);
      for (final p in [
        StagePanel.process,
        StagePanel.results,
        StagePanel.projects,
      ]) {
        await tap(tester, find.byKey(Key('tab-${p.name}')));
        await settle(tester);
        expect(stage(tester).panel, p);
        expect(panelRect(tester, p).bottom, closeTo(844, 1));
        expect(panelRect(tester, p).height, greaterThan(844 * 0.6));
        expect(
          hittable(tester, find.byKey(const Key('start-experiment'))),
          isFalse,
          reason: '$p: the console slid away',
        );
        expect(find.byKey(const Key('bench-backdrop')), findsOneWidget);
        await tap(tester, find.byKey(Key('close-${p.name}')));
        await settle(tester);
        expect(stage(tester).panel, isNull);
        expect(
          hittable(tester, find.byKey(const Key('start-experiment'))),
          isTrue,
        );
      }

      // Straight from a tool to the race, and from the race to a tool.
      await tap(tester, find.byKey(const Key('tab-results')));
      await settle(tester);
      await tester.tapAt(
        tester.getRect(find.byType(RaceStage)).topCenter + const Offset(0, 40),
      );
      await settle(tester);
      expect(stage(tester).panel, isNull);
      expect(stage(tester).raceFocused, isTrue);
      await tap(tester, find.byKey(const ValueKey('checkpoint-courier')));
      await settle(tester);
      expect(stage(tester).panel, StagePanel.process);
      expect(stage(tester).raceFocused, isFalse);
    });

    testWidgets('Automate it stays its own sequence: it ends the focus and '
        'keeps the plain phone bench', (tester) async {
      await pumpApp(tester, path: '/automation', size: phone);
      await tap(tester, find.byKey(const Key('race-focus')));
      await settle(tester);
      expect(stage(tester).raceFocused, isTrue);
      await tap(tester, find.byKey(const Key('automate-it')));
      await tester.pump();
      expect(seq(tester).active, isTrue);
      expect(stage(tester).raceFocused, isFalse);
      expect(find.byKey(const Key('race-focus')), findsNothing);
      expect(find.byKey(const ValueKey('status-Car A')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
    });

    testWidgets('every focus fits at 360, 390 and 430 wide, large text, '
        'both directions, no overflow', (tester) async {
      for (final size in const [
        Size(360, 740),
        Size(390, 844),
        Size(430, 932),
      ]) {
        for (final scale in [1.0, 1.3]) {
          for (final arabic in [false, true]) {
            final errors = await collectFlutterErrors(() async {
              await pumpApp(
                tester,
                path: '/automation',
                size: size,
                textScale: scale,
                overrides: [
                  if (arabic) localeProvider.overrideWith(_Arabic.new),
                ],
              );
              if (find.byType(AutomationPage).evaluate().isEmpty) {
                return;
              }
              final c = container(
                tester,
              ).read(stageControllerProvider.notifier);
              c.focusRace();
              await settle(tester);
              for (final p in StagePanel.values) {
                c.open(p);
                await settle(tester);
              }
              c.close();
              await settle(tester);
            });
            expect(errors, isEmpty, reason: '$size x$scale arabic=$arabic');
          }
        }
      }
    });

    testWidgets('reduced motion: focus changes without movement', (
      tester,
    ) async {
      reduceMotion(tester);
      await pumpApp(tester, path: '/automation', size: phone);
      await tap(tester, find.byKey(const Key('race-focus')));
      await tester.pump();
      expect(stage(tester).raceFocused, isTrue);
      expect(tester.hasRunningAnimations, isFalse);
      await tap(tester, find.byKey(const Key('race-focus')));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('desktop keeps its open bench: no focus tag, nothing folds', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      expect(find.byKey(const Key('race-focus')), findsNothing);
      expect(find.byKey(const ValueKey('status-Car A')), findsOneWidget);
      expect(hittable(tester, find.byKey(const Key('contact-tag'))), isTrue);
    });
  });
}

const labUnitsNoteForTest =
    'Simulated units, not measurements of a real business.';
