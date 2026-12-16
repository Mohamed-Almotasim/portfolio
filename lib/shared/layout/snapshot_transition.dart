import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// How the picture of the old screen leaves while the new screen is already
/// live underneath it. An effect only draws; [SnapshotTransitionHost] owns
/// the capture, the change, input blocking and cleanup.
abstract class SnapshotEffect {
  const SnapshotEffect();

  /// The whole run. The overlay is removed when it ends.
  Duration get duration;

  /// Called once per transition, after capture and before the change.
  /// [snapshot] belongs to the host: read it, never dispose it.
  SnapshotEffectRun start(ui.Image snapshot, Size size);
}

/// One run of a [SnapshotEffect], holding its own per-run state.
abstract class SnapshotEffectRun {
  /// [t] runs linearly from 0 to 1 over [SnapshotEffect.duration].
  void paint(Canvas canvas, Size size, double t);

  /// Frees what [SnapshotEffect.start] made. The host calls it exactly once.
  void dispose() {}
}

/// The picture fades out. The restrained default for reduced motion.
class CrossfadeEffect extends SnapshotEffect {
  const CrossfadeEffect({this.duration = const Duration(milliseconds: 250)});

  @override
  final Duration duration;

  @override
  SnapshotEffectRun start(ui.Image snapshot, Size size) => _Crossfade(snapshot);
}

class _Crossfade extends SnapshotEffectRun {
  _Crossfade(this.image);

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size, double t) => paintImage(
    canvas: canvas,
    rect: Offset.zero & size,
    image: image,
    fit: BoxFit.fill,
    opacity: 1 - t,
  );
}

/// Wraps the app and plays a [SnapshotEffect] over a change: it waits for a
/// clean frame, takes a picture of the screen, covers the screen with it
/// (blocking pointers), runs the change underneath, plays the effect, then
/// removes the picture. It knows nothing about what the change is.
class SnapshotTransitionHost extends StatefulWidget {
  const SnapshotTransitionHost({super.key, required this.child, this.capture});

  final Widget child;

  /// On the overlay while a transition covers the screen.
  static const overlayKey = ValueKey('snapshot-transition-overlay');

  static SnapshotTransitionHostState of(BuildContext context) =>
      context.findAncestorStateOfType<SnapshotTransitionHostState>()!;

  /// Replaces the screen capture, so tests can make it fail.
  @visibleForTesting
  final ui.Image Function(RenderRepaintBoundary box, double pixelRatio)?
  capture;

  @override
  State<SnapshotTransitionHost> createState() => SnapshotTransitionHostState();
}

class SnapshotTransitionHostState extends State<SnapshotTransitionHost>
    with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final _controller = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });

  final _running = ValueNotifier(false);

  /// True from [run] until the transition ends. Callers' buttons listen to
  /// this and disable themselves.
  ValueListenable<bool> get running => _running;

  ui.Image? _snapshot;
  SnapshotEffectRun? _run;
  SnapshotEffect? _effect;

  /// The effect on screen now, or null.
  SnapshotEffect? get effect => _effect;

  /// Runs [change] once under [effect], or under [reducedMotion] when the
  /// platform asks for less motion (null there means: change at once, no
  /// overlay). Returns false, and does nothing, while a transition runs.
  ///
  /// If the capture or the effect fails, [change] still runs, without the
  /// overlay. If [change] throws, the error is reported and the overlay is
  /// removed at once. If the host is disposed before the capture frame,
  /// [change] never runs.
  bool run({
    required SnapshotEffect effect,
    SnapshotEffect? reducedMotion = const CrossfadeEffect(),
    required VoidCallback change,
  }) {
    if (_running.value) return false;
    _running.value = true;
    // After the next paint, so the picture is never of a half-updated frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _start(change, effect, reducedMotion))
      ..ensureVisualUpdate();
    return true;
  }

  void _start(
    VoidCallback change,
    SnapshotEffect full,
    SnapshotEffect? reducedMotion,
  ) {
    if (!mounted) return;
    final effect = MediaQuery.disableAnimationsOf(context)
        ? reducedMotion
        : full;
    if (effect != null) _install(effect);
    try {
      change();
    } catch (e, s) {
      _report(e, s, 'running the change');
      _finish();
      return;
    }
    if (_run == null) {
      _finish();
      return;
    }
    _controller
      ..duration = effect!.duration
      ..forward(from: 0);
  }

  /// Captures and starts [effect]. On failure leaves no overlay behind.
  void _install(SnapshotEffect effect) {
    ui.Image? image;
    try {
      final box =
          _boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      // Capped: a 4K screen at 3x would be a needlessly large texture.
      final ratio = math.min(MediaQuery.devicePixelRatioOf(context), 2.0);
      image = (widget.capture ?? (b, r) => b.toImageSync(pixelRatio: r))(
        box,
        ratio,
      );
      final run = effect.start(image, box.size);
      setState(() {
        _snapshot = image;
        _run = run;
        _effect = effect;
      });
    } catch (e, s) {
      image?.dispose();
      _report(e, s, 'starting the transition effect');
    }
  }

  void _finish() {
    if (!mounted) return;
    setState(_release);
    _running.value = false;
  }

  void _release() {
    _run?.dispose();
    _snapshot?.dispose();
    _run = null;
    _snapshot = null;
    _effect = null;
  }

  void _report(Object e, StackTrace s, String context) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: s,
          library: 'snapshot transition',
          context: ErrorDescription(context),
        ),
      );

  @override
  void dispose() {
    _controller.dispose();
    _release();
    _running.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final run = _run;
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _boundary, child: widget.child),
        if (run != null)
          // The page can't be used while its old picture still covers it.
          AbsorbPointer(
            key: SnapshotTransitionHost.overlayKey,
            child: CustomPaint(
              size: Size.infinite,
              painter: _SnapshotPainter(run, _controller),
            ),
          ),
      ],
    );
  }
}

class _SnapshotPainter extends CustomPainter {
  _SnapshotPainter(this.run, this.progress) : super(repaint: progress);

  final SnapshotEffectRun run;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) =>
      run.paint(canvas, size, progress.value);

  @override
  bool shouldRepaint(_SnapshotPainter old) => old.run != run;
}
