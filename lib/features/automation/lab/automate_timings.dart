import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Every duration of the website-wide "Automate it" sequence, in one place
/// (docs/automation.md, "Pacing"). Each one is the length of a visible
/// state change; there are no idle waits. Tune here, not in the
/// controller. Tests use [instant] so the sequence stays deterministic.
class AutomateTimings {
  const AutomateTimings({
    this.panelMove = const Duration(milliseconds: 480),
    this.nodeAppear = const Duration(milliseconds: 240),
    this.nodeStagger = const Duration(milliseconds: 180),
    this.taskConfigure = const Duration(milliseconds: 700),
    this.wireDraw = const Duration(milliseconds: 420),
    this.wireLatch = const Duration(milliseconds: 160),
    this.signalSpeed = 520,
    this.experimentHold = const Duration(milliseconds: 1800),
    this.afterFinish = const Duration(milliseconds: 1200),
    this.ticketPrint = const Duration(milliseconds: 900),
    this.resultsHold = const Duration(milliseconds: 3000),
    this.projectsHold = const Duration(milliseconds: 2200),
    this.contactHold = const Duration(milliseconds: 2000),
  });

  /// Reduced motion: every movement is immediate; the holds stay (shorter)
  /// so each step can still be read.
  static const instant = AutomateTimings(
    panelMove: Duration.zero,
    nodeAppear: Duration.zero,
    nodeStagger: Duration(milliseconds: 60),
    taskConfigure: Duration.zero,
    wireDraw: Duration.zero,
    wireLatch: Duration(milliseconds: 60),
    signalSpeed: double.infinity,
    experimentHold: Duration(milliseconds: 1100),
    afterFinish: Duration(milliseconds: 600),
    ticketPrint: Duration.zero,
    resultsHold: Duration(milliseconds: 1800),
    projectsHold: Duration(milliseconds: 1300),
    contactHold: Duration(milliseconds: 1200),
  );

  /// A tool sliding in or out, the graph folding into its strip.
  final Duration panelMove;

  /// One node of the site graph fading and settling in.
  final Duration nodeAppear;

  /// Between two nodes appearing.
  final Duration nodeStagger;

  /// One of car B's tasks being refitted (the race's own Automate it).
  final Duration taskConfigure;

  /// A wire drawing from an output pin to an input pin.
  final Duration wireDraw;

  /// The wire latching: the target node turns connected.
  final Duration wireLatch;

  /// The execution pulse, in logical pixels per second of graph length.
  final double signalSpeed;

  /// The experiment step: the camera on the start line, both vans ready.
  final Duration experimentHold;

  /// After both vans deliver, before the results print.
  final Duration afterFinish;

  /// The receipt feeding out of the printer.
  final Duration ticketPrint;

  /// Reading time for the receipt (after it has printed).
  final Duration resultsHold;
  final Duration projectsHold;
  final Duration contactHold;

  /// One node: stagger, then its own appearance.
  Duration get nodeStep => nodeStagger + nodeAppear;

  /// One wire: drawing, then latching.
  Duration get wireStep => wireDraw + wireLatch;

  /// The pulse over [distance] logical pixels.
  Duration pulse(double distance) => signalSpeed.isInfinite
      ? Duration.zero
      : Duration(milliseconds: (distance / signalSpeed * 1000).round());
}

/// The timings in use. The page swaps in [AutomateTimings.instant] under
/// reduced motion; tests can override the whole thing.
final automateTimingsProvider = Provider<AutomateTimings>(
  (_) => const AutomateTimings(),
);
