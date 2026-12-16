import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:portfolio/shared/layout/snapshot_transition.dart';

/// The picture of the old page rolls up from its bottom start corner into a
/// paper roll that thickens as it travels to the opposite corner, the
/// page's blank back on the outside (its print faintly showing through).
/// Behind the roll the new screen is already live. Used Flutter → Automation.
class PageRollEffect extends SnapshotEffect {
  const PageRollEffect({
    required this.back,
    required this.shadow,
    this.rtl = false,
    this.duration = const Duration(milliseconds: 1700),
  });

  /// The paper's back, seen on the outside of the roll.
  final Color back;
  final Color shadow;

  /// Starts at the bottom right instead of the bottom left.
  final bool rtl;

  @override
  final Duration duration;

  @override
  SnapshotEffectRun start(ui.Image snapshot, Size size) => _RollRun(
    snapshot,
    this,
    _Frame(
      Offset(rtl ? size.width : 0, size.height),
      rtl ? -3 * math.pi / 4 : -math.pi / 4,
    ),
  );
}

class _RollRun extends SnapshotEffectRun {
  _RollRun(this.image, this.e, this.frame);

  final ui.Image image;
  final PageRollEffect e;
  final _Frame frame;

  // The roll thickens as it takes up paper.
  static double _radius(double p) => math.min(16 + 0.028 * p, 60);

  @override
  void paint(Canvas canvas, Size size, double t) {
    final reach = frame.reach(size);
    final end = reach + 2 * _radius(reach) + 48;
    final p = Curves.easeInOutCubic.transform(t) * end;
    final r = _radius(p);
    final page = Offset.zero & size;
    final turned = p / r;

    // Its shadow on the screen it uncovers, and on the page ahead of it.
    frame.band(canvas, p - r - 40, p - r, e.shadow, 0, 0.22);
    frame.strip(canvas, p, 1e5, 0, 1, () => _image(canvas, image, page, 1));
    frame.band(canvas, p + r, p + r + 22, e.shadow, 0.2, 0);
    // Up to a quarter turn the paper's printed face still looks up.
    _lifting(canvas, frame, image, page, e.shadow, p, r, 10);
    // The top of the roll: the sheet's back, lit from above.
    _arc(
      canvas,
      frame,
      p,
      r,
      math.pi / 2,
      math.min(turned, 3 * math.pi / 2),
      28,
      (up) => _back(
        canvas,
        image,
        page,
        Color.lerp(e.back, e.shadow, 0.45 * (1 - up))!,
      ),
    );
  }
}

/// The old page turns over like a sheet of paper: its bottom start corner
/// lifts and curls, then the whole sheet folds over on itself and is
/// carried off, the fold swinging from the diagonal towards upright as a
/// book page does. The flap shows the sheet's back. Behind the fold the
/// new screen is already live. Used Automation → Flutter.
class PageFlipEffect extends SnapshotEffect {
  const PageFlipEffect({
    required this.back,
    required this.shadow,
    this.rtl = false,
    this.duration = const Duration(milliseconds: 1500),
  });

  /// The sheet's back, seen on the folded-over flap.
  final Color back;
  final Color shadow;

  /// Starts at the bottom right instead of the bottom left.
  final bool rtl;

  @override
  final Duration duration;

  @override
  SnapshotEffectRun start(ui.Image snapshot, Size size) =>
      _FlipRun(snapshot, this);
}

class _FlipRun extends SnapshotEffectRun {
  _FlipRun(this.image, this.e);

  final ui.Image image;
  final PageFlipEffect e;

  static const _r = 30.0;

  /// Share of the run spent lifting the corner before the sheet goes over.
  static const _lift = 0.24;

  @override
  void paint(Canvas canvas, Size size, double t) {
    final q = t < _lift
        ? 0.08 * Curves.easeOutCubic.transform(t / _lift)
        : 0.08 +
              0.92 * Curves.easeInOutCubic.transform((t - _lift) / (1 - _lift));
    // The fold starts on the diagonal and ends nearly upright.
    final turn = -math.pi / 4 + math.pi / 6 * Curves.easeIn.transform(q);
    final frame = _Frame(
      Offset(e.rtl ? size.width : 0, size.height),
      e.rtl ? math.pi - turn : turn,
    );
    const r = _r;
    final p = q * (frame.reach(size) + r + 60);
    final page = Offset.zero & size;
    // Past half a turn the paper lies flat again: the page mirrored here.
    final mirror = 2 * p - math.pi * r;
    final over = p > math.pi * r;

    frame.band(canvas, p - r - 36, p - r, e.shadow, 0, 0.2);
    frame.strip(canvas, p, 1e5, 0, 1, () => _image(canvas, image, page, 1));
    if (over) {
      // The flap's soft shadow on the page it lies on.
      frame.strip(
        canvas,
        p,
        1e5,
        mirror + 6,
        -1,
        () => canvas.drawRect(
          page,
          Paint()
            ..color = _alpha(e.shadow, 0.25)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        ),
      );
    }
    // The curl at the fold: printed face first, then the back.
    _lifting(canvas, frame, image, page, e.shadow, p, r, 12);
    _arc(
      canvas,
      frame,
      p,
      r,
      math.pi / 2,
      math.min(p / r, math.pi),
      12,
      (up) => _back(
        canvas,
        image,
        page,
        Color.lerp(e.back, e.shadow, 0.4 * (1 - up))!,
      ),
    );
    if (over) {
      frame.strip(canvas, p, 1e5, mirror, -1, () {
        _back(canvas, image, page, e.back);
        canvas.drawRect(
          page.deflate(0.5),
          Paint()
            ..color = _alpha(e.shadow, 0.25)
            ..style = PaintingStyle.stroke,
        );
      });
    }
  }
}

