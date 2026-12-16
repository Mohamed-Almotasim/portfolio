import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/automate_timings.dart';
import 'package:portfolio/features/automation/lab/desk_tools.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';
import 'package:portfolio/features/automation/lab/lab_widgets.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';
import 'package:portfolio/features/automation/lab/phone_focus.dart';
import 'package:portfolio/features/automation/lab/race_stage.dart';
import 'package:portfolio/features/automation/lab/results_panel.dart';
import 'package:portfolio/features/automation/lab/site_graph.dart';
import 'package:portfolio/features/automation/lab/site_sequence.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';
import 'package:portfolio/shared/layout/transition_region.dart';

/// Below this width the bench is a phone bench, arranged around what the
/// visitor is using (lab/phone_focus.dart).
const double stageSplitWidth = phoneBenchWidth;

/// `/automation`: the workbench, one screen, no scrolling. The miniature
/// board in the middle, the console in front of it, and three tools lying
/// at its edges: the blueprint roll (Process) at the start, the receipt
/// printer (Results) at the end, the card drawer (Projects) at the front
/// corner. On wide screens an open tool pushes the board aside, never over
/// it. "Automate it" runs the website's own workflow ([SiteSequence]).
class AutomationPage extends ConsumerStatefulWidget {
  const AutomationPage({super.key, this.open});

  /// A tool to open on arrival (`?open=projects`, from old case-study
  /// links).
  final String? open;

  @override
  ConsumerState<AutomationPage> createState() => _AutomationPageState();
}

