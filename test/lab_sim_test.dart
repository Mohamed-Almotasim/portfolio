import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/features/automation/lab/automate_timings.dart';
import 'package:portfolio/features/automation/lab/lab_process.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';
import 'package:portfolio/features/automation/lab/site_sequence.dart';

void main() {
  const p = deliveryProcess;
  final baseline = Workflow.baseline(p);
  final stations = p.tasks.length + 2;

  Workflow automated() {
    var w = baseline;
    for (final s in automationSteps(p, baseline)) {
      w = s.applyTo(w);
    }
    return w;
  }

  test('baseline: car B runs exactly what car A runs', () {
    final legs = planRun(p, baseline);
    expect(baseline.isBaseline, isTrue);
    // 6 drives, 5 tasks by hand, 4 hand-overs (none is connected).
    expect(legs.where((l) => l.kind == LegKind.drive), hasLength(6));
    expect(legs.where((l) => l.kind == LegKind.handover), hasLength(4));
    expect(legs.where((l) => l.kind == LegKind.automatedCheck), isEmpty);
    expect(totalOf(legs), 6 * 4 + (6 + 5 + 4 + 6 + 3) + 4 * 3);
  });

  test('Automate it: repetitive work to the workflow, the decision stays '
      'with a person, only real hand-overs connect', () {
    final steps = automationSteps(p, baseline);
    expect(steps.map((s) => s.taskId), [
      'order',
      'payment',
      'approval',
      'courier',
      'notify',
    ]);
    expect(
      steps.firstWhere((s) => s.taskId == 'approval').mode,
      TaskMode.person,
    );
    final connected = [for (final s in steps) ...s.connects];
    expect(connected, unorderedEquals(p.connections));

    final w = automated();
    final legs = planRun(p, w);
    expect(legs.where((l) => l.kind == LegKind.handover), isEmpty);
    final decision = legs.singleWhere((l) => l.kind == LegKind.decision);
    expect(decision.taskId, 'approval');
    expect(decision.duration, 4, reason: 'a person still takes the time');
    expect(totalOf(legs), lessThan(totalOf(planRun(p, baseline))));
    expect(automationSteps(p, w), isEmpty, reason: 'nothing left to do');
  });

  test('an imperfect process waits for people instead of failing', () {
    // Only payment automated: its input (order, by hand) is not connected,
    // and neither is its output (approval, by hand).
    final w = baseline.withMode('payment', TaskMode.automated);
    final legs = planRun(p, w);
    final waits = legs.where((l) => l.kind == LegKind.handover).toList();
    expect(waits.map((l) => l.taskId), containsAll(['payment', 'approval']));
    expect(
      waits.firstWhere((l) => l.taskId == 'payment').label,
      'Waiting for the order details',
    );
    expect(totalOf(legs), totalOf(planRun(p, baseline)) - 5 + 1);
  });

  test('a missing wire makes car B wait, even inside the workflow', () {
    var w = automated();
    final orderToPayment = p.connections.first;
    w = w.withWire(orderToPayment, wired: false);
    final waits = planRun(p, w).where((l) => l.kind == LegKind.handover);
    expect(waits.map((l) => l.taskId), ['payment']);
    expect(
      totalOf(planRun(p, w)),
      totalOf(planRun(p, automated())) + SimCosts.handover,
    );
    // Wired, but one side by hand: still a hand-over.
    w = automated().withMode('order', TaskMode.manual);
    expect(
      planRun(
        p,
        w,
      ).where((l) => l.kind == LegKind.handover).map((l) => l.taskId),
      ['payment'],
    );
    // Automate it repairs only what is missing.
    final fix = automationSteps(
      p,
      baseline.withMode('order', TaskMode.automated),
    );
    expect(fix.first.taskId, 'payment');
  });

  test('flipping: tasks go to the workflow, decisions to a person', () {
    final approval = p.taskById('approval')!;
    final order = p.taskById('order')!;
    expect(flippedMode(approval, TaskMode.manual), TaskMode.person);
    expect(flippedMode(order, TaskMode.manual), TaskMode.automated);
    expect(flippedMode(order, TaskMode.automated), TaskMode.manual);
  });

  test('frames: start line, stops at stations, then delivered', () {
    final legs = planRun(p, baseline);
    final start = frameAt(legs, 0, stations: stations);
    expect(start.progress, 0);
    expect(start.stopped, isFalse);

    // After the first drive the car stands at the order desk.
    final atOrder = frameAt(legs, 4.5, stations: stations);
    expect(atOrder.progress, closeTo(1 / 6, 1e-9));
    expect(atOrder.stopped, isTrue);
    expect(atOrder.leg!.label, 'Typing the order');

    final end = frameAt(legs, totalOf(legs).toDouble(), stations: stations);
    expect(end.delivered, isTrue);
    expect(end.progress, 1);
  });

  test('the same workflow always gives the same run', () {
    expect(
      planRun(p, automated()).map((l) => (l.kind, l.duration, l.taskId)),
      planRun(p, automated()).map((l) => (l.kind, l.duration, l.taskId)),
    );
  });

  test('one wire state for the board conduit and the graph wire', () {
    const p = deliveryProcess;
    final c = p.connections.first; // order > payment
    var w = Workflow.baseline(p);
    expect(wireStateOf(w, c), WireState.open);
    w = w.withWire(c, wired: true);
    expect(wireStateOf(w, c), WireState.byHand, reason: 'tasks by hand');
    w = w
        .withWire(c, wired: false)
        .withMode('order', TaskMode.automated)
        .withMode('payment', TaskMode.automated);
    expect(wireStateOf(w, c), WireState.missing, reason: 'B waits here');
    w = w.withWire(c, wired: true);
    expect(wireStateOf(w, c), WireState.flowing);
  });

  group('site sequence state', () {
    test('nodes show what the sequence has actually done', () {
      const placed = SiteSequenceState(
        phase: SitePhase.connect,
        nodesShown: 6,
        wiresDone: 1,
      );
      expect(placed.stateOf(SiteNode.experiment), NodeState.connected);
      expect(placed.stateOf(SiteNode.process), NodeState.connected);
      expect(placed.stateOf(SiteNode.execution), NodeState.placed);

      const assembling = SiteSequenceState(
        phase: SitePhase.assemble,
        nodesShown: 2,
      );
      expect(assembling.stateOf(SiteNode.execution), NodeState.hidden);

      const guiding = SiteSequenceState(
        phase: SitePhase.guide,
        nodesShown: 6,
        wiresDone: 5,
        current: SiteNode.results,
      );
      expect(guiding.stateOf(SiteNode.execution), NodeState.done);
      expect(guiding.stateOf(SiteNode.results), NodeState.running);
      expect(guiding.stateOf(SiteNode.contact), NodeState.armed);
    });

    test('every wire is a real relationship between two parts', () {
      for (final w in siteWires) {
        expect(w.from.index, lessThan(w.to.index), reason: w.carries);
      }
      expect(siteWires.map((w) => w.to).toSet().length, siteWires.length);
    });

    test('timings: the pulse runs at a speed, reduced motion is instant', () {
      const t = AutomateTimings();
      expect(t.pulse(520), const Duration(seconds: 1));
      expect(AutomateTimings.instant.pulse(sitePulseLength), Duration.zero);
      expect(
        AutomateTimings.instant.wireStep,
        isNot(Duration.zero),
        reason: 'each latch is still a visible step',
      );
    });
  });
}
