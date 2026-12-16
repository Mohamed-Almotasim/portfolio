/// The laboratory's simulation: pure Dart, deterministic, no Flutter.
///
/// A [Workflow] says how each task is handled. [planRun] turns a process
/// and a workflow into the legs a car goes through, each with a duration
/// in simulated time units. [frameAt] says where a car is at a moment.
/// Rendering reads these; it never decides timing itself.
///
/// The rules (every number is a simulated unit, not a measurement):
/// - every road segment takes [SimCosts.drive];
/// - a task done by hand takes its own `effort`;
/// - a task done by the workflow takes [SimCosts.automatedCheck];
/// - a decision takes its `effort` either way: a person makes it;
/// - when the hand-over into a task is not connected (no wire, or either
///   side is outside the workflow), someone has to pass the work on by
///   hand first: [SimCosts.handover].
library;

import 'package:portfolio/features/automation/lab/lab_process.dart';

abstract final class SimCosts {
  static const drive = 4;
  static const automatedCheck = 1;
  static const handover = 3;
}

/// How one task is handled.
enum TaskMode {
  /// Done by hand, outside any workflow.
  manual,

  /// Done by the workflow.
  automated,

  /// A person decides, but inside the workflow: work arrives and leaves
  /// through connections.
  person,
}

/// How every task in a process is handled, and which hand-overs are
/// wired. A hand-over is connected only when it is wired **and** both of
/// its tasks are in the workflow: a wire into a task done by hand still
/// needs someone to pass the work on.
class Workflow {
  const Workflow(this.modes, {this.wires = const {}});

  /// Everything done by hand, nothing wired: where every experiment starts.
  factory Workflow.baseline(LabProcess process) =>
      Workflow({for (final t in process.tasks) t.id: TaskMode.manual});

  final Map<String, TaskMode> modes;

  /// [LabConnection.id]s of the hand-overs that are wired.
  final Set<String> wires;

  TaskMode modeOf(String taskId) => modes[taskId] ?? TaskMode.manual;

  bool inWorkflow(String taskId) => modeOf(taskId) != TaskMode.manual;

  bool isWired(LabConnection c) => wires.contains(c.id);

  bool isConnected(LabConnection c) =>
      isWired(c) && inWorkflow(c.from) && inWorkflow(c.to);

  bool get isBaseline =>
      wires.isEmpty && modes.values.every((m) => m == TaskMode.manual);

  Workflow withMode(String taskId, TaskMode mode) =>
      Workflow({...modes, taskId: mode}, wires: wires);

  Workflow withWire(LabConnection c, {required bool wired}) => Workflow(
    modes,
    wires: wired ? {...wires, c.id} : ({...wires}..remove(c.id)),
  );
}

/// What a hand-over looks like, and what the race will do with it. The
/// process graph draws its wire and the board draws its conduit from this
/// one value, so the two can never disagree.
enum WireState {
  /// Wired, both tasks in the workflow: the work flows on by itself.
  flowing,

  /// Wired, but a task on one side is done by hand: someone passes it on.
  byHand,

  /// No wire, both tasks in the workflow: car B will wait here.
  missing,

  /// No wire, a task by hand: the usual manual hand-over.
  open,
}

WireState wireStateOf(Workflow w, LabConnection c) {
  final both = w.inWorkflow(c.from) && w.inWorkflow(c.to);
  if (w.isWired(c)) return both ? WireState.flowing : WireState.byHand;
  return both ? WireState.missing : WireState.open;
}

/// The mode a task moves to when the visitor flips it.
TaskMode flippedMode(LabTask task, TaskMode current) {
  if (current != TaskMode.manual) return TaskMode.manual;
  return task.staysHuman ? TaskMode.person : TaskMode.automated;
}

enum LegKind { drive, handover, manualWork, automatedCheck, decision }

/// One stretch of a run: driving between two stations, or a stop at one.
class Leg {
  const Leg({
    required this.kind,
    required this.duration,
    required this.station,
    required this.label,
    this.taskId,
  });

  final LegKind kind;

  /// Simulated time units.
  final int duration;

  /// Stations: 0 is the warehouse, 1..n the tasks, n + 1 the customer.
  /// A drive leaves [station] for the next one; a stop happens at it.
  final int station;

  /// What the car's status says during this leg.
  final String label;
  final String? taskId;
}

