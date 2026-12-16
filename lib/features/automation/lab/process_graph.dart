import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/lab_process.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';

/// Car B's process as a node graph the visitor edits (docs/DESIGN.md
/// §12.9). One node per task, top to bottom from the warehouse to the
/// customer. Each node has a key to move the task between by hand and the
/// workflow (a person, for the approval); each gap between two tasks is a
/// hand-over the visitor wires or leaves open. Every edit goes straight to
/// [LabController], so the next race runs exactly what is drawn, missing
/// wires included.
class ProcessGraph extends ConsumerWidget {
  const ProcessGraph({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lab = ref.watch(labControllerProvider);
    final controller = ref.read(labControllerProvider.notifier);
    final process = controller.process;
    final frameB = frameAt(
      controller.workflowPlan,
      lab.elapsed,
      stations: controller.stations,
    );
    // The task car B is stopped at, so the graph shows the race too.
    final carAt = lab.phase == LabPhase.running && frameB.stopped
        ? frameB.leg!.taskId
        : null;

    return LayoutBuilder(
      builder: (context, c) {
        final g = GraphGeometry(c.maxWidth, process.tasks.length);
        final canvas = SizedBox(
          width: c.maxWidth,
          height: g.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _WirePainter(
                    geometry: g,
                    process: process,
                    workflow: lab.workflow,
                  ),
                ),
              ),
              _Endpoint(
                rect: g.start,
                label: process.origin,
                icon: Icons.warehouse_outlined,
              ),
              for (final (i, t) in process.tasks.indexed)
                Positioned.fromRect(
                  rect: g.task(i),
                  child: _TaskNode(
                    task: t,
                    mode: lab.workflow.modeOf(t.id),
                    busy: lab.busy,
                    highlighted:
                        lab.highlightTaskId == t.id ||
                        lab.selectedTaskId == t.id,
                    carHere: carAt == t.id,
                    onMode: (m) => controller.setMode(t.id, m),
                  ),
                ),
              for (final (i, conn) in process.connections.indexed)
                _WireSlot(
                  rect: g.gap(i),
                  connection: conn,
                  process: process,
                  workflow: lab.workflow,
                  busy: lab.busy,
                  onToggle: () => controller.toggleWire(conn),
                ),
              _Endpoint(
                rect: g.end,
                label: process.destination,
                icon: Icons.home_outlined,
              ),
            ],
          ),
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
          child: Directionality(
            // A diagram: it reads top to bottom in every language.
            textDirection: TextDirection.ltr,
            child: canvas,
          ),
        );
      },
    );
  }
}

/// Where the nodes and gaps sit. Shared by the painter and the widgets.
class GraphGeometry {
  GraphGeometry(this.width, this.tasks);

  final double width;
  final int tasks;

  static const endHeight = 36.0;
  static const nodeHeight = 84.0;
  static const gapHeight = 38.0;

  double get nodeWidth => math.min(width - 32, 300);
  double get left => (width - nodeWidth) / 2;
  double get centerX => width / 2;

  Rect get start => Rect.fromLTWH(left + 40, 0, nodeWidth - 80, endHeight);

  Rect task(int i) => Rect.fromLTWH(
    left,
    endHeight + gapHeight + i * (nodeHeight + gapHeight),
    nodeWidth,
    nodeHeight,
  );

  /// The gap below task [i] (the hand-over from task i to task i + 1).
  Rect gap(int i) {
    final above = task(i);
    return Rect.fromLTWH(left, above.bottom, nodeWidth, gapHeight);
  }

  Rect get end {
    final last = task(tasks - 1);
    return Rect.fromLTWH(
      left + 40,
      last.bottom + gapHeight,
      nodeWidth - 80,
      endHeight,
    );
  }

  double get height => end.bottom;
}

class _Endpoint extends StatelessWidget {
  const _Endpoint({
    required this.rect,
    required this.label,
    required this.icon,
  });

