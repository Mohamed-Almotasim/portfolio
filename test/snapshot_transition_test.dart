import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/shared/layout/snapshot_transition.dart';

/// Records what the lifecycle asks of it, in order.
class _FakeEffect extends SnapshotEffect {
  _FakeEffect(this.log, {this.failStart = false});

  final List<String> log;
  final bool failStart;
  ui.Image? image;
  final ts = <double>[];
  var disposed = 0;

  @override
  Duration get duration => const Duration(seconds: 1);

  @override
  SnapshotEffectRun start(ui.Image snapshot, Size size) {
    if (failStart) throw StateError('effect failed');
    image = snapshot;
    log.add('start');
    return _FakeRun(this);
  }
}

class _FakeRun extends SnapshotEffectRun {
  _FakeRun(this.effect);

  final _FakeEffect effect;

  @override
  void paint(Canvas canvas, Size size, double t) => effect.ts.add(t);

  @override
  void dispose() => effect.disposed++;
}

void main() {
  late List<String> log;
  late int taps;
  setUp(() {
    log = [];
    taps = 0;
  });

  Future<SnapshotTransitionHostState> pumpHost(
    WidgetTester tester, {
    bool reduced = false,
    ui.Image Function(RenderRepaintBoundary, double)? capture,
  }) async {
    if (reduced) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('tap'),
            ),
          ),
        ),
        builder: (context, child) =>
            SnapshotTransitionHost(capture: capture, child: child!),
      ),
    );
    return tester.state(find.byType(SnapshotTransitionHost));
  }

  Finder overlay() => find.byKey(SnapshotTransitionHost.overlayKey);

  testWidgets('runs capture, effect, change once, then cleans up', (
    tester,
  ) async {
    final host = await pumpHost(tester);
    final effect = _FakeEffect(log);
    expect(host.run(effect: effect, change: () => log.add('change')), isTrue);
    expect(host.running.value, isTrue);
    expect(log, isEmpty, reason: 'waits for a clean frame');

    await tester.pump();
    await tester.pump(); // builds the overlay and starts the clock
    expect(log, ['start', 'change'], reason: 'picture is up before change');
    expect(host.effect, same(effect));
    await tester.pump(const Duration(milliseconds: 500));
    expect(overlay(), findsOneWidget);
    expect(effect.ts.last, closeTo(0.5, 0.01));

    await tester.pump(const Duration(milliseconds: 600));
    expect(host.running.value, isFalse);
    expect(overlay(), findsNothing);
    expect(host.effect, isNull);
    expect(log, ['start', 'change']);
    expect(effect.disposed, 1);
    expect(effect.image!.debugDisposed, isTrue);
  });

  testWidgets('blocks pointers while running, restores them after', (
    tester,
  ) async {
    final host = await pumpHost(tester);
    host.run(effect: _FakeEffect(log), change: () {});
    await tester.pump();
    await tester.pump(); // builds the overlay and starts the clock
    await tester.tap(find.text('tap'), warnIfMissed: false);
    expect(taps, 0);
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('tap'));
    expect(taps, 1);
  });

  testWidgets('a second request while running is refused', (tester) async {
    final host = await pumpHost(tester);
    host.run(effect: _FakeEffect(log), change: () => log.add('a'));
    expect(
      host.run(effect: _FakeEffect(log), change: () => log.add('b')),
      isFalse,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(log, ['start', 'a']);
  });

  testWidgets('reduced motion uses the reduced effect', (tester) async {
    final host = await pumpHost(tester, reduced: true);
    final full = _FakeEffect([]);
    host.run(effect: full, change: () => log.add('change'));
    await tester.pump();
    await tester.pump(); // builds the overlay and starts the clock
    expect(host.effect, isA<CrossfadeEffect>());
    expect(full.image, isNull);
    await tester.pump(const Duration(milliseconds: 300));
    expect(host.running.value, isFalse);
    expect(log, ['change']);
  });

  testWidgets('reduced motion with no reduced effect changes at once', (
    tester,
  ) async {
    final host = await pumpHost(tester, reduced: true);
    host.run(
      effect: _FakeEffect(log),
      reducedMotion: null,
      change: () => log.add('change'),
    );
    await tester.pump();
    expect(log, ['change']);
    expect(host.running.value, isFalse);
    expect(overlay(), findsNothing);
  });

  testWidgets('capture failure still changes, leaves nothing blocked', (
    tester,
  ) async {
    final host = await pumpHost(
      tester,
      capture: (_, _) => throw StateError('no capture'),
    );
    host.run(effect: _FakeEffect(log), change: () => log.add('change'));
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pump();
    expect(log, ['change']);
    expect(host.running.value, isFalse);
    expect(overlay(), findsNothing);
  });

  testWidgets('effect start failure still changes, frees the picture', (
    tester,
  ) async {
    ui.Image? captured;
    final host = await pumpHost(
      tester,
      capture: (b, r) => captured = b.toImageSync(pixelRatio: r),
    );
    host.run(
      effect: _FakeEffect(log, failStart: true),
      change: () => log.add('change'),
    );
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pump();
    expect(log, ['change']);
    expect(captured!.debugDisposed, isTrue);
    expect(host.running.value, isFalse);
    expect(overlay(), findsNothing);
  });

  testWidgets('a throwing change removes the overlay at once', (tester) async {
    final host = await pumpHost(tester);
    final effect = _FakeEffect(log);
    host.run(effect: effect, change: () => throw StateError('change failed'));
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pump();
    expect(host.running.value, isFalse);
    expect(overlay(), findsNothing);
    expect(effect.disposed, 1);
    expect(effect.image!.debugDisposed, isTrue);
    // Usable again.
    expect(host.run(effect: _FakeEffect([]), change: () {}), isTrue);
  });

  testWidgets('disposing mid-transition frees everything', (tester) async {
    final host = await pumpHost(tester);
    final effect = _FakeEffect(log);
    host.run(effect: effect, change: () {});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(effect.disposed, 1);
    expect(effect.image!.debugDisposed, isTrue);
  });

  testWidgets('disposing before the capture frame skips the change', (
    tester,
  ) async {
    final host = await pumpHost(tester);
    host.run(effect: _FakeEffect(log), change: () => log.add('change'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(log, isEmpty);
  });
}
