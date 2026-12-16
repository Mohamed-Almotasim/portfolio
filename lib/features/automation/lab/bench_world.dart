import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/bench_art.dart';
import 'package:portfolio/features/automation/lab/lab_process.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';
import 'package:portfolio/features/automation/lab/race_stage.dart';

/// Line colour of every miniature: a 1.5 px dark outline, as on the
/// commissioned art (docs/automation.md).
const _outline = BenchColors.ink;

/// Paints the miniature world: painted terrain, the warehouse and the
/// customer's house, two roads, a station per checkpoint on each road,
/// car B's cable conduit, scenery and both vans. Everything is drawn from
/// [LabController]'s state ([workflow], the two frames, [elapsed]); the
/// painter decides nothing about timing. Light falls from the top left:
/// top faces are lighter, contact shadows fall down and to the right.
///
/// Each element tries [art] first and falls back to the painted version,
/// so commissioned artwork drops in without touching the simulation.
class RaceBoardPainter extends CustomPainter {
  RaceBoardPainter({
    required this.geometry,
    required this.tokens,
    required this.process,
    required this.workflow,
    required this.frameA,
    required this.frameB,
    required this.elapsed,
    required this.selectedTaskId,
    required this.highlightTaskId,
    this.art = const BenchArt(),
  }) : super(repaint: hiddenPieces);

  final StageGeometry geometry;
  final LabTokens tokens;
  final LabProcess process;
  final Workflow workflow;
  final CarFrame frameA;
  final CarFrame frameB;

  /// Race clock, for wheel turns and the driver's drumming.
  final double elapsed;
  final String? selectedTaskId;
  final String? highlightTaskId;
  final BenchArt art;

  /// Draws the art for [id] if there is any; true also when the prop is
  /// lifted off for the language change (then nothing is drawn).
  bool _art(Canvas canvas, Rect r, String id, [String? state]) =>
      boardPieces.lifted(canvas, r, id) || art.draw(canvas, r, id, state);

  StageGeometry get g => geometry;
  LabTokens get t => tokens;

  @override
  void paint(Canvas canvas, Size size) {
    boardPieces.begin();
    final terrain = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(LabShape.board - 8),
    );
    canvas
      ..save()
      ..clipRRect(terrain)
      ..drawRRect(terrain, Paint()..color = t.terrain);

