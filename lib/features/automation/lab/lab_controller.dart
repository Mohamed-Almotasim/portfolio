import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/features/automation/lab/lab_process.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';

enum LabPhase {
  /// Both cars at the starting line.
  ready,

  /// "Automate it" is rebuilding car B's process, one step at a time.
  automating,

  /// The race is on.
  running,

  /// Both cars delivered; the result is in.
  finished,
}

/// The outcome of one race, kept from the plans the cars actually ran.
@immutable
class RaceResult {
  const RaceResult({
    required this.manualLegs,
    required this.workflowLegs,
    required this.workflowWasBaseline,
  });

  final List<Leg> manualLegs;
  final List<Leg> workflowLegs;

  /// Car B ran the untouched manual process.
  final bool workflowWasBaseline;

  int get manualTotal => totalOf(manualLegs);
  int get workflowTotal => totalOf(workflowLegs);
}

@immutable
class LabState {
  const LabState({
    required this.workflow,
    this.phase = LabPhase.ready,
    this.elapsed = 0,
    this.selectedTaskId,
    this.highlightTaskId,
    this.automationLog = const [],
    this.lastResult,
    this.previousResult,
  });

  /// Car B's process. Car A always runs the baseline.
  final Workflow workflow;
  final LabPhase phase;

  /// Simulated time units since the start.
  final double elapsed;

  /// The checkpoint open in the inspector.
  final String? selectedTaskId;

  /// The task "Automate it" changed last, so the views can mark it.
  final String? highlightTaskId;

  /// What "Automate it" did, in plain words, in order.
  final List<String> automationLog;
  final RaceResult? lastResult;
  final RaceResult? previousResult;

  bool get busy => phase == LabPhase.running || phase == LabPhase.automating;

  LabState copyWith({
    Workflow? workflow,
    LabPhase? phase,
    double? elapsed,
    ValueGetter<String?>? selectedTaskId,
    ValueGetter<String?>? highlightTaskId,
    List<String>? automationLog,
    ValueGetter<RaceResult?>? lastResult,
    ValueGetter<RaceResult?>? previousResult,
  }) => LabState(
    workflow: workflow ?? this.workflow,
    phase: phase ?? this.phase,
    elapsed: elapsed ?? this.elapsed,
    selectedTaskId: selectedTaskId == null
        ? this.selectedTaskId
        : selectedTaskId(),
    highlightTaskId: highlightTaskId == null
        ? this.highlightTaskId
        : highlightTaskId(),
    automationLog: automationLog ?? this.automationLog,
    lastResult: lastResult == null ? this.lastResult : lastResult(),
    previousResult: previousResult == null
        ? this.previousResult
        : previousResult(),
  );
}

/// The laboratory's application layer. Every control goes through here,
/// and so does the clock: the race widget only calls [advance]. Manual
/// flips and "Automate it" change the same [Workflow] the race runs.
class LabController extends Notifier<LabState> {
  /// Pause between the visible steps of wiring car B: one task refitted
  /// per step (AutomateTimings.taskConfigure).
  static const stepInterval = Duration(milliseconds: 700);

  Timer? _automation;
  final _pending = <AutomationStep>[];

  @override
  LabState build() {
    ref.onDispose(() => _automation?.cancel());
    return LabState(workflow: Workflow.baseline(deliveryProcess));
  }

  LabProcess get process => deliveryProcess;

  /// Warehouse, every task, customer.
  int get stations => process.tasks.length + 2;

  List<Leg> get manualPlan => planRun(process, Workflow.baseline(process));
  List<Leg> get workflowPlan => planRun(process, state.workflow);

  void inspect(String? taskId) =>
      state = state.copyWith(selectedTaskId: () => taskId);

  /// Flips one task of car B's process between by hand and the workflow.
  /// Not while a race or "Automate it" is running.
  void flip(String taskId) {
    if (state.busy) return;
    final task = process.taskById(taskId);
    if (task == null) return;
    state = state.copyWith(
      workflow: state.workflow.withMode(
        taskId,
        flippedMode(task, state.workflow.modeOf(taskId)),
      ),
      phase: LabPhase.ready,
      elapsed: 0,
      highlightTaskId: () => null,
    );
  }

  /// Sets how car B handles one task (the node editor's mode keys). A
  /// decision can only be by hand or a person inside the workflow.
  void setMode(String taskId, TaskMode mode) {
    if (state.busy) return;
    final task = process.taskById(taskId);
    if (task == null) return;
    final allowed = task.staysHuman
        ? mode != TaskMode.automated
        : mode != TaskMode.person;
    if (!allowed || state.workflow.modeOf(taskId) == mode) return;
    _edit(state.workflow.withMode(taskId, mode));
  }

