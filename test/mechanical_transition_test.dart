import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/core/state/theme_mode_provider.dart';
import 'package:portfolio/features/automation/automation_home_page.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';
import 'package:portfolio/shared/layout/locale_transition_host.dart';
import 'package:portfolio/shared/layout/snapshot_transition.dart';

import 'helpers/pump_app.dart';

const _screen = Size(1280, 900);

/// [n] pieces of [kind], laid out on screen in a row.
List<Piece> _row(PieceKind kind, int n, {double top = 100}) => [
  for (var i = 0; i < n; i++)
    Piece(
      '${kind.name}$i',
      kind,
      PieceMotion.plain,
      Rect.fromLTWH(20.0 + i * 50, top, 40, 40),
    ),
];

final _bench = [
  ..._row(PieceKind.scenery, 20),
  ..._row(PieceKind.vehicles, 5, top: 200),
  ..._row(PieceKind.stations, 5, top: 300),
  ..._row(PieceKind.workbench, 5, top: 400),
  ..._row(PieceKind.buildings, 3, top: 500),
  ..._row(PieceKind.characters, 2, top: 600),
];

void main() {
  group('selection', () {
    test('the count varies, mostly 12-24, never more than 70%', () {
      final counts = [
        for (var s = 0; s < 300; s++) pieceCount(math.Random(s), 40),
      ];
      expect(counts.toSet().length, greaterThan(10));
      expect(counts.every((c) => c >= 6 && c <= 28), isTrue);
      final typical = counts.where((c) => c >= 12 && c <= 24).length;
      expect(typical / counts.length, greaterThan(0.6));
      expect(counts.any((c) => c < 12), isTrue, reason: 'sometimes fewer');
      expect(counts.any((c) => c > 24), isTrue, reason: 'now and then more');
      expect(pieceCount(math.Random(1), 4), lessThanOrEqualTo(2));
      expect(pieceCount(math.Random(1), 1), 1);
      expect(pieceCount(math.Random(1), 0), 0);
    });

    test('spreads over categories, one building at most', () {
      for (var s = 0; s < 200; s++) {
        final picked = selectPieces(_bench, _screen, math.Random(s));
        final byKind = <PieceKind, int>{};
        for (final p in picked) {
          byKind[p.kind] = (byKind[p.kind] ?? 0) + 1;
        }
        // The target count is the first draw, so the same seed gives it again.
        final count = pieceCount(math.Random(s), _bench.length);
        final cap = math.max(2, (count * 0.4).ceil());
        expect(byKind.values.every((n) => n <= cap), isTrue, reason: '$byKind');
        expect(byKind[PieceKind.buildings] ?? 0, lessThanOrEqualTo(1));
        if (picked.length >= 8) expect(byKind.length, greaterThanOrEqualTo(3));
      }
    });

    test('skips pieces off screen or too small to see', () {
      final hidden = [
        const Piece(
          'off',
          PieceKind.scenery,
          PieceMotion.plain,
          Rect.fromLTWH(1300, 10, 40, 40),
        ),
        const Piece(
          'half',
          PieceKind.scenery,
          PieceMotion.plain,
          Rect.fromLTWH(-30, 10, 40, 40),
        ),
        const Piece(
          'tiny',
          PieceKind.scenery,
          PieceMotion.plain,
          Rect.fromLTWH(10, 10, 4, 4),
        ),
      ];
      for (var s = 0; s < 100; s++) {
        final picked = selectPieces(
          [..._bench, ...hidden],
          _screen,
          math.Random(s),
        );
        expect(
          picked.map((p) => p.id),
          isNot(anyOf(contains('off'), contains('half'), contains('tiny'))),
        );
      }
    });

    test('a new transition is not the same set as the last', () {
      for (var s = 0; s < 100; s++) {
        final r = math.Random(s);
        final first = selectPieces(_bench, _screen, r);
        final again = selectPieces(
          _bench,
          _screen,
          r,
          previous: {for (final p in first) p.id},
        );
        expect(
          again.map((p) => p.id).toSet(),
          isNot(equals(first.map((p) => p.id).toSet())),
        );
      }
    });
  });

  testWidgets('locates laid-out pieces and skips concealed ones', (
    tester,
  ) async {
    Widget piece(String id) => MechanicalPiece(
      id: id,
      kind: PieceKind.workbench,
      child: const SizedBox(width: 30, height: 40),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(left: 10, top: 20, child: piece('shown')),
            Offstage(child: piece('offstage')),
            Opacity(opacity: 0, child: piece('faded')),
            IgnorePointer(child: piece('closed')),
          ],
        ),
      ),
    );
    final found = locatePieces();
    expect(found.map((p) => p.id), ['shown']);
    expect(found.single.rect, const Rect.fromLTWH(10, 20, 30, 40));
  });

  group('on the bench', () {
    setUpAll(loadAppFonts);
    tearDown(
      () => expect(
        hiddenPieces.value,
        isEmpty,
        reason: 'a piece was left lifted',
      ),
    );

    final total = const MechanicalTimings().total;
    Finder overlay() => find.byKey(SnapshotTransitionHost.overlayKey);
    ProviderContainer container(WidgetTester tester) =>
        ProviderScope.containerOf(
          tester.element(find.byType(LocaleTransitionHost)),
        );
    Locale locale(WidgetTester tester) =>
        container(tester).read(localeProvider);

    /// Frame by frame through a whole transition, and a little more.
    Future<void> runThrough(WidgetTester tester) async {
      for (var t = 0; t < total + 300; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    testWidgets('the board reports its props as pieces', (tester) async {
      await pumpApp(tester, path: '/automation');
      expect(
        boardPieces.rects.keys,
        containsAll([
          'board:van_a',
          'board:van_b',
          'board:warehouse',
          'board:station_order',
        ]),
      );
      final found = {for (final p in locatePieces()) p.id: p};
      final board = tester.getRect(find.byType(PieceBoard));
      final van = found['board:van_a']!;
      expect(van.kind, PieceKind.vehicles);
      expect(board.inflate(30).contains(van.rect.center), isTrue);
      expect(
        found.keys,
        containsAll([
          'fixture:page-corner',
          'tool:process',
          'console:start',
          'checkpoint:order',
        ]),
      );
    });

    testWidgets('English to Arabic and back: pieces lift, land in the new '
        'layout, and nothing is left behind', (tester) async {
      await pumpApp(tester, path: '/automation');
      final key = find.byKey(const Key('language-key'));

      await tester.tap(key);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(overlay(), findsOneWidget);
      final effect =
          tester
                  .state<SnapshotTransitionHostState>(
                    find.byType(SnapshotTransitionHost),
                  )
                  .effect!
              as MechanicalEffect;
      expect(effect.duration, lessThanOrEqualTo(const Duration(seconds: 1)));
      expect(locale(tester), const Locale('ar'));
      final lifted = {...hiddenPieces.value};
      expect(lifted, isNotEmpty);
      expect(lifted, MechanicalEffect.lastSelection);
      // A second press while it runs does nothing.
      await tester.tap(key, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 16));
      expect(overlay(), findsOneWidget);
      expect(locale(tester), const Locale('ar'));

      await runThrough(tester);
      expect(overlay(), findsNothing);
      expect(
        Directionality.of(tester.element(find.byType(AutomationPage))),
        TextDirection.rtl,
      );
      expect(find.text('وظّفني'), findsOneWidget);
      expect(
        tester.getCenter(find.byKey(const Key('page-corner'))).dx,
        greaterThan(640),
      );

      await tester.tap(key);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hiddenPieces.value, isNotEmpty);
      expect(
        hiddenPieces.value,
        isNot(equals(lifted)),
        reason: 'a different set each time',
      );
      await runThrough(tester);
      expect(locale(tester), const Locale('en'));
      expect(find.text('Hire me'), findsOneWidget);
      expect(overlay(), findsNothing);
    });

    testWidgets('destinations are measured after the new layout', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      final calls = <Map<String, Rect>>[];
      List<Piece> spy() {
        final found = locatePieces();
        calls.add({for (final p in found) p.id: p.rect});
        return found
            .where(
              (p) => p.id == 'fixture:page-corner' || p.id == 'tool:process',
            )
            .toList();
      }

      LocaleTransitionHost.of(
        tester.element(find.byType(AutomationPage)),
      ).switchLocale(
        const Locale('ar'),
        effect: MechanicalEffect(
          spark: Colors.amber,
          shadow: Colors.black,
          socket: Colors.brown,
          locate: spy,
        ),
      );
      await runThrough(tester);
      expect(calls.length, greaterThanOrEqualTo(2));
      // Before: English, the start side is the left. After: the right.
      expect(calls.first['fixture:page-corner']!.center.dx, lessThan(640));
      expect(calls.first['tool:process']!.center.dx, lessThan(640));
      expect(calls[1]['fixture:page-corner']!.center.dx, greaterThan(640));
      expect(calls.last['tool:process']!.center.dx, greaterThan(640));
    });

    testWidgets('reduced motion: nothing flies, the language still changes', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpApp(tester, path: '/automation');
      await tester.tap(find.byKey(const Key('language-key')));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(hiddenPieces.value, isEmpty);
      }
      expect(locale(tester), const Locale('ar'));
      await settle(tester);
      expect(overlay(), findsNothing);
    });

    testWidgets('the theme stays as it was', (tester) async {
      await pumpApp(tester, path: '/automation');
      container(tester).read(themeModeProvider.notifier).set(ThemeMode.dark);
      await settle(tester);
      Brightness lab() =>
          Theme.of(tester.element(find.byType(AutomationPage))).brightness;
      expect(lab(), Brightness.dark);
      await tester.tap(find.byKey(const Key('language-key')));
      await runThrough(tester);
      expect(lab(), Brightness.dark);
      expect(container(tester).read(themeModeProvider), ThemeMode.dark);
    });

    testWidgets('leaving or resizing mid-transition still cleans up', (
      tester,
    ) async {
      final router = await pumpApp(tester, path: '/automation');
      await tester.tap(find.byKey(const Key('language-key')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(hiddenPieces.value, isNotEmpty);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump(const Duration(milliseconds: 100));
      router.go('/automation/contact');
      await runThrough(tester);
      expect(overlay(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the app torn down mid-transition releases every piece', (
      tester,
    ) async {
      await pumpApp(tester, path: '/automation');
      await tester.tap(find.byKey(const Key('language-key')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(hiddenPieces.value, isNotEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('works on a phone', (tester) async {
      await pumpApp(tester, path: '/automation', size: const Size(390, 844));
      await tester.tap(find.byKey(const Key('language-key')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hiddenPieces.value, isNotEmpty);
      await runThrough(tester);
      expect(locale(tester), const Locale('ar'));
      expect(overlay(), findsNothing);
    });
  });
}
