import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/bench_art.dart';
import 'package:portfolio/features/automation/lab/bench_world.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/lab_process.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';

/// Simulated time units per real second while the race runs.
const raceUnitsPerSecond = 8.0;

/// The experiment: a miniature delivery town on a plywood board. Wide
/// stages run the roads across (in reading order); narrow ones run them
/// down the board, side by side.
///
/// Everything is drawn from [LabController]'s state: the vans sit where
/// [frameAt] puts them. Artwork lives only in [RaceBoardPainter] (and the
/// optional [BenchArt]); changing it never touches the simulation.
class RaceStage extends ConsumerWidget {
  const RaceStage({super.key});

  /// Stage width from which the roads run across.
  static const wideWidth = 720.0;

  /// The plywood rim around the painted terrain; the bottom edge is the
  /// board's front face.
  static const rim = EdgeInsets.fromLTRB(9, 9, 9, 16);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lab = ref.watch(labControllerProvider);
    final controller = ref.read(labControllerProvider.notifier);
    final art = ref.watch(benchArtProvider);
    final process = controller.process;
    final frameA = frameAt(
      controller.manualPlan,
      lab.elapsed,
      stations: controller.stations,
    );
    final frameB = frameAt(
      controller.workflowPlan,
      lab.elapsed,
      stations: controller.stations,
    );
    final tokens = LabTokens.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return _RaceDriver(
      child: Semantics(
        container: true,
        label:
            '${context.lab('Miniature delivery town: two vans race from the '
            '${process.origin.toLowerCase()} to the '
            '${process.destination.toLowerCase()}.')} '
            '${context.lab(_spoken('Car A', frameA, process))} '
            '${context.lab(_spoken('Car B', frameB, process))}',
        child: CustomPaint(
          painter: _SlabPainter(tokens),
          child: Padding(
            padding: rim,
            child: LayoutBuilder(
              builder: (context, c) {
                final vertical = c.maxWidth < wideWidth - rim.horizontal;
                // A bigger board is a closer look at the same town, not a
                // sparser one: the world is laid out on a logical board and
                // scaled up to fill the real one.
                final k = vertical
                    ? (c.maxWidth / 340).clamp(1.0, 1.3)
                    : math
                          .min(c.maxHeight / 400, c.maxWidth / 760)
                          .clamp(1.0, 1.5);
                final logical = Size(c.maxWidth / k, c.maxHeight / k);
                final geometry = StageGeometry(
                  logical,
                  vertical: vertical,
                  rtl: rtl,
                  stations: controller.stations,
                );
                return Align(
                  alignment: Alignment.topLeft,
                  child: Transform.scale(
                    scale: k,
                    alignment: Alignment.topLeft,
                    child: SizedBox.fromSize(
                      size: logical,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: PieceBoard(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: RaceBoardPainter(
                                    geometry: geometry,
                                    tokens: tokens,
                                    process: process,
                                    workflow: lab.workflow,
                                    frameA: frameA,
                                    frameB: frameB,
                                    elapsed: lab.elapsed,
                                    selectedTaskId: lab.selectedTaskId,
                                    highlightTaskId: lab.highlightTaskId,
                                    art: art,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ..._endpointSigns(context, geometry, process),
                          for (final (i, t) in process.tasks.indexed)
                            _checkpointSign(
                              geometry: geometry,
                              index: i + 1,
                              task: t,
                              selected: lab.selectedTaskId == t.id,
                              onPressed: () => controller.inspect(
                                lab.selectedTaskId == t.id ? null : t.id,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// What a car is doing, for screen readers and the console's slates.
String carStatus(LabState lab, CarFrame frame) {
  if (lab.phase == LabPhase.ready || lab.phase == LabPhase.automating) {
    return 'At the starting line';
  }
  if (frame.delivered) return 'Delivered';
  return frame.leg!.label;
}

String _spoken(String car, CarFrame frame, LabProcess process) {
  if (frame.delivered) return '$car has delivered.';
  final leg = frame.leg!;
  if (leg.kind == LegKind.drive) {
    return frame.progress == 0
        ? '$car waits at the starting line.'
        : '$car is driving.';
  }
  final task = leg.taskId == null ? null : process.taskById(leg.taskId!);
  return '$car is stopped at ${task?.label ?? 'a checkpoint'}: ${leg.label}.';
}

/// The board as an object on the bench: a contact shadow, the plywood
/// slab with its darker front edge, brass screws in the corners and,
/// after hours, the desk lamp's pool of light around it.
class _SlabPainter extends CustomPainter {
  const _SlabPainter(this.t);

  final LabTokens t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (t.night) {
      canvas.drawOval(
        r.inflate(48),
        Paint()
          ..color = t.lamp.withValues(alpha: 0.07)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60),
      );
    }
    const radius = Radius.circular(LabShape.board);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(r.shift(const Offset(6, 9)), radius),
        Paint()
          ..color = t.shadow.withValues(alpha: t.night ? 0.5 : 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(r, radius),
        Paint()..color = t.plyEdge,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(0, 0, size.width, size.height - 7),
          radius,
        ),
        Paint()..color = t.ply,
      );
    for (final p in [
      const Offset(14, 14),
      Offset(size.width - 14, 14),
      Offset(14, size.height - 21),
      Offset(size.width - 14, size.height - 21),
    ]) {
      canvas
        ..drawCircle(p, 3.2, Paint()..color = t.brass)
        ..drawLine(
          p - const Offset(2, 2),
          p + const Offset(2, 2),
          Paint()
            ..color = t.brassShade
            ..strokeWidth = 1.2,
        );
    }
  }

  @override
  bool shouldRepaint(_SlabPainter old) => old.t != t;
}

/// Name plates for the warehouse and the customer: plywood, chalk-black
/// lettering.
List<Widget> _endpointSigns(
  BuildContext context,
  StageGeometry g,
  LabProcess process,
) {
  final lab = LabTokens.of(context);
  Widget sign(String text, Rect rect, String end) {
    const w = 92.0, h = 24.0;
    final centre = g.vertical
        ? Offset(rect.center.dx, rect.top + h / 2 - 4)
        : Offset(rect.center.dx, g.laneCross(0) - 34 - h / 2 - 10);
    final double left = (centre.dx - w / 2).clamp(
      4.0,
      math.max(4.0, g.size.width - w - 4),
    );
    final double top = (centre.dy - h / 2).clamp(
      4.0,
      math.max(4.0, g.size.height - h - 4),
    );
    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: ExcludeSemantics(
        child: MechanicalPiece(
          id: 'sign:$end',
          kind: PieceKind.scenery,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: lab.road,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: lab.brass, width: 1.5),
            ),
            child: Text(
              context.lab(text),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: lab.roadMark),
            ),
          ),
        ),
      ),
    );
  }

  return [
    sign(process.origin, g.endpointRect(start: true), 'origin'),
    sign(process.destination, g.endpointRect(start: false), 'destination'),
  ];
}

Widget _checkpointSign({
  required StageGeometry geometry,
  required int index,
  required LabTask task,
  required bool selected,
  required VoidCallback onPressed,
}) {
  final size = geometry.labelSize;
  final centre = geometry.label(index);
  return Positioned(
    left: centre.dx - size.width / 2,
    top: centre.dy - size.height / 2,
    width: size.width,
    height: size.height,
    child: _CheckpointSign(
      key: ValueKey('checkpoint-${task.id}'),
      task: task,
      selected: selected,
      onPressed: onPressed,
    ),
  );
}

/// A checkpoint's name on the median: a small chalk slate on the terrain,
/// pressable (it opens the task in the blueprint).
class _CheckpointSign extends StatelessWidget {
  const _CheckpointSign({
    super.key,
    required this.task,
    required this.selected,
    required this.onPressed,
  });

  final LabTask task;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final lab = LabTokens.of(context);
    final radius = BorderRadius.circular(7);
    return Semantics(
      button: true,
      selected: selected,
      label: context.lab('${task.label} checkpoint. Show it in the process.'),
      excludeSemantics: true,
      child: Center(
        child: MechanicalPiece(
          id: 'checkpoint:${task.id}',
          kind: PieceKind.stations,
          child: Material(
            color: lab.road,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: selected ? lab.lamp : lab.shadow.withValues(alpha: 0.4),
                width: selected ? 2.5 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32, minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      context.lab(task.label),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: lab.roadMark,
                        fontSize: 10.5,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Turns the controller's race clock with a [Ticker] while the race runs.
/// It owns no simulation state. Under reduced motion it finishes the race
/// at once instead of animating it.
class _RaceDriver extends ConsumerStatefulWidget {
  const _RaceDriver({required this.child});

  final Widget child;

  @override
  ConsumerState<_RaceDriver> createState() => _RaceDriverState();
}

class _RaceDriverState extends ConsumerState<_RaceDriver>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    // A race may already be running when this mounts (e.g. coming back
    // from another page); pick it up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(ref.read(labControllerProvider).phase);
    });
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    // Capped, so a stalled frame or a hidden tab cannot skip the race.
    ref
        .read(labControllerProvider.notifier)
        .advance(seconds.clamp(0.0, 0.25) * raceUnitsPerSecond);
  }

  void _sync(LabPhase phase) {
    if (phase != LabPhase.running) {
      if (_ticker.isActive) _ticker.stop();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(labControllerProvider.notifier).finishNow();
      });
      return;
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      labControllerProvider.select((s) => s.phase),
      (_, phase) => _sync(phase),
    );
    return widget.child;
  }
}

/// Where everything sits on the board. Shared by the painter and the sign
/// overlay, so they always agree. Knows nothing about artwork.
class StageGeometry {
  StageGeometry(
    this.size, {
    required this.vertical,
    required this.rtl,
    required this.stations,
  });

  final Size size;
  final bool vertical;
  final bool rtl;

  /// Warehouse, each task, customer.
  final int stations;

  static const roadWidth = 28.0;

  /// Room at each end for the warehouse and the customer's house.
  double get endInset => vertical ? 78 : 112;

  double get _alongMax => vertical ? size.height : size.width;
  double get _crossMax => vertical ? size.width : size.height;

  /// Length of a road from start line to finish line.
  double get length => _alongMax - endInset * 2;

  /// Car A's road (lane 0) and car B's (lane 1), across the board.
  double laneCross(int lane) => _crossMax * (lane == 0 ? 0.34 : 0.66);

  /// Unit vector in the direction the cars travel.
  Offset get forward =>
      vertical ? const Offset(0, 1) : Offset(rtl ? -1.0 : 1.0, 0);

  /// Unit vector from car A's road towards car B's.
  Offset get towardsB =>
      vertical ? Offset(rtl ? -1.0 : 1.0, 0) : const Offset(0, 1);

  Offset point(int lane, double progress) {
    final along = endInset + length * progress;
    final cross = laneCross(lane);
    if (vertical) return Offset(rtl ? size.width - cross : cross, along);
    return Offset(rtl ? size.width - along : along, cross);
  }

  Offset station(int lane, int index) => point(lane, index / (stations - 1));

  /// How far a checkpoint's station stands from its road's centre line.
  double get propOffset => vertical ? 46 : 50;

  /// Car B's cable conduit, between its road and its stations.
  double get conduitOffset => roadWidth / 2 + 10;

  /// Where a checkpoint's station stands: beside the road, on the outside.
  Offset prop(int lane, int index) {
    final side = towardsB * propOffset;
    return lane == 0 ? station(0, index) - side : station(1, index) + side;
  }

  /// Centre of a checkpoint's sign: between the two roads.
  Offset label(int index) => (station(0, index) + station(1, index)) / 2;

  Size get labelSize {
    final between = math.max(0.0, laneCross(1) - laneCross(0) - roadWidth - 16);
    final segment = length / (stations - 1);
    return vertical
        ? Size(between, 40)
        : Size(
            math.max(0.0, math.min(segment - 8, 124)),
            math.min(between, 40),
          );
  }

  /// The warehouse ([start]) or the customer's plot, spanning both roads.
  Rect endpointRect({required bool start}) {
    final a = laneCross(0) - 46;
    final b = laneCross(1) + 46;
    final from = start ? 8.0 : _alongMax - endInset + 30;
    final to = start ? endInset - 30 : _alongMax - 8;
    if (vertical) {
      return rtl
          ? Rect.fromLTRB(size.width - b, from, size.width - a, to)
          : Rect.fromLTRB(a, from, b, to);
    }
    return rtl
        ? Rect.fromLTRB(size.width - to, a, size.width - from, b)
        : Rect.fromLTRB(from, a, to, b);
  }
}