List<Leg> planRun(LabProcess process, Workflow workflow) {
  final legs = <Leg>[];
  for (var i = 0; i < process.tasks.length; i++) {
    final task = process.tasks[i];
    final station = i + 1;
    legs.add(
      Leg(
        kind: LegKind.drive,
        duration: SimCosts.drive,
        station: i,
        label: 'Driving',
      ),
    );
    final input = process.inputOf(task.id);
    if (input != null && !workflow.isConnected(input)) {
      legs.add(
        Leg(
          kind: LegKind.handover,
          duration: SimCosts.handover,
          station: station,
          taskId: task.id,
          label: 'Waiting for the ${input.carries}',
        ),
      );
    }
    final mode = workflow.modeOf(task.id);
    if (task.staysHuman) {
      legs.add(
        Leg(
          kind: LegKind.decision,
          duration: task.effort,
          station: station,
          taskId: task.id,
          label: 'A person decides',
        ),
      );
    } else if (mode == TaskMode.automated) {
      legs.add(
        Leg(
          kind: LegKind.automatedCheck,
          duration: SimCosts.automatedCheck,
          station: station,
          taskId: task.id,
          label: 'Done by the workflow',
        ),
      );
    } else {
      legs.add(
        Leg(
          kind: LegKind.manualWork,
          duration: task.effort,
          station: station,
          taskId: task.id,
          label: task.manualAction,
        ),
      );
    }
  }
  legs.add(
    Leg(
      kind: LegKind.drive,
      duration: SimCosts.drive,
      station: process.tasks.length,
      label: 'Driving to the customer',
    ),
  );
  return legs;
}

int totalOf(List<Leg> legs) => legs.fold(0, (sum, l) => sum + l.duration);

/// Time spent per kind of leg, from the plan the car actually ran.
Map<LegKind, int> breakdownOf(List<Leg> legs) => {
  for (final kind in LegKind.values)
    kind: legs
        .where((l) => l.kind == kind)
        .fold(0, (sum, l) => sum + l.duration),
};

/// Where a car is at simulated time [t].
class CarFrame {
  const CarFrame({required this.progress, required this.leg});

  /// 0 at the warehouse, 1 at the customer.
  final double progress;

  /// The leg in progress; null once delivered.
  final Leg? leg;

  bool get delivered => leg == null;

  /// Stopped at a station, not driving.
  bool get stopped => leg != null && leg!.kind != LegKind.drive;
}

CarFrame frameAt(List<Leg> legs, double t, {required int stations}) {
  final segments = stations - 1;
  var start = 0.0;
  for (final leg in legs) {
    final end = start + leg.duration;
    if (t < end) {
      final within = (t - start) / leg.duration;
      final at = leg.kind == LegKind.drive
          ? leg.station + within
          : leg.station.toDouble();
      return CarFrame(progress: at / segments, leg: leg);
    }
    start = end;
  }
  return const CarFrame(progress: 1, leg: null);
}

/// One visible step of "Automate it".
class AutomationStep {
  const AutomationStep({
    required this.taskId,
    required this.mode,
    required this.connects,
    required this.description,
  });

  final String taskId;
  final TaskMode mode;

  /// Hand-overs that become connected by this step (and get wired).
  final List<LabConnection> connects;
  final String description;

  Workflow applyTo(Workflow w) {
    var next = w.withMode(taskId, mode);
    for (final c in connects) {
      next = next.withWire(c, wired: true);
    }
    return next;
  }
}

/// What "Automate it" does to [workflow], one task at a time in track
/// order: repetitive work, checks and hand-offs go to the workflow; a
/// decision stays with a person but joins the workflow, so work reaches
/// them through a connection. Only the process's real hand-overs connect.
/// Tasks already in the workflow are left alone.
List<AutomationStep> automationSteps(LabProcess process, Workflow workflow) {
  final steps = <AutomationStep>[];
  var next = workflow;
  for (final task in process.tasks) {
    final mode = next.inWorkflow(task.id)
        ? next.modeOf(task.id)
        : (task.staysHuman ? TaskMode.person : TaskMode.automated);
    // Real hand-overs into this task that end up connected once it joins.
    final connects = [
      for (final c in process.connections)
        if (c.to == task.id && !next.isConnected(c) && next.inWorkflow(c.from))
          c,
    ];
    if (next.inWorkflow(task.id) && connects.isEmpty) continue;
    final step = AutomationStep(
      taskId: task.id,
      mode: mode,
      connects: connects,
      description: task.staysHuman
          ? '${task.name}: stays with a person, now inside the workflow'
          : '${task.name}: handed to the workflow',
    );
    steps.add(step);
    next = step.applyTo(next);
  }
  return steps;
}