    // The planted median between the two roads.
    _median(canvas);
    _backScenery(canvas);
    _warehouse(canvas, g.endpointRect(start: true));
    for (final lane in [0, 1]) {
      _road(canvas, lane);
    }
    // After the roads: they end in its yard.
    _house(canvas, g.endpointRect(start: false));
    _medianScenery(canvas);
    _conduit(canvas);
    for (final lane in [0, 1]) {
      for (final (i, task) in process.tasks.indexed) {
        final mode = lane == 0 ? TaskMode.manual : workflow.modeOf(task.id);
        _stopBar(canvas, lane, i + 1, task, mode);
        _station(canvas, lane, i + 1, task, mode);
      }
    }
    _van(canvas, 0, frameA);
    _van(canvas, 1, frameB);
    _frontScenery(canvas);
    canvas.restore();
  }

  // ---------------------------------------------------------------- terrain

  void _median(Canvas canvas) {
    final a = g.station(0, 0), b = g.station(1, g.stations - 1);
    final inset = (g.laneCross(1) - g.laneCross(0)) * 0.28;
    final r = g.vertical
        ? Rect.fromLTRB(
            math.min(a.dx, b.dx) + inset,
            a.dy,
            math.max(a.dx, b.dx) - inset,
            b.dy,
          )
        : Rect.fromLTRB(a.dx, a.dy + inset, b.dx, b.dy - inset);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          math.min(r.left, r.right),
          math.min(r.top, r.bottom),
          math.max(r.left, r.right),
          math.max(r.top, r.bottom),
        ),
        const Radius.circular(14),
      ),
      Paint()..color = t.terrainShade.withValues(alpha: 0.7),
    );
  }

  /// Midpoints between stations, where nothing else stands.
  Iterable<double> get _gaps sync* {
    for (var i = 0; i < g.stations - 1; i++) {
      yield (i + 0.5) / (g.stations - 1);
    }
  }

  void _backScenery(Canvas canvas) {
    if (g.vertical) return;
    // A row of trees behind car A's stations, where there is room.
    final y = g.prop(0, 1).dy - 34;
    if (y < 26) return;
    for (final (i, p) in _gaps.indexed) {
      if (i.isOdd) continue;
      final x = g.point(0, p).dx;
      _tree(canvas, Offset(x, y), 0.9 + (i % 3) * 0.08);
    }
  }

  void _medianScenery(Canvas canvas) {
    for (final (i, p) in _gaps.indexed) {
      if (i == 0 || i == g.stations - 2) continue;
      final c = (g.point(0, p) + g.point(1, p)) / 2;
      _hedge(canvas, c);
    }
  }

  void _frontScenery(Canvas canvas) {
    if (g.vertical) {
      // A lamp by the customer's gate.
      final p = g.point(1, 1) - g.forward * 34 + g.towardsB * 36;
      _streetLamp(canvas, p);
      return;
    }
    final y = g.prop(1, 1).dy + 40;
    if (y > g.size.height - 12) return;
    final gaps = _gaps.toList();
    _parkBench(canvas, Offset(g.point(1, gaps[1]).dx, y));
    _streetLamp(canvas, Offset(g.point(1, gaps[gaps.length - 2]).dx, y));
    _tree(canvas, Offset(g.point(1, gaps[3]).dx, y + 4), 1.05);
  }

  // ----------------------------------------------------------------- roads

  void _road(Canvas canvas, int lane) {
    final from = g.point(lane, 0) - g.forward * 34;
    final to = g.point(lane, 1) + g.forward * 40;
    const w = StageGeometry.roadWidth;
    // Kerbs, then asphalt.
    canvas
      ..drawLine(
        from,
        to,
        Paint()
          ..color = t.roadMark
          ..strokeWidth = w + 4
          ..strokeCap = StrokeCap.butt,
      )
      ..drawLine(
        from,
        to,
        Paint()
          ..color = t.road
          ..strokeWidth = w
          ..strokeCap = StrokeCap.butt,
      );
    final mark = Paint()
      ..color = t.roadMark.withValues(alpha: 0.75)
      ..strokeWidth = 1.6;
    final length = (to - from).distance;
    for (var d = 46.0; d < length - 46; d += 18) {
      canvas.drawLine(
        from + g.forward * d,
        from + g.forward * math.min(d + 8, length - 46),
        mark,
      );
    }
    _checkered(canvas, g.point(lane, 0) + g.forward * 18);
    _checkered(canvas, g.point(lane, 1) - g.forward * 18);
  }

  void _checkered(Canvas canvas, Offset centre) {
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(math.atan2(g.forward.dy, g.forward.dx));
    const cell = StageGeometry.roadWidth / 5;
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 5; col++) {
        canvas.drawRect(
          Rect.fromLTWH(
            -cell + row * cell,
            -StageGeometry.roadWidth / 2 + col * cell,
            cell,
            cell,
          ),
          Paint()..color = (row + col).isEven ? t.roadMark : t.road,
        );
      }
    }
    canvas.restore();
  }

  /// Where a car must halt for a person: a painted stop line, amber for
  /// work by hand, violet for a decision; none for the workflow.
  void _stopBar(
    Canvas canvas,
    int lane,
    int index,
    LabTask task,
    TaskMode mode,
  ) {
    if (mode == TaskMode.automated) return;
    final colour = task.staysHuman ? t.person : t.manual;
    final centre = g.station(lane, index) - g.forward * 22;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(math.atan2(g.forward.dy, g.forward.dx));
    const half = StageGeometry.roadWidth / 2;
    const stripe = StageGeometry.roadWidth / 5;
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(
        Rect.fromLTWH(-2.5, -half + i * stripe, 5, stripe),
        Paint()..color = i.isEven ? colour : t.roadMark,
      );
    }
    canvas.restore();
  }

  /// Car B's cable conduit, beside its road on the station side. One
  /// segment per hand-over, drawn from the same [wireStateOf] the process
  /// graph uses: a laid cable when the work flows, a dashed amber run when
  /// someone still carries it, two unplugged ends when it is missing.
  void _conduit(Canvas canvas) {
    final side = g.towardsB * g.conduitOffset;
    for (final c in process.connections) {
      final state = wireStateOf(workflow, c);
      if (state == WireState.open) continue;
      final a = g.station(1, _stationOf(c.from)) + side;
      final b = g.station(1, _stationOf(c.to)) + side;
      switch (state) {
        case WireState.flowing:
          canvas
            ..drawLine(
              a,
              b,
              Paint()
                ..color = t.lipOf(t.auto)
                ..strokeWidth = 7
                ..strokeCap = StrokeCap.round,
            )
            ..drawLine(
              a,
              b,
              Paint()
                ..color = t.auto
                ..strokeWidth = 4
                ..strokeCap = StrokeCap.round,
            );
          // Clamps along the run.
          final n = ((b - a).distance / 26).floor();
          for (var i = 1; i < n; i++) {
            final p = Offset.lerp(a, b, i / n)!;
            canvas.drawCircle(p, 2, Paint()..color = t.onAuto);
          }
        case WireState.byHand:
          _dashed(canvas, a, b, t.manual, 3);
        case WireState.missing:
          final dir = (b - a) / (b - a).distance;
          final cable = Paint()
            ..color = t.auto
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round;
          canvas
            ..drawLine(a, a + dir * 18, cable)
            ..drawLine(b - dir * 18, b, cable)
            ..drawCircle(a + dir * 21, 3.5, Paint()..color = t.auto)
            ..drawCircle(
              b - dir * 21,
              3.5,
              Paint()
                ..color = t.auto
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.6,
            );
        case WireState.open:
          break;
      }
    }
  }

  int _stationOf(String taskId) =>
      process.tasks.indexWhere((t) => t.id == taskId) + 1;

  void _dashed(Canvas canvas, Offset a, Offset b, Color color, double w) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    final length = (b - a).distance;
    final dir = (b - a) / length;
    for (var d = 0.0; d < length; d += 11) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + 5, length), paint);
    }
  }

  // --------------------------------------------------------------- objects

  Paint get _line => Paint()
    ..color = _outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  /// A soft contact shadow, down and to the right of a base.
  void _shadow(Canvas canvas, Offset base, double width) {
    canvas.drawOval(
      Rect.fromCenter(
        center: base + Offset(width * 0.12, 1.5),
        width: width * 1.1,
        height: math.max(5, width * 0.18),
      ),
      Paint()..color = t.shadow.withValues(alpha: t.night ? 0.32 : 0.16),
    );
  }

  /// An upright block seen from the front and a little above: its lit top
  /// face, then its front face, both outlined.
  void _block(
    Canvas canvas,
    Rect front,
    Color fill, {
    double depth = 5,
    double radius = 2,
    bool shadow = true,
  }) {
    if (shadow) _shadow(canvas, front.bottomCenter, front.width);
    final top = Path()
      ..moveTo(front.left, front.top)
      ..lineTo(front.left + depth * 0.6, front.top - depth)
      ..lineTo(front.right + depth * 0.6, front.top - depth)
      ..lineTo(front.right, front.top)
      ..close();
    final face = RRect.fromRectAndCorners(
      front,
      bottomLeft: Radius.circular(radius),
      bottomRight: Radius.circular(radius),
    );
    canvas
      ..drawPath(top, Paint()..color = t.topOf(fill))
      ..drawPath(top, _line..strokeWidth = 1.2)
      ..drawRRect(face, Paint()..color = fill)
      ..drawRRect(face, _line);
  }

  void _tree(Canvas canvas, Offset base, double s) {
    final r = Rect.fromCenter(
      center: base - Offset(0, 16 * s),
      width: 30 * s,
      height: 34 * s,
    );
    if (_art(canvas, r, BenchArtIds.tree)) return;
    _shadow(canvas, base, 22 * s);
    final leaf = Color.lerp(t.terrainShade, t.shadow, 0.28)!;
    canvas
      ..drawRect(
        Rect.fromCenter(
          center: base - Offset(0, 5 * s),
          width: 4 * s,
          height: 10 * s,
        ),
        Paint()..color = t.plyEdge,
      )
      ..drawCircle(base - Offset(0, 18 * s), 11 * s, Paint()..color = leaf)
      ..drawCircle(base - Offset(0, 18 * s), 11 * s, _line..strokeWidth = 1.2)
      ..drawCircle(
        base - Offset(3.5 * s, 22 * s),
        4.5 * s,
        Paint()..color = t.topOf(leaf).withValues(alpha: 0.7),
      );
  }

  void _hedge(Canvas canvas, Offset c) {
    final r = Rect.fromCenter(center: c, width: 26, height: 12);
    if (_art(canvas, r, BenchArtIds.hedge)) return;
    // A clump of three bushes, lit from the top left.
    _shadow(canvas, c + const Offset(0, 6), 24);
    final leaf = Color.lerp(t.terrainShade, t.shadow, 0.25)!;
    for (final (dx, dy, rad) in const [
      (-7.0, 1.0, 6.0),
      (7.0, 1.0, 6.0),
      (0.0, -3.0, 7.0),
    ]) {
      final p = c + Offset(dx, dy);
      canvas
        ..drawCircle(p, rad, Paint()..color = leaf)
        ..drawCircle(p, rad, _line..strokeWidth = 1.1)
        ..drawCircle(
          p - Offset(rad * 0.35, rad * 0.35),
          rad * 0.4,
          Paint()..color = t.topOf(leaf).withValues(alpha: 0.6),
        );
    }
  }

  void _streetLamp(Canvas canvas, Offset base) {
    final r = Rect.fromLTWH(base.dx - 10, base.dy - 46, 20, 46);
    if (t.night) {
      canvas.drawOval(
        Rect.fromCenter(
          center: base + const Offset(0, -2),
          width: 70,
          height: 22,
        ),
        Paint()..color = t.lamp.withValues(alpha: 0.22),
      );
    }
    if (_art(canvas, r, BenchArtIds.lamp, t.night ? 'on' : 'off')) return;
    _shadow(canvas, base, 10);
    final head = base - const Offset(0, 40);
    canvas
      ..drawLine(
        base,
        head,
        Paint()
          ..color = t.road
          ..strokeWidth = 3,
      )
      ..drawLine(
        head,
        head + const Offset(7, 0),
        Paint()
          ..color = t.road
          ..strokeWidth = 3,
      )
      ..drawCircle(
        head + const Offset(8, 3),
        3.5,
        Paint()..color = t.night ? t.lamp : t.roadMark,
      )
      ..drawCircle(head + const Offset(8, 3), 3.5, _line..strokeWidth = 1);
  }

  void _parkBench(Canvas canvas, Offset base) {
    final r = Rect.fromCenter(
      center: base - const Offset(0, 6),
      width: 30,
      height: 14,
    );
    if (_art(canvas, r, BenchArtIds.bench)) return;
    _shadow(canvas, base, 26);
    final leg = Paint()
      ..color = t.road
      ..strokeWidth = 2;
    canvas
      ..drawLine(base + const Offset(-11, 0), base + const Offset(-11, -7), leg)
      ..drawLine(base + const Offset(11, 0), base + const Offset(11, -7), leg);
    _block(
      canvas,
      Rect.fromCenter(center: base - const Offset(0, 8), width: 30, height: 3),
      t.ply,
      depth: 3,
      shadow: false,
    );
    _block(
      canvas,
      Rect.fromCenter(center: base - const Offset(0, 14), width: 30, height: 3),
      t.ply,
      depth: 1,
      shadow: false,
    );
  }

  void _pallets(Canvas canvas, Offset base) {
    final r = Rect.fromCenter(
      center: base - const Offset(0, 8),
      width: 30,
      height: 18,
    );
    if (_art(canvas, r, BenchArtIds.pallets)) return;
    for (var i = 0; i < 2; i++) {
      _block(
        canvas,
        Rect.fromCenter(
          center: base - Offset(0, 3 + i * 6.0),
          width: 24,
          height: 4,
        ),
        i == 0 ? t.plyEdge : t.ply,
        depth: 3,
        shadow: i == 0,
      );
    }
    _parcelBox(
      canvas,
      Rect.fromCenter(center: base - const Offset(0, 15), width: 12, height: 8),
    );
  }

  void _parcelBox(Canvas canvas, Rect r) {
    if (_art(canvas, r, BenchArtIds.parcel)) return;
    _block(canvas, r, t.ply, depth: 3, radius: 1, shadow: false);
    canvas.drawLine(
      Offset(r.center.dx, r.top),
      Offset(r.center.dx, r.bottom),
      Paint()
        ..color = t.plyEdge
        ..strokeWidth = 1.4,
    );
  }

  // ------------------------------------------------------------ endpoints

  void _warehouse(Canvas canvas, Rect r) {
    final body = g.vertical
        ? Rect.fromLTRB(r.left + 4, r.top + 10, r.right - 4, r.bottom - 6)
        : Rect.fromLTRB(
            r.left + 12,
            g.laneCross(0) - 34,
            r.right - 2,
            g.laneCross(1) + 26,
          ).intersect(Offset.zero & g.size);
    if (_art(canvas, body, BenchArtIds.warehouse, t.night ? 'night' : 'day')) {
      return;
    }
    // Concrete apron.
    canvas.drawRRect(
      RRect.fromRectAndRadius(body.inflate(6), const Radius.circular(8)),
      Paint()..color = Color.lerp(t.terrain, t.roadMark, 0.45)!,
    );
    // Painted sheet metal under a darker eave.
    final metal = Color.lerp(t.panel, t.terrainShade, 0.35)!;
    _block(canvas, body, metal, depth: 8, radius: 3);
    canvas.drawRect(
      Rect.fromLTWH(body.left, body.top, body.width, 5),
      Paint()..color = Color.lerp(t.road, metal, 0.35)!,
    );
    // Corrugated cladding.
    final rib = Paint()
      ..color = t.line
      ..strokeWidth = 1;
    if (g.vertical) {
      for (var y = body.top + 6; y < body.bottom - 3; y += 6) {
        canvas.drawLine(
          Offset(body.left + 2, y),
          Offset(body.right - 2, y),
          rib,
        );
      }
    } else {
      for (var x = body.left + 6; x < body.right - 3; x += 6) {
        canvas.drawLine(
          Offset(x, body.top + 2),
          Offset(x, body.bottom - 2),
          rib,
        );
      }
    }
    // A roll-up door where each road leaves, with a lamp above it.
    for (final lane in [0, 1]) {
      final s = g.station(lane, 0);
      final door = g.vertical
          ? Rect.fromCenter(
              center: Offset(s.dx, body.bottom - 13),
              width: 24,
              height: 20,
            )
          : Rect.fromCenter(
              center: Offset(body.right - body.width * 0.3, s.dy),
              width: body.width * 0.52,
              height: 22,
            );
      canvas.drawRect(door, Paint()..color = t.road);
      for (var y = door.top + 4; y < door.bottom; y += 4) {
        canvas.drawLine(
          Offset(door.left, y),
          Offset(door.right, y),
          Paint()
            ..color = t.roadMark.withValues(alpha: 0.25)
            ..strokeWidth = 1,
        );
      }
      canvas.drawRect(door, _line..strokeWidth = 1.2);
      final light = Offset(door.center.dx, door.top - 5);
      canvas.drawCircle(
        light,
        2.2,
        Paint()..color = t.night ? t.lamp : t.inkMute,
      );
      if (t.night) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(door.center.dx, door.bottom + 6),
            width: 40,
            height: 12,
          ),
          Paint()..color = t.lamp.withValues(alpha: 0.18),
        );
      }
    }
    if (!g.vertical) {
      _pallets(canvas, Offset(body.center.dx - 4, body.bottom + 22));
    }
  }

  void _house(Canvas canvas, Rect r) {
    // The yard both roads end in.
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(12)),
      Paint()..color = Color.lerp(t.terrain, t.roadMark, 0.3)!,
    );
    final centre = g.vertical
        ? r.center
        : Offset(r.center.dx + 2, (g.laneCross(0) + g.laneCross(1)) / 2 + 6);
    final body = Rect.fromCenter(center: centre, width: 46, height: 32);
    final whole = Rect.fromLTRB(
      body.left - 6,
      body.top - 24,
      body.right + 6,
      body.bottom,
    );
    final state = frameA.delivered || frameB.delivered ? 'received' : 'waiting';
    if (!_art(canvas, whole, BenchArtIds.house, state)) {
      _block(canvas, body, t.panel, depth: 0);
      final roofColour = Color.lerp(t.brake, t.shadow, 0.35)!;
      final roof = Path()
        ..moveTo(body.left - 6, body.top + 1)
        ..lineTo(body.left + 6, body.top - 20)
        ..lineTo(body.right - 6, body.top - 20)
        ..lineTo(body.right + 6, body.top + 1)
        ..close();
      canvas
        ..drawPath(roof, Paint()..color = roofColour)
        ..drawPath(roof, _line)
        ..drawLine(
          Offset(body.left + 6, body.top - 20),
          Offset(body.right - 6, body.top - 20),
          Paint()
            ..color = t.topOf(roofColour)
            ..strokeWidth = 2.5,
        );
      // Door and a window that lights up after hours.
      final door = Rect.fromLTWH(body.left + 8, body.bottom - 20, 11, 20);
      final window = Rect.fromLTWH(body.right - 19, body.top + 7, 12, 10);
      canvas
        ..drawRect(door, Paint()..color = t.plyEdge)
        ..drawRect(door, _line..strokeWidth = 1.2)
        ..drawRect(
          window,
          Paint()
            ..color = t.night ? t.lamp : Color.lerp(t.auto, t.panel, 0.75)!,
        )
        ..drawRect(window, _line..strokeWidth = 1.2)
        ..drawLine(
          window.topCenter,
          window.bottomCenter,
          _line..strokeWidth = 1,
        );
      if (t.night) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(window.center.dx, body.bottom + 6),
            width: 44,
            height: 12,
          ),
          Paint()..color = t.lamp.withValues(alpha: 0.2),
        );
      }
      // Mailbox at the gate.
      final post = Offset(body.left - 12, body.bottom);
      _shadow(canvas, post, 8);
      canvas.drawLine(
        post,
        post - const Offset(0, 12),
        Paint()
          ..color = t.road
          ..strokeWidth = 2,
      );
      _block(
        canvas,
        Rect.fromCenter(
          center: post - const Offset(0, 15),
          width: 10,
          height: 7,
        ),
        t.brake,
        depth: 2,
        shadow: false,
      );
    }
    // The customer at the door: waiting, then holding the parcel and
    // waving once both vans have arrived.
    final who = Offset(body.left + 13.5, body.bottom + 12);
    _person(
      canvas,
      who,
      coat: t.personTint,
      holding: frameA.delivered || frameB.delivered,
      waving: frameA.delivered && frameB.delivered,
    );
  }

  // ---------------------------------------------------------------- people

  /// A small standing figure, feet at [feet].
  void _person(
    Canvas canvas,
    Offset feet, {
    required Color coat,
    bool clipboard = false,
    bool holding = false,
    bool waving = false,
  }) {
    final r = Rect.fromLTWH(feet.dx - 6, feet.dy - 22, 12, 22);
    if (_art(canvas, r, BenchArtIds.worker, clipboard ? 'clipboard' : null)) {
      return;
    }
    _shadow(canvas, feet, 9);
    final skin = Color.lerp(t.ply, BenchColors.white, 0.25)!;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(feet.dx - 4, feet.dy - 15, 8, 11),
      const Radius.circular(3),
    );
    final legs = Paint()
      ..color = t.road
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(feet + const Offset(-2, 0), feet + const Offset(-2, -5), legs)
      ..drawLine(feet + const Offset(2, 0), feet + const Offset(2, -5), legs)
      ..drawRRect(body, Paint()..color = coat)
      ..drawRRect(body, _line..strokeWidth = 1.1)
      ..drawCircle(feet - const Offset(0, 18.5), 3.4, Paint()..color = skin)
      ..drawCircle(feet - const Offset(0, 18.5), 3.4, _line..strokeWidth = 1.1);
    if (waving) {
      canvas.drawLine(
        feet + const Offset(4, -13),
        feet + const Offset(8, -21),
        Paint()
          ..color = coat
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
    if (clipboard) {
      canvas
        ..drawRect(
          Rect.fromLTWH(feet.dx + 3, feet.dy - 13, 5, 7),
          Paint()..color = t.paper,
        )
        ..drawRect(
          Rect.fromLTWH(feet.dx + 3, feet.dy - 13, 5, 7),
          _line..strokeWidth = 0.9,
        );
    }
    if (holding) {
      _parcelBox(canvas, Rect.fromLTWH(feet.dx - 5, feet.dy - 12, 10, 6));
    }
  }

  // -------------------------------------------------------------- stations

  /// One checkpoint on one road. The base object says which task it is;
  /// the fittings say how it is handled: a worker in amber beside it (by
  /// hand), a cobalt module on it and a drop cable (the workflow), a
  /// seated person in a violet-roofed booth (a decision, always).
  void _station(
    Canvas canvas,
    int lane,
    int index,
    LabTask task,
    TaskMode mode,
  ) {
    final c = g.prop(lane, index);
    final automated = mode == TaskMode.automated;
    final base = c + const Offset(0, 14);
    final marked = task.id == highlightTaskId || task.id == selectedTaskId;
    if (marked) {
      final ring = Paint()
        ..color = t.night ? t.lamp : t.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      final path = Path()
        ..addOval(
          Rect.fromCenter(
            center: base - const Offset(0, 2),
            width: 64,
            height: 22,
          ),
        );
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, d + 4), ring);
        }
      }
    }
    // Car B's stations in the workflow drop a cable to the conduit.
    if (lane == 1 && mode != TaskMode.manual) {
      final conduit = g.station(1, index) + g.towardsB * g.conduitOffset;
      canvas.drawLine(
        conduit,
        Offset(conduit.dx, conduit.dy) + (c - conduit) * 0.55,
        Paint()
          ..color = t.auto
          ..strokeWidth = 2.5,
      );
    }
    final state = switch (mode) {
      TaskMode.automated => 'automated',
      TaskMode.person => 'person',
      TaskMode.manual => 'manual',
    };
    final frame = Rect.fromCenter(center: c, width: 44, height: 40);
    if (!_art(canvas, frame, BenchArtIds.station(task.id), state)) {
      switch (task.id) {
        case 'payment':
          _barrier(canvas, base, raised: automated);
        case 'approval':
          _booth(canvas, base, inWorkflow: mode == TaskMode.person);
        case 'courier':
          _scale(canvas, base);
        case 'notify':
          _mailbox(canvas, base, sent: automated);
        default:
          _kiosk(canvas, base, lit: automated);
      }
      if (automated) _module(canvas, base + const Offset(9, -26));
    }
    if (mode == TaskMode.manual && !task.staysHuman) {
      _person(
        canvas,
        base +
            Offset(g.vertical ? 0 : 22, g.vertical ? 0 : 2) +
            (g.vertical ? g.towardsB * (lane == 0 ? -20 : 20) : Offset.zero),
        coat: t.manual,
        clipboard: true,
      );
    }
  }

  /// The cobalt automation module fitted on a station: a box with a lit
  /// lamp and a bolt.
  void _module(Canvas canvas, Offset c) {
    final r = Rect.fromCenter(center: c, width: 14, height: 10);
    _block(canvas, r, t.auto, depth: 3, shadow: false);
    final bolt = Path()
      ..moveTo(c.dx + 1, c.dy - 3.5)
      ..lineTo(c.dx - 2, c.dy + 0.5)
      ..lineTo(c.dx + 0.5, c.dy + 0.5)
      ..lineTo(c.dx - 1, c.dy + 3.5);
    canvas.drawPath(
      bolt,
      Paint()
        ..color = t.onAuto
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Order entry: a kiosk with a screen; lit when the workflow runs it.
  void _kiosk(Canvas canvas, Offset base, {required bool lit}) {
    _block(
      canvas,
      Rect.fromCenter(center: base - const Offset(0, 4), width: 10, height: 8),
      t.road,
      depth: 2,
    );
    final head = Rect.fromCenter(
      center: base - const Offset(0, 17),
      width: 24,
      height: 18,
    );
    _block(canvas, head, t.panel, depth: 4, shadow: false);
    final screen = head.deflate(4);
    canvas
      ..drawRect(screen, Paint()..color = lit ? t.autoTint : t.road)
      ..drawRect(screen, _line..strokeWidth = 1);
    final text = Paint()
      ..color = lit
          ? t.autoText
          : t.roadMark.withValues(alpha: t.night ? 0.8 : 0.5)
      ..strokeWidth = 1.2;
    canvas
      ..drawLine(
        screen.topLeft + const Offset(2, 3),
        screen.topRight + const Offset(-5, 3),
        text,
      )
      ..drawLine(
        screen.topLeft + const Offset(2, 6.5),
        screen.topRight + const Offset(-8, 6.5),
        text,
      );
  }

  /// Payment check: a booth and a barrier; the arm lifts for the workflow.
  void _barrier(Canvas canvas, Offset base, {required bool raised}) {
    final booth = Rect.fromCenter(
      center: base - const Offset(8, 13),
      width: 15,
      height: 24,
    );
    _block(canvas, booth, t.panel, depth: 4);
    canvas
      ..drawRect(
        Rect.fromLTWH(booth.left + 3, booth.top + 4, booth.width - 6, 7),
        Paint()..color = t.night ? t.lamp : Color.lerp(t.auto, t.panel, 0.75)!,
      )
      ..drawRect(
        Rect.fromLTWH(booth.left + 3, booth.top + 4, booth.width - 6, 7),
        _line..strokeWidth = 1,
      );
    final pivot = base + const Offset(5, -10);
    canvas.drawLine(
      pivot + const Offset(0, 10),
      pivot,
      Paint()
        ..color = t.road
        ..strokeWidth = 3,
    );
    final angle = raised ? -1.15 : 0.0;
    final dir = Offset(math.cos(angle), math.sin(angle));
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(
        pivot + dir * (i * 6.5),
        pivot + dir * (i * 6.5 + 6.5),
        Paint()
          ..color = i.isEven ? t.roadMark : t.brake
          ..strokeWidth = 3.5,
      );
    }
    canvas.drawCircle(pivot, 2.5, Paint()..color = t.road);
  }

  /// Approval: a booth with a violet roof and the person who decides,
  /// seated behind the window. In the workflow it gains a cable socket;
  /// the person stays.
  void _booth(Canvas canvas, Offset base, {required bool inWorkflow}) {
    final body = Rect.fromCenter(
      center: base - const Offset(0, 12),
      width: 28,
      height: 24,
    );
    _block(canvas, body, t.panel, depth: 0);
    final roof = Path()
      ..moveTo(body.left - 4, body.top + 1)
      ..lineTo(body.left + 2, body.top - 8)
      ..lineTo(body.right + 2, body.top - 8)
      ..lineTo(body.right + 4, body.top + 1)
      ..close();
    canvas
      ..drawPath(roof, Paint()..color = t.person)
      ..drawPath(roof, _line..strokeWidth = 1.2);
    final window = Rect.fromLTWH(
      body.left + 4,
      body.top + 4,
      body.width - 8,
      11,
    );
    canvas.drawRect(window, Paint()..color = t.night ? t.lamp : t.personTint);
    // The person: head and shoulders.
    final skin = Color.lerp(t.ply, BenchColors.white, 0.25)!;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(window.center.dx - 5, window.bottom - 5, 10, 5),
          const Radius.circular(2.5),
        ),
        Paint()..color = t.person,
      )
      ..drawCircle(
        Offset(window.center.dx, window.bottom - 7.5),
        2.8,
        Paint()..color = skin,
      )
      ..drawRect(window, _line..strokeWidth = 1);
    // A decision mark on the roof: the diamond.
    final d = Offset(body.right - 3, body.top - 12);
    canvas
      ..drawPath(
        Path()
          ..moveTo(d.dx, d.dy - 4.5)
          ..lineTo(d.dx + 4.5, d.dy)
          ..lineTo(d.dx, d.dy + 4.5)
          ..lineTo(d.dx - 4.5, d.dy)
          ..close(),
        Paint()..color = t.person,
      )
      ..drawPath(
        Path()
          ..moveTo(d.dx, d.dy - 4.5)
          ..lineTo(d.dx + 4.5, d.dy)
          ..lineTo(d.dx, d.dy + 4.5)
          ..lineTo(d.dx - 4.5, d.dy)
          ..close(),
        _line..strokeWidth = 1,
      );
    if (inWorkflow) {
      final socket = Offset(body.right + 3, body.bottom - 5);
      canvas
        ..drawCircle(socket, 3.5, Paint()..color = t.auto)
        ..drawCircle(socket, 3.5, _line..strokeWidth = 1)
        ..drawCircle(socket, 1.2, Paint()..color = t.onAuto);
    }
  }

  /// Courier booking: a parcel scale with the day's parcels.
  void _scale(Canvas canvas, Offset base) {
    _block(
      canvas,
      Rect.fromCenter(center: base - const Offset(0, 2), width: 30, height: 5),
      t.road,
      depth: 4,
    );
    _parcelBox(canvas, Rect.fromLTWH(base.dx - 13, base.dy - 15, 12, 10));
    _parcelBox(canvas, Rect.fromLTWH(base.dx, base.dy - 13, 11, 8));
    _parcelBox(canvas, Rect.fromLTWH(base.dx - 8, base.dy - 25, 11, 9));
  }

  /// Customer email: a post box; its flag is up once the workflow sends.
  void _mailbox(Canvas canvas, Offset base, {required bool sent}) {
    _shadow(canvas, base, 10);
    canvas.drawLine(
      base,
      base - const Offset(0, 14),
      Paint()
        ..color = t.road
        ..strokeWidth = 3,
    );
    final box = Rect.fromCenter(
      center: base - const Offset(0, 20),
      width: 22,
      height: 13,
    );
    _block(
      canvas,
      box,
      Color.lerp(t.brake, t.shadow, 0.1)!,
      depth: 3,
      radius: 4,
      shadow: false,
    );
    canvas.drawLine(
      Offset(box.left + 4, box.center.dy),
      Offset(box.right - 6, box.center.dy),
      Paint()
        ..color = t.shadow.withValues(alpha: 0.5)
        ..strokeWidth = 1.5,
    );
    final pole = Offset(box.right + 1, box.center.dy + 3);
    final tip = sent ? pole - const Offset(0, 13) : pole + const Offset(9, 0);
    canvas
      ..drawLine(
        pole,
        tip,
        Paint()
          ..color = t.road
          ..strokeWidth = 1.5,
      )
      ..drawRect(
        sent
            ? Rect.fromLTWH(tip.dx, tip.dy, 7, 5)
            : Rect.fromLTWH(tip.dx - 5, tip.dy, 5, 7),
        Paint()..color = t.manual,
      );
  }

  // ------------------------------------------------------------------ vans

  void _van(Canvas canvas, int lane, CarFrame frame) {
    final at = g.point(lane, frame.progress);
    final leg = frame.leg;
    final distance = frame.progress * g.length;
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    if (g.vertical) {
      canvas.rotate(math.pi / 2);
    } else if (g.rtl) {
      canvas.scale(-1, 1);
    }
    canvas.scale(1.05);
    final id = lane == 0 ? BenchArtIds.vanA : BenchArtIds.vanB;
    final drawn = _art(
      canvas,
      const Rect.fromLTRB(-26, -24, 26, 16),
      id,
      frame.stopped ? 'brake' : null,
    );
    if (!drawn) {
      paintVan(
        canvas,
        tokens: t,
        body: lane == 0 ? t.manual : t.auto,
        letter: lane == 0 ? 'A' : 'B',
        workflowFittings: lane == 1,
        wheelTurn: distance / 6,
        driving: leg != null && leg.kind == LegKind.drive && frame.progress > 0,
        braking: frame.stopped,
        beacon: leg?.kind == LegKind.automatedCheck,
        driverOut: leg?.kind == LegKind.manualWork,
        drumming: leg?.kind == LegKind.handover && (elapsed * 3).floor().isEven,
        mirrored: !g.vertical && g.rtl,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RaceBoardPainter old) => true;
}

/// One delivery van, side-on, nose towards +x, centred on the origin,
/// about 48 × 32. Both vans share this body; only the fittings differ:
/// car B carries a roof beacon and a cable socket. Physical tells:
/// wheels turn with distance, the body bobs while driving and dips when it
/// brakes, brake lights come on at a stop, headlights after hours. While
/// someone works by hand, the driver stands beside the van with the
/// clipboard; while a hand-over is missing, the driver drums on the roof.
void paintVan(
  Canvas canvas, {
  required LabTokens tokens,
  required Color body,
  required String letter,
  bool workflowFittings = false,
  double wheelTurn = 0,
  bool driving = false,
  bool braking = false,
  bool beacon = false,
  bool driverOut = false,
  bool drumming = false,
  bool mirrored = false,
}) {
  final t = tokens;
  final line = Paint()
    ..color = _outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..strokeJoin = StrokeJoin.round;

  // Contact shadow.
  canvas.drawOval(
    const Rect.fromLTRB(-22, 10, 26, 17),
    Paint()..color = t.shadow.withValues(alpha: t.night ? 0.4 : 0.22),
  );
  if (t.night) {
    // Headlight beam on the road ahead.
    canvas.drawPath(
      Path()
        ..moveTo(22, 2)
        ..lineTo(52, -4)
        ..lineTo(52, 12)
        ..close(),
      Paint()..color = t.lamp.withValues(alpha: 0.22),
    );
  }

  canvas.save();
  // Suspension: a small bob while driving, a nose dip when braking.
  final bob = driving ? math.sin(wheelTurn * 2.1) * 0.45 : 0.0;
  canvas.translate(0, bob);
  if (braking) {
    canvas
      ..translate(14, 8)
      ..rotate(0.025)
      ..translate(-14, -8);
  }

  final fill = Paint()..color = body;
  final box = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-22, -13, 6, 8),
    const Radius.circular(3),
  );
  final cab = Path()
    ..moveTo(6, -7)
    ..lineTo(13, -7)
    ..quadraticBezierTo(19, -6, 22, 1)
    ..lineTo(22, 8)
    ..lineTo(6, 8)
    ..close();
  final window = Path()
    ..moveTo(8.5, -5)
    ..lineTo(13, -5)
    ..quadraticBezierTo(17, -4.5, 19, 0)
    ..lineTo(8.5, 0)
    ..close();
  // Roof face (lit), then the sides.
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-21, -16, 6, -12),
        const Radius.circular(2),
      ),
      Paint()..color = t.topOf(body),
    )
    ..drawRRect(box, fill)
    ..drawRRect(box, line)
    ..drawPath(cab, fill)
    ..drawPath(cab, line)
    ..drawPath(
      window,
      Paint()..color = Color.lerp(t.road, t.roadMark, t.night ? 0.25 : 0.55)!,
    )
    ..drawPath(window, line..strokeWidth = 1);
  // The driver, at the wheel.
  if (!driverOut) {
    canvas
      ..drawCircle(
        const Offset(11.5, -2),
        2.3,
        Paint()..color = Color.lerp(t.ply, BenchColors.white, 0.25)!,
      )
      ..drawRect(
        const Rect.fromLTWH(9.5, -0.2, 4, 0.2),
        Paint()..color = t.road,
      );
  }
  if (!workflowFittings) {
    // A clipboard on the dash.
    canvas.drawRect(
      const Rect.fromLTWH(16, -3, 2.2, 3),
      Paint()..color = t.paper,
    );
  }

  // Lane letter on the box side, readable when mirrored.
  final plate = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-16, -8, 12, 11),
    const Radius.circular(2.5),
  );
  canvas.drawRRect(plate, Paint()..color = t.paper);
  final tp = TextPainter(
    text: TextSpan(
      text: letter,
      style: const TextStyle(
        color: BenchColors.paperInk,
        fontSize: 9,
        fontWeight: FontWeight.w700,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  canvas
    ..save()
    ..translate(plate.center.dx, plate.center.dy);
  if (mirrored) canvas.scale(-1, 1);
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
  tp.dispose();

  // The parcel, strapped to the roof.
  const parcel = Rect.fromLTWH(-15, -22, 13, 6);
  canvas
    ..drawRect(parcel, Paint()..color = t.ply)
    ..drawRect(parcel, line..strokeWidth = 1)
    ..drawLine(
      const Offset(-8.5, -22),
      const Offset(-8.5, -16),
      Paint()
        ..color = t.plyEdge
        ..strokeWidth = 1.2,
    );

  if (workflowFittings) {
    // Roof beacon and a cable socket on the side.
    const lamp = Rect.fromLTWH(8, -10.5, 5, 3.5);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(lamp, const Radius.circular(1.5)),
        Paint()..color = beacon ? t.lamp : t.autoTint,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(lamp, const Radius.circular(1.5)),
        line..strokeWidth = 0.9,
      )
      ..drawCircle(const Offset(1.5, 3.5), 2, Paint()..color = t.road)
      ..drawCircle(const Offset(1.5, 3.5), 0.8, Paint()..color = t.autoTint);
    if (beacon) {
      canvas.drawCircle(
        lamp.center,
        6,
        Paint()..color = t.lamp.withValues(alpha: 0.3),
      );
    }
  }

  // Lights: tail (brake) and head.
  canvas
    ..drawRect(
      const Rect.fromLTWH(-23.2, -3, 1.8, 4),
      Paint()..color = braking ? t.brake : Color.lerp(t.brake, t.shadow, 0.5)!,
    )
    ..drawRect(
      const Rect.fromLTWH(20.8, 1.5, 1.6, 2.5),
      Paint()..color = t.night ? t.lamp : t.roadMark,
    );
  canvas.restore();

  // Wheels turn with the distance driven.
  for (final x in [-13.0, 13.0]) {
    final c = Offset(x, 9);
    canvas
      ..drawCircle(c, 5, Paint()..color = t.road)
      ..drawCircle(c, 5, line..strokeWidth = 1)
      ..drawCircle(c, 2, Paint()..color = t.roadMark);
    final spoke = Offset(math.cos(wheelTurn), math.sin(wheelTurn)) * 3.6;
    canvas.drawLine(
      c - spoke,
      c + spoke,
      Paint()
        ..color = t.roadMark
        ..strokeWidth = 1,
    );
  }

  final skin = Color.lerp(t.ply, BenchColors.white, 0.25)!;
  if (driverOut) {
    // The driver stands at the back with the clipboard.
    const feet = Offset(-29, 14);
    canvas
      ..drawLine(
        feet + const Offset(-1.5, 0),
        feet + const Offset(-1.5, -5),
        Paint()
          ..color = t.road
          ..strokeWidth = 1.8,
      )
      ..drawLine(
        feet + const Offset(1.5, 0),
        feet + const Offset(1.5, -5),
        Paint()
          ..color = t.road
          ..strokeWidth = 1.8,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(feet.dx - 3.5, feet.dy - 14, 7, 10),
          const Radius.circular(2.5),
        ),
        Paint()..color = Color.lerp(body, t.shadow, 0.15)!,
      )
      ..drawCircle(feet - const Offset(0, 17), 3, Paint()..color = skin)
      ..drawCircle(feet - const Offset(0, 17), 3, line..strokeWidth = 0.9)
      ..drawRect(
        Rect.fromLTWH(feet.dx + 2.5, feet.dy - 12, 4.5, 6),
        Paint()..color = t.paper,
      );
  }
  if (drumming) {
    // A hand tapping on the cab roof.
    canvas
      ..drawLine(
        const Offset(13, -4),
        const Offset(15.5, -9.5),
        Paint()
          ..color = skin
          ..strokeWidth = 1.6,
      )
      ..drawCircle(const Offset(15.5, -9.5), 1.4, Paint()..color = skin);
  }
}
