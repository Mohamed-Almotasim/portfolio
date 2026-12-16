import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:portfolio/shared/layout/snapshot_transition.dart';

/// The Automation language change: a random handful of the bench's own
/// pieces lift off, scatter, and come back to wherever the new language's
/// layout puts them. [SnapshotTransitionHost] still owns capture, input
/// blocking, reduced motion and cleanup; this file only says which pieces
/// move and how.
///
/// A piece is either a widget wrapped in [MechanicalPiece] (fixtures, desk
/// tools, signs, console parts) or a prop [RaceBoardPainter] draws, which
/// it reports through [boardPieces]. While a piece flies, its real self
/// draws nothing ([hiddenPieces]) and the overlay draws a clone cut from
/// the screen picture, so layout and state are never touched.

/// The manifest's categories (assets/automation/manifest.json).
enum PieceKind {
  vehicles,
  characters,
  buildings,
  stations,
  logistics,
  scenery,
  workbench,
  accessories,
}

/// How a piece leaves and comes back. Most pieces are [plain].
enum PieceMotion {
  plain,

  /// Drives off along the road and back, with a little skid.
  drive,

  /// Hops outward like a dropped parcel.
  bounce,

  /// Rolls: turns by the distance it travels.
  roll,

  /// Curls up as it leaves, like a page corner.
  curl,

  /// Flutters like paper or a tag on a string.
  flutter,
}

/// Ids of the pieces lifted off the bench right now. Their real widgets
/// (and the board's props) draw nothing while listed here.
final hiddenPieces = ValueNotifier<Set<String>>(const {});

/// A piece somewhere on screen.
@immutable
class Piece {
  const Piece(this.id, this.kind, this.motion, this.rect);

  final String id;
  final PieceKind kind;
  final PieceMotion motion;

  /// Global, logical pixels.
  final Rect rect;

  @override
  String toString() => 'Piece($id, $kind, $rect)';
}

/// Marks [child] as a piece that can come apart. Builds no layer: while
/// the piece is not hidden it is an [Opacity] of 1, which paints the child
/// as is.
class MechanicalPiece extends StatelessWidget {
  const MechanicalPiece({
    super.key,
    required this.id,
    required this.kind,
    this.motion = PieceMotion.plain,
    required this.child,
  });

  final String id;
  final PieceKind kind;
  final PieceMotion motion;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: hiddenPieces,
    builder: (_, hidden, child) =>
        Opacity(opacity: hidden.contains(id) ? 0 : 1, child: child),
    child: child,
  );
}

/// Where [RaceBoardPainter] last drew each prop, in the board's own
/// coordinates. Keys are `board:<art id>`, with `#n` for the n-th repeat
/// (`board:scenery_tree#2`); the order is the paint order, which is the
/// same in both reading directions, so a tree finds its mirrored self.
class BoardPieces {
  final rects = <String, Rect>{};
  final _seen = <String, int>{};

  /// Call at the start of every board paint.
  void begin() {
    rects.clear();
    _seen.clear();
  }

  /// Records [r] (under the canvas's current transform) for [artId] and
  /// says whether the prop is lifted off right now, so not to be drawn.
  bool lifted(Canvas canvas, Rect r, String artId) {
    final n = _seen[artId] = (_seen[artId] ?? -1) + 1;
    final key = n == 0 ? 'board:$artId' : 'board:$artId#$n';
    rects[key] = MatrixUtils.transformRect(
      Matrix4.fromFloat64List(canvas.getTransform()),
      r,
    );
    return hiddenPieces.value.contains(key);
  }

  /// The category and motion of a board key.
  static (PieceKind, PieceMotion) kindOf(String key) {
    final id = key.substring('board:'.length).split('#').first;
    if (id.startsWith('van_')) return (PieceKind.vehicles, PieceMotion.drive);
    if (id.startsWith('station_')) {
      return (PieceKind.stations, PieceMotion.plain);
    }
    return switch (id) {
      'warehouse' ||
      'customer_house' => (PieceKind.buildings, PieceMotion.plain),
      'worker' => (PieceKind.characters, PieceMotion.bounce),
      'parcel' => (PieceKind.logistics, PieceMotion.bounce),
      'scenery_pallets' => (PieceKind.logistics, PieceMotion.plain),
      _ => (PieceKind.scenery, PieceMotion.plain),
    };
  }
}

/// The one board on screen.
final boardPieces = BoardPieces();