class _AutomationPageState extends ConsumerState<AutomationPage> {
  @override
  void initState() {
    super.initState();
    final panel = StagePanel.values
        .where((p) => p.name == widget.open)
        .firstOrNull;
    if (panel != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(stageControllerProvider.notifier).open(panel);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = ref.watch(stageControllerProvider);
    final controller = ref.read(stageControllerProvider.notifier);
    final seq = ref.watch(siteSequenceProvider);
    final sequence = ref.read(siteSequenceProvider.notifier);
    // A checkpoint pressed on the board opens the blueprint at its node.
    ref.listen(labControllerProvider.select((l) => l.selectedTaskId), (_, id) {
      if (id != null && ref.read(stageControllerProvider).panel == null) {
        controller.open(StagePanel.process);
      }
    });
    // Automate it is its own guided sequence: starting it puts the phone
    // bench back at rest.
    ref.listen(siteSequenceProvider.select((s) => s.active), (_, active) {
      if (active && ref.read(stageControllerProvider).raceFocused) {
        controller.close();
      }
    });
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : seq.timings.panelMove;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    void openTool(StagePanel p) {
      sequence.stop();
      controller.toggle(p);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            seq.active ? sequence.stop() : controller.close(),
      },
      // Holds focus at first, so Esc works before anything is pressed.
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth < stageSplitWidth) {
              return _phoneBench(
                Size(c.maxWidth, c.maxHeight),
                stage: stage,
                seq: seq,
                rtl: rtl,
                duration: duration,
                openTool: openTool,
              );
            }
            final layout = StageLayout(
              Size(c.maxWidth, c.maxHeight),
              split: c.maxWidth >= stageSplitWidth,
              rtl: rtl,
            );
            final open = stage.panel;
            final board = layout.board(layout.split ? open : null);
            final compactConsole = !layout.split || c.maxWidth < 1100;
            return Stack(
              children: [
                AnimatedPositioned.fromRect(
                  rect: board,
                  duration: duration,
                  curve: Curves.easeInOutCubic,
                  child: TransitionRegion(
                    id: TransitionRegionId.hero,
                    child: _BoardArea(compact: !layout.split),
                  ),
                ),
                Positioned.fromRect(
                  rect: layout.console,
                  child: TransitionRegion(
                    id: TransitionRegionId.footer,
                    child: _Console(compact: compactConsole),
                  ),
                ),
                if (layout.split)
                  for (final p in const [
                    StagePanel.process,
                    StagePanel.results,
                    StagePanel.projects,
                  ])
                    AnimatedPositioned.fromRect(
                      rect: layout.tool(p, board),
                      duration: duration,
                      curve: Curves.easeInOutCubic,
                      child: AnimatedOpacity(
                        opacity: open == p ? 0 : 1,
                        duration: duration,
                        child: _Hidden(
                          hidden: open == p,
                          child: DeskTool(
                            panel: p,
                            onPressed: () => openTool(p),
                          ),
                        ),
                      ),
                    )
                else
                  Positioned.fromRect(
                    rect: layout.tray,
                    child: Row(
                      children: [
                        for (final p in const [
                          StagePanel.process,
                          StagePanel.results,
                          StagePanel.projects,
                        ]) ...[
                          if (p != StagePanel.process)
                            const SizedBox(width: AppSpacing.s8),
                          Expanded(
                            child: DeskTool(
                              panel: p,
                              onPressed: () => openTool(p),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                for (final p in StagePanel.values)
                  AnimatedPositioned.fromRect(
                    rect: open == p ? layout.open(p) : layout.closed(p),
                    duration: duration,
                    curve: Curves.easeInOutCubic,
                    child: _Hidden(
                      hidden: open != p,
                      child: ToolPanel(panel: p),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

extension on _AutomationPageState {
  /// The phone bench, arranged around what the visitor is using: at rest,
  /// the race brought closer, or a tool brought forward. Same pieces as
  /// the wide bench, same controllers; only where they sit changes.
  Widget _phoneBench(
    Size size, {
    required StageState stage,
    required SiteSequenceState seq,
    required bool rtl,
    required Duration duration,
    required void Function(StagePanel) openTool,
  }) {
    final focus = phoneFocusOf(stage, sequenceActive: seq.active);
    final phone = PhoneBenchLayout(
      size,
      focus: focus,
      rtl: rtl,
      textScale: MediaQuery.textScalerOf(context).scale(10) / 10,
      plainConsole: seq.active,
    );
    final open = stage.panel;
    Widget place(Rect rect, Widget child) => AnimatedPositioned.fromRect(
      rect: rect,
      duration: duration,
      curve: Curves.easeInOutCubic,
      child: child,
    );
    return Stack(
      children: [
        place(
          phone.board,
          TransitionRegion(
            id: TransitionRegionId.hero,
            child: RecededBoard(
              receded: focus == PhoneFocus.tool,
              duration: duration,
              child: _BoardArea(
                compact: true,
                // The tag is the way in and out of the race; the guided
                // sequence has its own controls.
                focusTag: seq.active ? null : focus == PhoneFocus.race,
              ),
            ),
          ),
        ),
        place(
          phone.console,
          TransitionRegion(
            id: TransitionRegionId.footer,
            child: AnimatedOpacity(
              opacity: phone.consoleAway ? 0 : 1,
              duration: duration,
              child: _Hidden(
                hidden: phone.consoleAway,
                child: _Console(
                  compact: true,
                  resting: !phone.showsFullConsole,
                ),
              ),
            ),
          ),
        ),
        place(
          phone.tray,
          AnimatedOpacity(
            opacity: phone.trayAway ? 0 : 1,
            duration: duration,
            child: _Hidden(
              hidden: phone.trayAway,
              child: Row(
                children: [
                  for (final p in const [
                    StagePanel.process,
                    StagePanel.results,
                    StagePanel.projects,
                  ]) ...[
                    if (p != StagePanel.process)
                      const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: DeskTool(panel: p, onPressed: () => openTool(p)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        for (final p in StagePanel.values)
          place(
            open == p ? phone.open(p) : phone.closed(p),
            _Hidden(
              hidden: open != p,
              child: ToolPanel(panel: p),
            ),
          ),
      ],
    );
  }
}

/// Where the board, the console, the tools at rest and each open tool sit.
class StageLayout {
  StageLayout(this.size, {required this.split, required this.rtl});

  final Size size;
  final bool split;
  final bool rtl;

  double get margin => split ? AppSpacing.s16 : AppSpacing.s8;

  /// Room at the start edge for the blueprint roll, at the end edge for
  /// the printer, and at the front for the console.
  static const startRoom = 64.0;
  static const endRoom = 88.0;
  double get consoleHeight => split ? (size.width < 1100 ? 160 : 76) : 176;
  double get trayHeight => split ? 0 : 56;

  /// The band the board and the side tools share.
  Rect get _band => split
      ? Rect.fromLTRB(
          margin,
          AppSpacing.s8,
          size.width - margin,
          size.height - consoleHeight - AppSpacing.s16,
        )
      : Rect.fromLTRB(
          margin,
          AppSpacing.s4,
          size.width - margin,
          size.height - consoleHeight - trayHeight - AppSpacing.s16,
        );

  bool _left(StagePanel p) => (p == StagePanel.process) != rtl;

  double get _processWidth => (size.width * 0.36).clamp(360.0, 480.0);
  double get _resultsWidth => (size.width * 0.3).clamp(320.0, 400.0);
  double get _projectsHeight => (size.height * 0.36).clamp(240.0, 300.0);
  double get _contactHeight => (size.height * 0.24).clamp(170.0, 210.0);

  Rect open(StagePanel p) {
    if (!split) {
      // Phones: bottom sheets, the board stays where it is.
      final h = size.height * (p == StagePanel.contact ? 0.42 : 0.64);
      return Rect.fromLTWH(margin, size.height - h, size.width - margin * 2, h);
    }
    final band = _band;
    return switch (p) {
      StagePanel.process || StagePanel.results => () {
        final w = p == StagePanel.process ? _processWidth : _resultsWidth;
        final x = _left(p) ? band.left : band.right - w;
        return Rect.fromLTWH(x, band.top + 8, w, band.height - 8);
      }(),
      StagePanel.projects => Rect.fromLTWH(
        band.left,
        size.height - _projectsHeight - margin,
        band.width,
        _projectsHeight,
      ),
      StagePanel.contact => Rect.fromLTWH(
        band.left,
        band.top,
        band.width,
        _contactHeight,
      ),
    };
  }

  /// Just off its own edge, so it slides in from that side.
  Rect closed(StagePanel p) {
    final r = open(p);
    if (!split) return r.translate(0, size.height - r.top + 24);
    return switch (p) {
      StagePanel.process || StagePanel.results =>
        _left(p)
            ? r.translate(-(r.right + 24), 0)
            : r.translate(size.width - r.left + 24, 0),
      StagePanel.projects => r.translate(0, size.height - r.top + 24),
      StagePanel.contact => r.translate(0, -(r.bottom + 24)),
    };
  }

  /// The board: the band less the tools' room, less the open tool.
  Rect board(StagePanel? open) {
    final band = _band;
    final full = split
        ? Rect.fromLTRB(
            rtl ? band.left + endRoom - margin : band.left + startRoom - margin,
            band.top,
            rtl
                ? band.right - startRoom + margin
                : band.right - endRoom + margin,
            band.bottom,
          )
        : band;
    if (open == null) {
      // Not wider than a comfortable look at the town, and no taller than
      // a board is: the spare wall around it is breathing room.
      final w = math.min(full.width, 1240.0);
      final h = split ? math.min(full.height, w * 0.58) : full.height;
      return Rect.fromLTWH(
        full.left + (full.width - w) / 2,
        full.top + (full.height - h) / 2,
        w,
        h,
      );
    }
    final p = this.open(open);
    final gap = margin;
    return switch (open) {
      StagePanel.process || StagePanel.results =>
        _left(open)
            ? Rect.fromLTRB(p.right + gap, full.top, full.right, full.bottom)
            : Rect.fromLTRB(full.left, full.top, p.left - gap, full.bottom),
      StagePanel.projects => Rect.fromLTRB(
        full.left,
        full.top,
        full.right,
        p.top - gap,
      ),
      StagePanel.contact => Rect.fromLTRB(
        full.left,
        p.bottom + gap,
        full.right,
        full.bottom,
      ),
    };
  }

  /// The console in front of the board, clear of the page corner (start)
  /// and the drawer (end).
  Rect get console {
    if (!split) {
      return Rect.fromLTWH(
        margin,
        size.height - consoleHeight - trayHeight - AppSpacing.s8,
        size.width - margin * 2,
        consoleHeight,
      );
    }
    const cornerRoom = 108.0, drawerRoom = 212.0;
    final left = rtl ? drawerRoom : cornerRoom;
    final right = rtl ? cornerRoom : drawerRoom;
    final width = math.min(size.width - left - right, 980.0);
    return Rect.fromLTWH(
      left + (size.width - left - right - width) / 2,
      size.height - consoleHeight - AppSpacing.s8,
      width,
      consoleHeight,
    );
  }

  /// Phones: the three tools in a row under the console, clear of the
  /// page corner.
  Rect get tray => Rect.fromLTRB(
    rtl ? margin : 72,
    size.height - trayHeight - AppSpacing.s4,
    rtl ? size.width - 72 : size.width - margin,
    size.height - AppSpacing.s4,
  );

  /// Where a tool rests on the bench, beside [board].
  Rect tool(StagePanel p, Rect board) {
    switch (p) {
      case StagePanel.process:
        final h = math.min(200.0, board.height * 0.5);
        final x = rtl ? size.width - 8 - 48 : 8.0;
        return Rect.fromLTWH(x, board.center.dy - h / 2, 48, h);
      case StagePanel.results:
        final x = rtl ? 10.0 : size.width - 10 - 70;
        return Rect.fromLTWH(x, board.center.dy - 50, 70, 100);
      default:
        final x = rtl ? 16.0 : size.width - 16 - 180;
        return Rect.fromLTWH(x, size.height - 76, 180, 68);
    }
  }
}

/// Keeps a closed tool out of focus, pointer and screen-reader reach while
/// it waits off screen.
class _Hidden extends StatelessWidget {
  const _Hidden({required this.hidden, required this.child});

  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: hidden,
    child: ExcludeFocus(
      excluding: hidden,
      child: IgnorePointer(ignoring: hidden, child: child),
    ),
  );
}

/// The board, with the website's graph over it while the sequence
/// assembles, and the graph's strip above it while the page runs.
class _BoardArea extends ConsumerWidget {
  const _BoardArea({required this.compact, this.focusTag});

  final bool compact;

  /// Phones: null for no focus tag; otherwise whether the race is the
  /// focus (the tag reads "Back to bench") or not ("Closer").
  final bool? focusTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seq = ref.watch(siteSequenceProvider);
    final reduced = MediaQuery.disableAnimationsOf(context);
    // The camera leans in on the start line while the page introduces the
    // experiment.
    final focus = !reduced && seq.current == SiteNode.experiment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (seq.folded) ...[
          SequenceStrip(compact: compact),
          const SizedBox(height: AppSpacing.s8),
        ],
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRect(
                  child: AnimatedScale(
                    scale: focus ? 1.12 : 1,
                    alignment: Directionality.of(context) == TextDirection.rtl
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    duration: reduced
                        ? Duration.zero
                        : seq.timings.panelMove * 2,
                    curve: Curves.easeInOutCubic,
                    // Phones at rest: a tap on the board (outside its
                    // checkpoints, which win) brings the race closer, like
                    // the tag. Always present, so the race never remounts.
                    child: GestureDetector(
                      key: const Key('board-tap'),
                      excludeFromSemantics: true,
                      onTap: focusTag == false
                          ? ref.read(stageControllerProvider.notifier).focusRace
                          : null,
                      child: const RaceStage(),
                    ),
                  ),
                ),
              ),
              if (focusTag case final focused?)
                PositionedDirectional(
                  top: 14,
                  end: 14,
                  child: RaceFocusTag(focused: focused),
                ),
              if (seq.active && !seq.folded)
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 8 : 28),
                    child: const SiteGraphSheet(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The console in front of the board: Race and Automate it, the flip
/// clock, a chalk slate per van, and one line saying what happened.
class _Console extends ConsumerWidget {
  const _Console({required this.compact, this.resting = false});

  final bool compact;

  /// Phones at rest: only the keys, the clock and the status. The slates
  /// come back with the race brought closer (the board and its spoken
  /// description still say where each van is).
  final bool resting;

  String _status(LabState lab) => switch (lab.phase) {
    LabPhase.ready when lab.workflow.isBaseline => 'Same process. Who wins?',
    LabPhase.ready => 'Car B has your process. Race it.',
    LabPhase.automating => 'Wiring car B…',
    LabPhase.running => 'Racing…',
    LabPhase.finished => resultSentence(lab.lastResult!),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lab = ref.watch(labControllerProvider);
    final race = ref.read(labControllerProvider.notifier);
    final seq = ref.watch(siteSequenceProvider);
    final t = LabTokens.of(context);
    final text = Theme.of(context).textTheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final controller = ref.read(labControllerProvider.notifier);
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

    final start = LabButton(
      key: const Key('start-experiment'),
      kind: LabKey.start,
      expand: compact,
      icon: Icons.flag,
      label: switch (lab.phase) {
        LabPhase.running => 'Racing…',
        LabPhase.finished => 'Race again',
        _ => 'Race',
      },
      onPressed: lab.busy || seq.running
          ? null
          : () {
              if (lab.phase == LabPhase.finished) race.reset();
              race.start();
            },
    );
    final automate = LabButton(
      key: const Key('automate-it'),
      kind: LabKey.automate,
      expand: compact,
      icon: Icons.account_tree_outlined,
      label: 'Automate it',
      onPressed: seq.running || lab.busy
          ? null
          : () => ref
                .read(siteSequenceProvider.notifier)
                .start(timings: reduced ? AutomateTimings.instant : null),
    );
    final status = Semantics(
      liveRegion: true,
      child: Text(
        context.lab(_status(lab)),
        key: const Key('lab-status'),
        style: text.titleSmall?.copyWith(color: t.roadMark),
      ),
    );
    final slateA = _Slate(
      name: 'Car A',
      letter: 'A',
      colour: t.manual,
      status: carStatus(lab, frameA),
    );
    final slateB = _Slate(
      name: 'Car B',
      letter: 'B',
      colour: t.auto,
      status: carStatus(lab, frameB),
    );
    // Side by side on the bench, stacked on a phone.
    Widget piece(String id, Widget child) => MechanicalPiece(
      id: 'console:$id',
      kind: PieceKind.accessories,
      child: child,
    );
    final slates = compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              piece('a', slateA),
              const SizedBox(height: 4),
              piece('b', slateB),
            ],
          )
        : Row(
            children: [
              Flexible(child: piece('a', slateA)),
              const SizedBox(width: AppSpacing.s8),
              Flexible(child: piece('b', slateB)),
            ],
          );
    final reset = lab.phase == LabPhase.finished && !seq.running
        ? IconButton(
            key: const Key('reset-race'),
            tooltip: context.lab('Back to the start'),
            onPressed: race.reset,
            icon: Icon(Icons.replay, color: t.roadMark),
          )
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: t.road,
        borderRadius: BorderRadius.circular(14),
        border: Border(bottom: BorderSide(color: t.lipOf(t.road), width: 4)),
        boxShadow: [
          BoxShadow(
            color: t.shadow.withValues(alpha: t.night ? 0.5 : 0.16),
            offset: const Offset(4, 6),
            blurRadius: 10,
          ),
        ],
      ),
      // Phones: the console's height animates as the bench rearranges, so
      // its content never overflows mid-move (it is clipped instead).
      child: compact
          ? LayoutBuilder(
              builder: (context, constraints) {
                final wideCompact = constraints.maxWidth >= 460;
                final compactSlates = wideCompact
                    ? Row(
                        children: [
                          Expanded(child: piece('a', slateA)),
                          const SizedBox(width: AppSpacing.s12),
                          Expanded(child: piece('b', slateB)),
                        ],
                      )
                    : slates;
                final content = SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: piece('start', start)),
                          const SizedBox(width: AppSpacing.s8),
                          Expanded(child: piece('automate', automate)),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      if (resting)
                        Row(
                          children: [
                            piece(
                              'clock',
                              _FlipClock(units: lab.elapsed.floor()),
                            ),
                            const SizedBox(width: AppSpacing.s8),
                            Expanded(child: status),
                            ?reset,
                          ],
                        )
                      else ...[
                        Row(
                          children: [
                            piece(
                              'clock',
                              _FlipClock(units: lab.elapsed.floor()),
                            ),
                            const SizedBox(width: AppSpacing.s8),
                            Expanded(child: compactSlates),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Row(
                          children: [
                            Expanded(child: status),
                            ?reset,
                          ],
                        ),
                      ],
                    ],
                  ),
                );
                if (constraints.maxWidth >= 240) return content;
                // A live viewport resize can briefly compress the positioned
                // console before the phone layout catches up.
                return FittedBox(
                  alignment: AlignmentDirectional.topStart,
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: 240, child: content),
                );
              },
            )
          : Row(
              children: [
                piece('start', start),
                const SizedBox(width: AppSpacing.s8),
                piece('automate', automate),
                const SizedBox(width: AppSpacing.s12),
                piece('clock', _FlipClock(units: lab.elapsed.floor())),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [status, const SizedBox(height: 3), slates],
                  ),
                ),
                ?reset,
              ],
            ),
    );
  }
}

/// A van's chalk slate on the console: its letter, its colour, what it is
/// doing.
class _Slate extends StatelessWidget {
  const _Slate({
    required this.name,
    required this.letter,
    required this.colour,
    required this.status,
  });

  final String name;
  final String letter;
  final Color colour;
  final String status;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    return Semantics(
      container: true,
      label: '${context.lab(name)}: ${context.lab(status)}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colour,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              letter,
              style: LabType.readout(context, size: 11, color: BenchColors.ink),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              context.lab(status),
              key: ValueKey('status-$name'),
              style: LabType.readout(
                context,
                size: 12,
                color: t.roadMark.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The race clock as flip digits: simulated units, said in full.
class _FlipClock extends StatelessWidget {
  const _FlipClock({required this.units});

  final int units;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    final digits = units.clamp(0, 999).toString().padLeft(3, '0');
    return Semantics(
      container: true,
      label: context.lab('Time $units units'),
      excludeSemantics: true,
      child: Row(
        key: const Key('race-clock'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final d in digits.split(''))
            Container(
              width: 20,
              height: 30,
              margin: const EdgeInsets.only(right: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.shadow,
                borderRadius: BorderRadius.circular(3),
              ),
              foregroundDecoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: t.roadMark.withValues(alpha: 0.08),
                    width: 15,
                  ),
                ),
              ),
              child: Text(
                d,
                style: LabType.readout(context, size: 17, color: t.roadMark),
              ),
            ),
          const SizedBox(width: 4),
          Text(
            context.lab('u'),
            style: LabType.readout(
              context,
              size: 11,
              color: t.roadMark.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