  final Rect rect;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    rect: rect,
    child: Container(
      decoration: BoxDecoration(
        color: BlueprintColors.node,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: BlueprintColors.nodeEdge, width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: BlueprintColors.text),
          const SizedBox(width: AppSpacing.s8),
          Flexible(
            child: Text(
              context.lab(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: BlueprintColors.text,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

(Color, Color, IconData, String) _identity(TaskMode m) => switch (m) {
  TaskMode.manual => (
    BlueprintColors.process,
    BlueprintColors.canvas,
    Icons.back_hand_outlined,
    'By hand',
  ),
  TaskMode.automated => (
    BlueprintColors.function,
    BlueprintColors.exec,
    Icons.bolt,
    'Workflow',
  ),
  TaskMode.person => (
    BlueprintColors.supporting,
    BlueprintColors.exec,
    Icons.how_to_reg_outlined,
    'Person',
  ),
};

class _TaskNode extends StatelessWidget {
  const _TaskNode({
    required this.task,
    required this.mode,
    required this.busy,
    required this.highlighted,
    required this.carHere,
    required this.onMode,
  });

  final LabTask task;
  final TaskMode mode;
  final bool busy;
  final bool highlighted;
  final bool carHere;
  final ValueChanged<TaskMode> onMode;

  @override
  Widget build(BuildContext context) {
    final (header, onHeader, _, _) = _identity(mode);
    final options = [
      TaskMode.manual,
      task.staysHuman ? TaskMode.person : TaskMode.automated,
    ];
    final ring = carHere || highlighted;
    return AnimatedContainer(
      key: ValueKey('node-${task.id}'),
      duration: const Duration(milliseconds: 240),
      decoration: BoxDecoration(
        color: BlueprintColors.node,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: ring ? BlueprintColors.exec : BlueprintColors.nodeEdge,
          width: ring ? 2.5 : 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            height: 32,
            color: header,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.lab(task.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: onHeader,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                if (carHere)
                  Semantics(
                    label: context.lab('Car B is here'),
                    child: _CarTag(color: onHeader),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  for (final m in options)
                    Expanded(
                      child: _ModeKey(
                        key: ValueKey('mode-${task.id}-${m.name}'),
                        taskName: task.label,
                        mode: m,
                        selected: m == mode,
                        onPressed: busy || m == mode ? null : () => onMode(m),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarTag extends StatelessWidget {
  const _CarTag({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      border: Border.all(color: color, width: 1.5),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      'B',
      // Medium: the weight the app bundles for instruments.
      style: GoogleFonts.ibmPlexMono(
        color: color,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

class _ModeKey extends StatelessWidget {
  const _ModeKey({
    super.key,
    required this.taskName,
    required this.mode,
    required this.selected,
    required this.onPressed,
  });

  final String taskName;
  final TaskMode mode;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final (fill, onFill, icon, label) = _identity(mode);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: '${context.lab(taskName)}: ${context.lab(label)}',
        excludeSemantics: true,
        child: Material(
          color: selected ? fill : BlueprintColors.canvas,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? onFill : BlueprintColors.textMute,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.lab(label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? onFill : BlueprintColors.textMute,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tap target over a hand-over: wires it, or unwires it.
class _WireSlot extends StatelessWidget {
  const _WireSlot({
    required this.rect,
    required this.connection,
    required this.process,
    required this.workflow,
    required this.busy,
    required this.onToggle,
  });

  final Rect rect;
  final LabConnection connection;
  final LabProcess process;
  final Workflow workflow;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final state = wireStateOf(workflow, connection);
    final wired = workflow.isWired(connection);
    final from = process.taskById(connection.from)!.label;
    final to = process.taskById(connection.to)!.label;
    final (text, color) = switch (state) {
      WireState.flowing => (connection.carries, BlueprintColors.workflow),
      WireState.byHand => ('passed by hand', BlueprintColors.process),
      WireState.missing => ('not wired: B waits', BlueprintColors.process),
      WireState.open => ('tap to wire', BlueprintColors.textMute),
    };
    return Positioned.fromRect(
      rect: rect,
      child: Semantics(
        button: true,
        label: context.lab(
          wired
              ? 'Unwire the ${connection.carries} from $from to $to'
              : 'Wire the ${connection.carries} from $from to $to',
        ),
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('wire-${connection.from}-${connection.to}'),
          onTap: busy ? null : onToggle,
          borderRadius: BorderRadius.circular(8),
          child: Row(
            children: [
              const Spacer(),
              const SizedBox(width: 28),
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    context.lab(text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LabType.readout(context, size: 11, color: color),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exec pins and wires. Fixed wires from the warehouse and to the
/// customer; the four hand-overs drawn by [WireState].
class _WirePainter extends CustomPainter {
  _WirePainter({
    required this.geometry,
    required this.process,
    required this.workflow,
  });

  final GraphGeometry geometry;
  final LabProcess process;
  final Workflow workflow;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final x = g.centerX;
    final grid = Paint()
      ..color = BlueprintColors.grid
      ..strokeWidth = 1;
    for (var gx = 0.0; gx < size.width; gx += 20) {
      canvas.drawLine(Offset(gx, 0), Offset(gx, size.height), grid);
    }
    for (var gy = 0.0; gy < size.height; gy += 20) {
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), grid);
    }

    final exec = Paint()
      ..color = BlueprintColors.exec
      ..strokeWidth = 2.5;
    canvas.drawLine(Offset(x, g.start.bottom), Offset(x, g.task(0).top), exec);
    canvas.drawLine(
      Offset(x, g.task(g.tasks - 1).bottom),
      Offset(x, g.end.top),
      exec,
    );

    for (final (i, c) in process.connections.indexed) {
      final top = Offset(x, g.task(i).bottom);
      final bottom = Offset(x, g.task(i + 1).top);
      final state = wireStateOf(workflow, c);
      switch (state) {
        case WireState.flowing:
          canvas.drawLine(
            top,
            bottom,
            Paint()
              ..color = BlueprintColors.workflow
              ..strokeWidth = 3.5,
          );
        case WireState.byHand:
          _dashed(canvas, top, bottom, BlueprintColors.process, 2.5);
        case WireState.missing:
        case WireState.open:
          // Two stubs and a gap: the plug that is not in.
          final stub = state == WireState.missing
              ? BlueprintColors.process
              : BlueprintColors.nodeEdge;
          final p = Paint()
            ..color = stub
            ..strokeWidth = 2.5;
          canvas.drawLine(top, top + const Offset(0, 12), p);
          canvas.drawLine(bottom - const Offset(0, 12), bottom, p);
          canvas.drawCircle(
            top + const Offset(0, 16),
            4,
            Paint()
              ..color = stub
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          canvas.drawCircle(
            bottom - const Offset(0, 16),
            4,
            Paint()..color = stub,
          );
      }
      // Pins on the nodes.
      _pin(canvas, top, state == WireState.flowing);
      _pin(canvas, bottom, state == WireState.flowing);
    }
  }

  void _pin(Canvas canvas, Offset at, bool filled) {
    final path = Path()
      ..moveTo(at.dx - 6, at.dy - 4)
      ..lineTo(at.dx + 6, at.dy - 4)
      ..lineTo(at.dx, at.dy + 4)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = BlueprintColors.exec
        ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Color color, double w) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = w;
    final length = (b - a).distance;
    final dir = (b - a) / length;
    for (var d = 0.0; d < length; d += 10) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + 5, length), paint);
    }
  }

  @override
  bool shouldRepaint(_WirePainter old) =>
      old.workflow != workflow || old.geometry.width != geometry.width;
}