/// Marks the box [RaceBoardPainter] paints in, so [locatePieces] can turn
/// [boardPieces] into global rects.
class PieceBoard extends StatelessWidget {
  const PieceBoard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Every piece laid out under [root] (default: the whole app) that is not
/// inside something hidden. Walks the element tree: call it from a frame
/// callback, never per frame.
List<Piece> locatePieces([Element? root]) {
  root ??= WidgetsBinding.instance.rootElement;
  final out = <Piece>[];
  void visit(Element e) {
    final w = e.widget;
    if (_conceals(w)) return;
    if (w is MechanicalPiece) {
      final box = e.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        out.add(
          Piece(
            w.id,
            w.kind,
            w.motion,
            MatrixUtils.transformRect(
              box.getTransformTo(null),
              Offset.zero & box.size,
            ),
          ),
        );
      }
      return;
    }
    if (w is PieceBoard) {
      final box = e.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        final m = box.getTransformTo(null);
        for (final MapEntry(:key, :value) in boardPieces.rects.entries) {
          final (kind, motion) = BoardPieces.kindOf(key);
          out.add(
            Piece(key, kind, motion, MatrixUtils.transformRect(m, value)),
          );
        }
      }
    }
    e.visitChildElements(visit);
  }

  root?.visitChildElements(visit);
  return out;
}

bool _conceals(Widget w) => switch (w) {
  Offstage(:final offstage) => offstage,
  Visibility(:final visible) => !visible,
  IgnorePointer(:final ignoring) => ignoring,
  Opacity(:final opacity) => opacity == 0,
  FadeTransition(:final opacity) => opacity.value == 0,
  _ => false,
};

/// How many pieces come apart: usually 12-24, sometimes a few, now and
/// then many. Never more than 70% of what is there, so the bench always
/// holds together.
int pieceCount(math.Random random, int available) {
  if (available == 0) return 0;
  final roll = random.nextDouble();
  final n = roll < 0.15
      ? 6 + random.nextInt(6)
      : roll < 0.9
      ? 12 + random.nextInt(13)
      : 25 + random.nextInt(8);
  return math.max(1, math.min(n, (available * 0.7).floor()));
}

/// Picks this transition's pieces from [candidates]: only ones mostly on
/// [screen], spread over the categories (a category sits out now and
/// then; at most one building; no category takes over), and, when there
/// is any choice, never exactly the [previous] set.
List<Piece> selectPieces(
  List<Piece> candidates,
  Size screen,
  math.Random random, {
  Set<String> previous = const {},
}) {
  final view = Offset.zero & screen;
  final eligible = [
    for (final p in candidates)
      if (p.rect.width >= 8 &&
          p.rect.height >= 8 &&
          _area(p.rect.intersect(view)) >= 0.6 * _area(p.rect))
        p,
  ];
  List<Piece> pick() {
    final count = pieceCount(random, eligible.length);
    final groups = <PieceKind, List<Piece>>{};
    for (final p in eligible) {
      groups.putIfAbsent(p.kind, () => []).add(p);
    }
    final kinds = groups.keys.toList()..shuffle(random);
    // Now and then one category sits this one out, if at least three
    // remain and they still hold enough.
    if (kinds.length > 3 && random.nextDouble() < 0.35) {
      final k = kinds.last;
      if (eligible.length - groups[k]!.length >= count * 1.5) kinds.remove(k);
    }
    for (final g in groups.values) {
      g.shuffle(random);
    }
    int cap(PieceKind k) =>
        k == PieceKind.buildings ? 1 : math.max(2, (count * 0.4).ceil());
    final picked = <Piece>[];
    final taken = <PieceKind, int>{};
    var progressed = true;
    while (picked.length < count && progressed) {
      progressed = false;
      for (final k in kinds) {
        final g = groups[k]!;
        if (picked.length >= count || g.isEmpty || (taken[k] ?? 0) >= cap(k)) {
          continue;
        }
        picked.add(g.removeLast());
        taken[k] = (taken[k] ?? 0) + 1;
        progressed = true;
      }
    }
    return picked;
  }

  var picked = pick();
  for (var i = 0; i < 4 && _same(picked, previous); i++) {
    picked = pick();
  }
  return picked;
}

double _area(Rect r) => r.isEmpty ? 0 : r.width * r.height;

bool _same(List<Piece> a, Set<String> b) =>
    a.length == b.length && a.every((p) => b.contains(p.id));

