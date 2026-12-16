import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/features/automation/lab/automate_timings.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';

/// The parts of this page, as the nodes of the website's own workflow.
/// The guided part of the sequence visits them in this order.
enum SiteNode {
  experiment('Experiment', 'Two vans, one package'),
  process('Process', "Car B's workflow"),
  execution('Execution', 'Run the race'),
  results('Results', 'Print the receipt'),
  projects('Projects', 'The archive'),
  contact('Contact', 'Bring a process');

  const SiteNode(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// A real relationship between two parts of the page: what one hands the
/// next.
class SiteWire {
  const SiteWire(this.from, this.to, this.carries);

  final SiteNode from;
  final SiteNode to;
  final String carries;
}

/// The experiment asks the question; the process answers it; the race runs
/// the process; its timings become the results; the results are the
/// evidence for the archive and the reason to get in touch.
const siteWires = [
  SiteWire(SiteNode.experiment, SiteNode.process, 'question'),
  SiteWire(SiteNode.process, SiteNode.execution, 'workflow'),
  SiteWire(SiteNode.execution, SiteNode.results, 'timings'),
  SiteWire(SiteNode.results, SiteNode.projects, 'evidence'),
  SiteWire(SiteNode.results, SiteNode.contact, 'next step'),
];

/// Logical length of the graph's execution path, which the pulse travels
/// at [AutomateTimings.signalSpeed]. The graph view lays its nodes out on
/// the same logical canvas.
const sitePulseLength = 860.0;

enum SitePhase {
  idle,

  /// Nodes are placed one by one.
  assemble,

  /// Wires are drawn and latch.
  connect,

  /// One execution pulse runs through the connected graph.
  arm,

  /// The page runs: each node in turn drives the bench.
  guide,

  /// Finished at the results; replay, back to the start or explore.
  done,
}

/// What one node of the site graph shows. Each state has its own glyph as
/// well as its own colour.
enum NodeState { hidden, placed, connected, armed, running, done }

@immutable
class SiteSequenceState {
  const SiteSequenceState({
    this.phase = SitePhase.idle,
    this.nodesShown = 0,
    this.wiresDone = 0,
    this.current,
    this.timings = const AutomateTimings(),
  });

  final SitePhase phase;
  final int nodesShown;
  final int wiresDone;

  /// The node the page is executing (guide phase).
  final SiteNode? current;
  final AutomateTimings timings;

  bool get active => phase != SitePhase.idle;
  bool get running => active && phase != SitePhase.done;

  /// The graph is in its folded strip form once the page runs.
  bool get folded => phase == SitePhase.guide || phase == SitePhase.done;

  NodeState stateOf(SiteNode n) {
    if (phase == SitePhase.idle || n.index >= nodesShown) {
      return NodeState.hidden;
    }
    if (phase == SitePhase.done) return NodeState.done;
    if (phase == SitePhase.guide) {
      final at = current!.index;
      if (n.index < at) return NodeState.done;
      if (n.index == at) return NodeState.running;
      return NodeState.armed;
    }
    if (phase == SitePhase.arm) return NodeState.armed;
    final wired = siteWires
        .take(wiresDone)
        .any((w) => w.from == n || w.to == n);
    return wired ? NodeState.connected : NodeState.placed;
  }

  SiteSequenceState copyWith({
    SitePhase? phase,
    int? nodesShown,
    int? wiresDone,
    ValueGetter<SiteNode?>? current,
  }) => SiteSequenceState(
    phase: phase ?? this.phase,
    nodesShown: nodesShown ?? this.nodesShown,
    wiresDone: wiresDone ?? this.wiresDone,
    current: current == null ? this.current : current(),
    timings: timings,
  );
}

/// The website-wide "Automate it": the page assembles its own workflow
/// (assemble, connect, arm), then runs it, guiding the visitor through the
/// bench and finishing at the results.
///
/// It owns no race state. It asks [LabController] to wire car B and to
/// start, moves on only when the race reports back, and opens tools
/// through [StageController]. Deterministic: one timer, durations from
/// [AutomateTimings], no randomness.
class SiteSequence extends Notifier<SiteSequenceState> {
  Timer? _timer;

  /// Bumped on every stop, so a stale timer never fires a step.
  int _run = 0;

  AutomateTimings get _t => state.timings;
  LabController get _lab => ref.read(labControllerProvider.notifier);
  StageController get _stage => ref.read(stageControllerProvider.notifier);

  @override
  SiteSequenceState build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(labControllerProvider, _onLab);
    return const SiteSequenceState();
  }

  /// Starts the sequence. Ignored while it runs or while a race is on.
  void start({AutomateTimings? timings}) {
    if (state.running || ref.read(labControllerProvider).busy) return;
    _cancel();
    if (ref.read(labControllerProvider).phase == LabPhase.finished) {
      _lab.reset();
    }
    _stage.close();
    state = SiteSequenceState(
      phase: SitePhase.assemble,
      timings: timings ?? ref.read(automateTimingsProvider),
    );
    _after(_t.nodeStagger, _placeNode);
  }

  /// Skips the current beat: its state change happens now.
  void next() {
    switch (state.phase) {
      case SitePhase.idle || SitePhase.done:
        return;
      case SitePhase.assemble:
        state = state.copyWith(nodesShown: SiteNode.values.length);
        _connect();
      case SitePhase.connect:
        state = state.copyWith(wiresDone: siteWires.length);
        _arm();
      case SitePhase.arm:
        _guide(SiteNode.experiment);
      case SitePhase.guide:
        final at = state.current!;
        if (at == SiteNode.process) _lab.completeAutomation();
        if (at == SiteNode.execution) _lab.finishNow();
        if (at == SiteNode.contact) {
          _finish();
        } else {
          _guide(SiteNode.values[at.index + 1]);
        }
    }
  }

  /// Ends the sequence where it is. A race already running finishes on its
  /// own; the bench is left with nothing open.
  void stop() {
    if (!state.active) return;
    _cancel();
    state = SiteSequenceState(timings: _t);
    _stage.close();
  }

  /// From the top, with car B back on the manual process, so every replay
  /// tells the same story.
  void replay() {
    final timings = _t;
    stop();
    _resetBench();
    start(timings: timings);
  }

  /// Back to the initial experiment: both vans at the line, car B manual.
  void backToStart() {
    stop();
    _resetBench();
  }

  void _resetBench() {
    final lab = ref.read(labControllerProvider);
    if (lab.phase == LabPhase.automating) _lab.completeAutomation();
    if (lab.phase == LabPhase.running) _lab.finishNow();
    _lab
      ..reset()
      ..restoreManual();
  }

  void _cancel() {
    _run++;
    _timer?.cancel();
    _timer = null;
  }

  void _after(Duration d, void Function() step) {
    _timer?.cancel();
    final run = _run;
    _timer = Timer(d, () {
      if (run == _run) step();
    });
  }

  void _placeNode() {
    final shown = state.nodesShown + 1;
    state = state.copyWith(nodesShown: shown);
    if (shown < SiteNode.values.length) {
      _after(_t.nodeStep, _placeNode);
    } else {
      _after(_t.nodeAppear, _connect);
    }
  }

  void _connect() {
    state = state.copyWith(phase: SitePhase.connect, wiresDone: 0);
    _after(_t.wireStep, _latchWire);
  }

  void _latchWire() {
    final done = state.wiresDone + 1;
    state = state.copyWith(wiresDone: done);
    if (done < siteWires.length) {
      _after(_t.wireStep, _latchWire);
    } else {
      _arm();
    }
  }

  void _arm() {
    state = state.copyWith(phase: SitePhase.arm, wiresDone: siteWires.length);
    _after(_t.pulse(sitePulseLength), () => _guide(SiteNode.experiment));
  }

  void _guide(SiteNode node) {
    state = state.copyWith(
      phase: SitePhase.guide,
      nodesShown: SiteNode.values.length,
      wiresDone: siteWires.length,
      current: () => node,
    );
    switch (node) {
      case SiteNode.experiment:
        _stage.close();
        _after(_t.experimentHold, () => _guide(SiteNode.process));
      case SiteNode.process:
        _stage.open(StagePanel.process);
        final lab = ref.read(labControllerProvider);
        if (lab.phase == LabPhase.finished) _lab.reset();
        _lab.automateIt(interval: _t.taskConfigure);
        // Nothing left to wire: show the finished process, then race.
        if (ref.read(labControllerProvider).phase != LabPhase.automating) {
          _after(
            _t.panelMove + _t.experimentHold,
            () => _guide(SiteNode.execution),
          );
        } else {
          _timer?.cancel();
        }
      case SiteNode.execution:
        _stage.close();
        _timer?.cancel();
        _lab.start();
        // Reduced motion: the race may already be over.
        if (ref.read(labControllerProvider).phase == LabPhase.finished) {
          _after(_t.afterFinish, () => _guide(SiteNode.results));
        }
      case SiteNode.results:
        _stage.open(StagePanel.results);
        _after(
          _t.ticketPrint + _t.resultsHold,
          () => _guide(SiteNode.projects),
        );
      case SiteNode.projects:
        _stage.open(StagePanel.projects);
        _after(_t.projectsHold, () => _guide(SiteNode.contact));
      case SiteNode.contact:
        _stage.open(StagePanel.contact);
        _after(_t.contactHold, _finish);
    }
  }

  /// Ends at the results, the graph all done.
  void _finish() {
    _timer?.cancel();
    state = state.copyWith(phase: SitePhase.done, current: () => null);
    _stage.open(StagePanel.results);
  }

  void _onLab(LabState? prev, LabState next) {
    if (prev == null || state.phase != SitePhase.guide) return;
    final at = state.current;
    if (at == SiteNode.process &&
        prev.phase == LabPhase.automating &&
        next.phase != LabPhase.automating) {
      _after(_t.panelMove, () => _guide(SiteNode.execution));
    } else if (at == SiteNode.execution &&
        prev.phase != LabPhase.finished &&
        next.phase == LabPhase.finished) {
      _after(_t.afterFinish, () => _guide(SiteNode.results));
    }
  }
}

final siteSequenceProvider = NotifierProvider<SiteSequence, SiteSequenceState>(
  SiteSequence.new,
);