Color _alpha(Color c, double a) => c.withValues(alpha: a.clamp(0.0, 1.0));

void _image(Canvas canvas, ui.Image image, Rect page, double opacity) =>
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      page,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity)
        ..filterQuality = FilterQuality.low,
    );

/// The sheet's back in [color], its print faintly showing through.
void _back(Canvas canvas, ui.Image image, Rect page, Color color) {
  canvas.drawRect(page, Paint()..color = color);
  _image(canvas, image, page, 0.07);
}

/// The first quarter turn off the page: printed face up, tilting away.
void _lifting(
  Canvas canvas,
  _Frame frame,
  ui.Image image,
  Rect page,
  Color shadow,
  double p,
  double r,
  int n,
) => _arc(canvas, frame, p, r, 0, math.min(p / r, math.pi / 2), n, (up) {
  _image(canvas, image, page, 1);
  canvas.drawRect(page, Paint()..color = _alpha(shadow, 0.4 * (1 - up)));
});

/// Paper wrapped round a roll of radius [r] that touches down at u = [p],
/// from θ [from] to [to] (how far round the paper has gone), in [n] strips.
/// Each strip shows the page squeezed (and past a quarter turn mirrored) as
/// seen from above, and is drawn by [draw], told how much it faces up.
void _arc(
  Canvas canvas,
  _Frame frame,
  double p,
  double r,
  double from,
  double to,
  int n,
  void Function(double up) draw,
) {
  if (to <= from) return;
  for (var i = 0; i < n; i++) {
    final a0 = from + (to - from) * i / n;
    final a1 = from + (to - from) * (i + 1) / n;
    // Paper from u = p - rθ is seen at u = p - r·sinθ.
    final s0 = p - r * math.sin(a0), s1 = p - r * math.sin(a1);
    final b = (s1 - s0) / (-r * (a1 - a0));
    frame.strip(
      canvas,
      math.min(s0, s1),
      math.max(s0, s1),
      s0 - b * (p - r * a0),
      b,
      () => draw((-math.cos((a0 + a1) / 2)).abs()),
    );
  }
}

/// Coordinates turned so u runs from [origin] along the turn's direction
/// (at [angle]) and v across it. Everything a page turn does happens along u.
class _Frame {
  _Frame(this.origin, double angle)
    : d = Offset(math.cos(angle), math.sin(angle)),
      n = Offset(-math.sin(angle), math.cos(angle));

  final Offset origin;
  final Offset d, n;

  double _u(Offset x) => (x - origin).dx * d.dx + (x - origin).dy * d.dy;

  /// The farthest point of the screen along u.
  double reach(Size s) => [
    Offset.zero,
    Offset(s.width, 0),
    Offset(0, s.height),
    Offset(s.width, s.height),
  ].map(_u).reduce(math.max);

  static Float64List _columns(Offset c0, Offset c1) => Float64List.fromList([
    c0.dx, c0.dy, 0, 0, //
    c1.dx, c1.dy, 0, 0, //
    0, 0, 1, 0, //
    0, 0, 0, 1,
  ]);

  /// Runs [draw] (screen coordinates) with u moved to `a + b·u`, clipped
  /// to lo ≤ u ≤ hi after the move. Strips overlap a hair so no seam shows.
  void strip(
    Canvas canvas,
    double lo,
    double hi,
    double a,
    double b,
    void Function() draw,
  ) {
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..transform(_columns(d, n))
      ..clipRect(Rect.fromLTRB(lo - 0.3, -1e5, hi + 0.3, 1e5))
      ..translate(a, 0)
      ..scale(b, 1)
      ..transform(_columns(Offset(d.dx, n.dx), Offset(d.dy, n.dy)))
      ..translate(-origin.dx, -origin.dy);
    draw();
    canvas.restore();
  }

  /// A shadow across the whole screen between [lo] and [hi] along u, its
  /// opacity going from [from] to [to].
  void band(
    Canvas canvas,
    double lo,
    double hi,
    Color shadow,
    double from,
    double to,
  ) {
    if (hi <= lo) return;
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..transform(_columns(d, n))
      ..drawRect(
        Rect.fromLTRB(lo, -1e5, hi, 1e5),
        Paint()
          ..shader = LinearGradient(
            colors: [_alpha(shadow, from), _alpha(shadow, to)],
          ).createShader(Rect.fromLTRB(lo, 0, hi, 1)),
      )
      ..restore();
  }
}