/// The choreography, in milliseconds. Each piece departs within [stagger],
/// lifts for [detach], travels out for [outMin]-[outMax]; at [returnStart]
/// (the new layout is long in place by then) each comes back within
/// [returnStagger], taking [returnMin]-[returnMax], and settles for
/// [settle].
class MechanicalTimings {
  const MechanicalTimings({
    this.stagger = 220,
    this.detach = 250,
    this.outMin = 450,
    this.outMax = 700,
    this.hold = 100,
    this.returnStagger = 250,
    this.returnMin = 550,
    this.returnMax = 850,
    this.settle = 200,
  });

  final int stagger, detach, outMin, outMax, hold;
  final int returnStagger, returnMin, returnMax, settle;

  int get returnStart => stagger + detach + outMax + hold;
  int get total => returnStart + returnStagger + returnMax + settle;
}

/// The bench comes apart and goes back together in the new language.
class MechanicalEffect extends SnapshotEffect {
  MechanicalEffect({
    required this.spark,
    required this.shadow,
    required this.socket,
    this.timings = const MechanicalTimings(),
    math.Random? random,
    this.locate = locatePieces,
  }) : random = random ?? math.Random();

  /// Amber sparks where a piece comes off or lands.
  final Color spark;
  final Color shadow;

  /// The outline of the empty mount a piece left.
  final Color socket;
  final MechanicalTimings timings;
  final math.Random random;

  /// Where the pieces are now. Tests replace it.
  final List<Piece> Function() locate;

  /// The last transition's pieces, so the next is not the same set.
  static Set<String> _last = const {};

  /// The ids the last [start] picked, for tests and the browser log.
  @visibleForTesting
  static Set<String> get lastSelection => _last;

  @override
  Duration get duration => Duration(milliseconds: timings.total);

  @override
  SnapshotEffectRun start(ui.Image snapshot, Size size) {
    final picked = selectPieces(locate(), size, random, previous: _last);
    _last = {for (final p in picked) p.id};
    if (kDebugMode) {
      debugPrint('mechanical transition: ${picked.length} pieces');
    }
    return _MechanicalRun(this, snapshot, size, picked);
  }
}

/// One piece's flight. Times in ms from the start of the run.
class _Flight {
  _Flight(this.piece, this.src, this.depart, this.out, this.back, this.dur);

  final Piece piece;

  /// Where its pixels are in the snapshot, in image pixels.
  final Rect src;
  final double depart, out, back, dur;

  /// Its new place, once the new layout has been measured. Null: gone.
  Rect? to;
  late Offset scatter, bend;
  late double turn;
  late bool flip;
  late List<double> sparkAngles;
  bool landed = false;
}

