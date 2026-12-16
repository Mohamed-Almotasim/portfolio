import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The desk tools around the race. Each one rests at its own edge of the
/// bench and opens one layer of the laboratory (docs/DESIGN.md §12.9).
enum StagePanel {
  /// The blueprint roll: car B's process as an editable node graph.
  /// Unrolls from the start side.
  process,

  /// The receipt printer: the last race, printed. From the end side.
  results,

  /// The index-card drawer: the automation project archive. From the
  /// bottom.
  projects,

  /// The brass tag: how to reach the engineer. From the top.
  contact,
}

@immutable
class StageState {
  const StageState({this.panel, this.raceFocused = false});

  /// The tool that is open; null leaves the race the whole bench.
  final StagePanel? panel;

  /// Phones only: the race brought closer (lab/phone_focus.dart). Never
  /// set together with [panel]: one thing is in focus at a time.
  final bool raceFocused;
}

/// Presentation only: which tool is open, and on a phone whether the race
/// is brought closer. It knows nothing about the race or the website-wide
/// sequence; both call it.
class StageController extends Notifier<StageState> {
  @override
  StageState build() => const StageState();

  /// Opens [panel], or closes it if it is already open.
  void toggle(StagePanel panel) =>
      state = StageState(panel: state.panel == panel ? null : panel);

  void open(StagePanel panel) => state = StageState(panel: panel);

  /// Back to the resting bench: no tool open, nothing brought closer.
  void close() => state = const StageState();

  /// Phones: brings the race closer (closing any tool).
  void focusRace() => state = const StageState(raceFocused: true);
}

final stageControllerProvider = NotifierProvider<StageController, StageState>(
  StageController.new,
);