  /// Wires or unwires one hand-over in car B's process.
  void setWire(LabConnection c, {required bool wired}) {
    if (state.busy || state.workflow.isWired(c) == wired) return;
    _edit(state.workflow.withWire(c, wired: wired));
  }

  void toggleWire(LabConnection c) =>
      setWire(c, wired: !state.workflow.isWired(c));

  /// Any edit puts both cars back on the line: the next race runs it.
  void _edit(Workflow next) => state = state.copyWith(
    workflow: next,
    phase: LabPhase.ready,
    elapsed: 0,
    highlightTaskId: () => null,
  );

  /// Sends both cars off from the starting line.
  void start() {
    if (state.busy) return;
    state = state.copyWith(
      phase: LabPhase.running,
      elapsed: 0,
      highlightTaskId: () => null,
    );
  }

  /// Moves the race clock on by [units] simulated time units.
  void advance(double units) {
    if (state.phase != LabPhase.running) return;
    final manual = manualPlan;
    final workflow = workflowPlan;
    final end = math.max(totalOf(manual), totalOf(workflow));
    final elapsed = state.elapsed + units;
    if (elapsed < end) {
      state = state.copyWith(elapsed: elapsed);
      return;
    }
    final result = RaceResult(
      manualLegs: manual,
      workflowLegs: workflow,
      workflowWasBaseline: state.workflow.isBaseline,
    );
    final previous = state.lastResult;
    state = state.copyWith(
      phase: LabPhase.finished,
      elapsed: end.toDouble(),
      lastResult: () => result,
      previousResult: () => previous,
    );
  }

  /// Runs the race to the end at once (reduced motion).
  void finishNow() => advance(double.infinity);

  /// Both cars back to the starting line. The workflow stays.
  void reset() {
    if (state.phase == LabPhase.automating) return;
    state = state.copyWith(phase: LabPhase.ready, elapsed: 0);
  }

  /// Rebuilds car B's process from the manual one, a step at a time
  /// ([instant] applies every step at once, for reduced motion).
  void automateIt({bool instant = false, Duration interval = stepInterval}) {
    if (state.busy) return;
    final steps = automationSteps(process, state.workflow);
    if (steps.isEmpty) {
      state = state.copyWith(
        phase: LabPhase.ready,
        elapsed: 0,
        automationLog: const [
          'Nothing left to automate: every task is already in the workflow.',
        ],
      );
      return;
    }
    state = state.copyWith(
      phase: LabPhase.automating,
      elapsed: 0,
      automationLog: const ['Examining the process…'],
    );
    _pending
      ..clear()
      ..addAll(steps);
    if (instant || interval == Duration.zero) {
      completeAutomation();
      return;
    }
    _automation?.cancel();
    _automation = Timer.periodic(interval, (_) {
      if (_pending.isEmpty) {
        _finishAutomation();
      } else {
        _applyNext();
      }
    });
  }

  /// Applies the remaining wiring steps at once (skip, reduced motion).
  void completeAutomation() {
    if (state.phase != LabPhase.automating) return;
    while (_pending.isNotEmpty) {
      _applyNext();
    }
    _finishAutomation();
  }

  void _applyNext() {
    final step = _pending.removeAt(0);
    final lines = [
      step.description,
      for (final c in step.connects)
        'Connected: the ${c.carries} now flows from '
            '"${process.taskById(c.from)!.name}" to '
            '"${process.taskById(c.to)!.name}"',
    ];
    state = state.copyWith(
      workflow: step.applyTo(state.workflow),
      highlightTaskId: () => step.taskId,
      automationLog: [...state.automationLog, ...lines],
    );
  }

  void _finishAutomation() {
    _automation?.cancel();
    _automation = null;
    state = state.copyWith(
      phase: LabPhase.ready,
      highlightTaskId: () => null,
      automationLog: [
        ...state.automationLog,
        'Done. Car B now runs this workflow. Start the experiment to compare.',
      ],
    );
  }

  /// Car B back to the all-by-hand process.
  void restoreManual() {
    if (state.busy) return;
    state = state.copyWith(
      workflow: Workflow.baseline(process),
      phase: LabPhase.ready,
      elapsed: 0,
      highlightTaskId: () => null,
      automationLog: const [],
    );
  }
}

final labControllerProvider = NotifierProvider<LabController, LabState>(
  LabController.new,
);