class _MechanicalRun extends SnapshotEffectRun {
  _MechanicalRun(this.effect, this.image, Size size, List<Piece> picked)
    : _size = size {
    final t = effect.timings;
    final r = effect.random;
    final ratio = image.width / size.width;
    final bounds = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final centre = size.center(Offset.zero);
    final reach = size.shortestSide;
    double between(int a, int b) => a + r.nextDouble() * (b - a);

    for (final p in picked) {
      final src = Rect.fromLTRB(
        p.rect.left * ratio,
        p.rect.top * ratio,
        p.rect.right * ratio,
        p.rect.bottom * ratio,
      ).intersect(bounds);
      if (src.isEmpty) continue;
      final f = _Flight(
        p,
        src,
        r.nextDouble() * t.stagger,
        between(t.outMin, t.outMax),
        t.returnStart + r.nextDouble() * t.returnStagger,
        between(t.returnMin, t.returnMax),
      )..to = p.rect;
      // Outward from the middle of the screen, give or take.
      final away = p.rect.center - centre;
      var angle =
          (away.distance < 1 ? r.nextDouble() * math.pi * 2 : away.direction) +
          (r.nextDouble() - 0.5) * 1.2;
      // Some go straight up, some straight across.
      final style = r.nextDouble();
      if (style < 0.15) angle = -math.pi / 2;
      final distance = reach * (0.1 + r.nextDouble() * 0.22);
      f.scatter = switch (p.motion) {
        PieceMotion.drive || PieceMotion.roll => Offset(
          (away.dx.sign == 0 ? 1 : away.dx.sign) * distance * 1.4,
          0,
        ),
        PieceMotion.curl => Offset(
          away.dx.sign * distance * 0.5,
          distance * 0.4,
        ),
        PieceMotion.flutter => Offset(
          math.cos(angle) * distance * 0.6,
          -distance * 0.7,
        ),
        _ => Offset.fromDirection(angle, distance),
      };
      // The way back bows to one side.
      f.bend = Offset.fromDirection(
        angle + math.pi / 2,
        (r.nextDouble() - 0.5) * distance * 0.8,
      );
      final plain = p.motion == PieceMotion.plain;
      f.turn = plain && r.nextDouble() < 0.4
          ? (r.nextBool() ? 1 : -1) * (0.3 + r.nextDouble() * 0.8)
          : 0;
      f.flip = plain && f.turn == 0 && r.nextDouble() < 0.18;
      f.sparkAngles = [
        if (r.nextDouble() < 0.45 ||
            p.kind == PieceKind.vehicles ||
            p.kind == PieceKind.stations)
          for (var i = 0; i < 4; i++) -math.pi * (0.15 + r.nextDouble() * 0.7),
      ];
      _flights.add(f);
    }
    _holes = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRectsOf(_flights.map((f) => f.piece.rect)),
    );
    hiddenPieces.value = {
      ...hiddenPieces.value,
      for (final f in _flights) f.piece.id,
    };
    // The frame after this one is laid out in the new language.
    _measureSoon();
  }

  final MechanicalEffect effect;
  final ui.Image image;
  final _flights = <_Flight>[];
  late final Path _holes;
  Size _size;
  bool _measurePending = false, _measuredForReturn = false;
  bool _disposed = false;
  final _landing = <String>{};

  static final _image = Paint()..filterQuality = FilterQuality.medium;

  /// Measures every piece's new place after the coming frame.
  void _measureSoon() {
    if (_measurePending) return;
    _measurePending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measurePending = false;
      if (_disposed) return;
      final now = {for (final p in effect.locate()) p.id: p.rect};
      for (final f in _flights) {
        f.to = now[f.piece.id];
      }
    });
  }

  /// Shows the real piece under its landed clone, after this paint.
  void _land(_Flight f) {
    f.landed = true;
    if (_landing.isEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) {
          hiddenPieces.value = hiddenPieces.value.difference(_landing);
        }
        _landing.clear();
      });
    }
    _landing.add(f.piece.id);
  }

  @override
  void paint(Canvas canvas, Size size, double t) {
    final tm = effect.timings;
    final ms = t * tm.total;
    if (size != _size) {
      _size = size;
      _measureSoon();
    }
    // Late moves (a tool sliding to its new side) have finished by now.
    if (!_measuredForReturn && ms >= tm.returnStart - 60) {
      _measuredForReturn = true;
      _measureSoon();
    }

    // The old screen, with the lifted pieces' places empty, fades into the
    // new one while the pieces are away.
    final old =
        1 -
        Curves.easeInOut.transform(
          ((ms - tm.detach) / (tm.returnStart - tm.detach)).clamp(0.0, 1.0),
        );
    if (old > 0) {
      canvas
        ..save()
        ..clipPath(_holes);
      paintImage(
        canvas: canvas,
        rect: Offset.zero & size,
        image: image,
        fit: BoxFit.fill,
        opacity: old,
      );
      canvas.restore();
      final mount = Paint()
        ..color = effect.socket.withValues(alpha: 0.45 * old)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final f in _flights) {
        canvas.drawRRect(_round(f.piece.rect.deflate(1)), mount);
      }
    }

    for (final f in _flights) {
      final moving = ms > f.depart + tm.detach && ms < f.back + f.dur * 0.9;
      if (moving) {
        _paintClone(canvas, f, ms - 34, 0.14);
        _paintClone(canvas, f, ms - 17, 0.22);
      }
      _paintClone(canvas, f, ms, 1);
      _paintSparks(canvas, f, ms);
      if (!f.landed && ms >= f.back + f.dur) _land(f);
    }
  }

  void _paintClone(Canvas canvas, _Flight f, double ms, double alpha) {
    final tm = effect.timings;
    final from = f.piece.rect;
    final age = ms - f.depart;
    final lift = (age / tm.detach).clamp(0.0, 1.0);
    final out = ((age - tm.detach) / f.out).clamp(0.0, 1.0);
    final back = ((ms - f.back) / f.dur).clamp(0.0, 1.0);
    final settle = ((ms - f.back - f.dur) / tm.settle).clamp(0.0, 1.0);
    if (settle >= 1) return;
    final to = f.to;
    var opacity = alpha * (1 - settle);
    if (to == null) opacity *= 1 - back;
    if (opacity <= 0.01) return;

    final m = f.piece.motion;
    final eOut = m == PieceMotion.drive
        ? Curves.easeInCubic.transform(out)
        : Curves.easeOutCubic.transform(out);
    var scatter = f.scatter * eOut;
    var turn = f.turn * eOut;
    var sx = 1.0, sy = 1.0, skew = 0.0;
    switch (m) {
      case PieceMotion.bounce:
        scatter += Offset(
          0,
          -(math.sin(out * math.pi * 2.5).abs()) * 36 * (1 - out * 0.6),
        );
      case PieceMotion.drive:
        turn = 0.07 * math.sin(out * math.pi) * f.scatter.dx.sign;
      case PieceMotion.roll:
        turn = scatter.dx / math.max(8, from.shortestSide / 2);
      case PieceMotion.curl:
        final c = math.sin(out * math.pi / 2) * (1 - back);
        sx = 1 - 0.45 * c;
        sy = 1 - 0.2 * c;
        skew = 0.5 * c;
      case PieceMotion.flutter:
        turn = 0.3 * math.sin(out * math.pi * 4) * (1 - out * 0.5);
        scatter += Offset(10 * math.sin(out * math.pi * 3), 0);
      case PieceMotion.plain:
        break;
    }
    // A loose piece drifts a little while it waits.
    if (out >= 1 && back == 0) {
      scatter += Offset(0, 3 * math.sin((ms - f.depart) / 180));
    }

    var centre = from.center + scatter;
    var w = from.width, h = from.height;
    if (back > 0 && to != null) {
      final e = Curves.easeInOutCubic.transform(back);
      final a = centre, b = to.center;
      final c = (a + b) / 2 + f.bend;
      // A quadratic curve from where it waited to its new place.
      centre = a * ((1 - e) * (1 - e)) + c * (2 * (1 - e) * e) + b * (e * e);
      w = ui.lerpDouble(w, to.width, e)!;
      h = ui.lerpDouble(h, to.height, e)!;
      // Rotates into place, a touch past and back.
      turn *= 1 - Curves.easeOutBack.transform(back);
      if (m == PieceMotion.roll) {
        turn = (to.center.dx - centre.dx) / math.max(8, from.shortestSide / 2);
      }
    }
    if (f.flip) {
      sx *= math.cos(math.pi * (out - back));
    }
    // Lifted: a little bigger, with a shadow on the bench below it.
    final raised = lift * (1 - Curves.easeIn.transform(back));
    final squash = settle > 0 ? 1 - 0.04 * math.sin(settle * math.pi) : 1.0;
    final s = 1 + 0.06 * raised;

    if (alpha == 1 && raised > 0.05) {
      canvas.drawRRect(
        _round(
          Rect.fromCenter(
            center: centre + const Offset(4, 9) * raised,
            width: w * 0.92,
            height: h * 0.92,
          ),
        ),
        Paint()
          ..color = effect.shadow.withValues(alpha: 0.22 * raised * opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 + 6 * raised),
      );
    }
    // A short shiver as it comes loose.
    final shiver = lift < 1 ? 0.03 * math.sin(lift * math.pi * 4) : 0.0;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(turn + shiver)
      ..skew(skew, 0)
      // Settling: a touch wider and shorter, then square again.
      ..scale(sx * s * (2 - squash), sy * s * squash)
      ..drawImageRect(
        image,
        f.src,
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        _image..color = Color.fromRGBO(255, 255, 255, opacity),
      )
      ..restore();
  }

  /// A few short amber sparks as a piece comes loose, and again as it
  /// lands.
  void _paintSparks(Canvas canvas, _Flight f, double ms) {
    if (f.sparkAngles.isEmpty) return;
    final tm = effect.timings;
    for (final (start, at) in [
      (f.depart + tm.detach * 0.6, f.piece.rect.bottomCenter),
      (f.back + f.dur, f.to?.bottomCenter),
    ]) {
      final age = (ms - start) / 240;
      if (at == null || age <= 0 || age >= 1) continue;
      final paint = Paint()
        ..color = effect.spark.withValues(alpha: 0.9 * (1 - age))
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      for (final a in f.sparkAngles) {
        final dir = Offset.fromDirection(a);
        final p = at + dir * (6 + 22 * age) + Offset(0, 14 * age * age);
        canvas.drawLine(p, p - dir * 5 * (1 - age), paint);
      }
    }
  }

  static RRect _round(Rect r) =>
      RRect.fromRectAndRadius(r, const Radius.circular(4));

  @override
  void dispose() {
    _disposed = true;
    final mine = {for (final f in _flights) f.piece.id};
    void release() => hiddenPieces.value = hiddenPieces.value.difference(mine);
    // Not while widgets are being built or torn down.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => release());
    } else {
      release();
    }
  }
}

extension on Path {
  void addRRectsOf(Iterable<Rect> rects) {
    for (final r in rects) {
      addRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)));
    }
  }
}
