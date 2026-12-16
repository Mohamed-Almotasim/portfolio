import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';

/// Below this width the bench is a phone bench: the roads run down the
/// board ([RaceStage.wideWidth]) and the tools lie in a tray, so the
/// pieces no longer fit side by side. The focus system works only here;
/// wide benches keep every piece in view.
const double phoneBenchWidth = 720;

/// What the phone bench is arranged around (docs/DESIGN.md §12.10).
enum PhoneFocus {
  /// The miniature workbench: the board leads, the console is short, the
  /// tools rest in their tray.
  resting,

  /// The race brought closer: the fixtures fold up, the tray slides away,
  /// the full console with both slates docks under a taller board.
  race,

  /// A tool (Process, Results, Projects) brought forward: the console and
  /// the tray slide away and the board recedes behind it.
  tool,
}

/// The focus for this frame. Automate it is its own guided sequence: while
/// it is on, the phone bench keeps its plain layout and nothing is
/// focused. The contact card is a small sheet, not a focus.
PhoneFocus phoneFocusOf(StageState stage, {required bool sequenceActive}) {
  if (sequenceActive) return PhoneFocus.resting;
  if (stage.raceFocused) return PhoneFocus.race;
  return switch (stage.panel) {
    StagePanel.process ||
    StagePanel.results ||
    StagePanel.projects => PhoneFocus.tool,
    _ => PhoneFocus.resting,
  };
}

/// Where everything sits on a phone bench, for each focus. Pure geometry:
/// every rect is in page coordinates.
class PhoneBenchLayout {
  PhoneBenchLayout(
    this.size, {
    required this.focus,
    required this.rtl,
    required this.textScale,
    required this.plainConsole,
  });

  final Size size;
  final PhoneFocus focus;
  final bool rtl;
  final double textScale;

  /// The full console (slates and all) even at rest: Automate it runs.
  final bool plainConsole;

  static const margin = 8.0;
  static const trayHeight = 56.0;

  /// Room for the page corner at the bottom-start of the page.
  static const cornerRoom = 96.0;

  /// The full console: keys, clock, both slates, the status line.
  static const fullConsole = 176.0;

  /// The short console at rest: keys, then clock and status.
  double get restConsole =>
      112 + 60 * (textScale - 1).clamp(0.0, 1.0).toDouble();

  bool get showsFullConsole => plainConsole || focus == PhoneFocus.race;

  double get consoleHeight => showsFullConsole ? fullConsole : restConsole;

  /// The tray at rest, clear of the page corner.
  Rect get _trayHome => Rect.fromLTRB(
    rtl ? margin : cornerRoom,
    size.height - trayHeight - 4,
    rtl ? size.width - cornerRoom : size.width - margin,
    size.height - 4,
  );

  Rect _below(Rect r) => r.translate(0, size.height - r.top + 24);

  Rect get _consoleHome => Rect.fromLTWH(
    margin,
    _trayHome.top - AppSpacingPhone.gap - consoleHeight,
    size.width - margin * 2,
    consoleHeight,
  );

  /// Race focus: the console docks at the bottom, beside the page corner.
  Rect get _consoleDocked => Rect.fromLTRB(
    rtl ? margin : cornerRoom,
    size.height - fullConsole - 4,
    rtl ? size.width - cornerRoom : size.width - margin,
    size.height - 4,
  );

  Rect get tray => focus == PhoneFocus.resting ? _trayHome : _below(_trayHome);

  bool get trayAway => focus != PhoneFocus.resting;

  Rect get console => switch (focus) {
    PhoneFocus.resting => _consoleHome,
    PhoneFocus.race => _consoleDocked,
    PhoneFocus.tool => _below(_consoleHome),
  };

  bool get consoleAway => focus == PhoneFocus.tool;

  /// The board: everything above the console. Behind a tool it keeps its
  /// resting place and recedes instead of moving.
  Rect get board {
    final consoleTop = focus == PhoneFocus.race
        ? _consoleDocked.top
        : _consoleHome.top;
    return Rect.fromLTRB(
      margin,
      4,
      size.width - margin,
      consoleTop - AppSpacingPhone.gap,
    );
  }

  /// A tool brought forward: a sheet from the front edge of the bench,
  /// taller than the old one, the receded board still showing above it.
  Rect open(StagePanel p) {
    final share = switch (p) {
      StagePanel.contact => 0.42,
      // Automate it keeps the sheets it was designed with.
      _ when plainConsole => 0.64,
      StagePanel.process => 0.74,
      _ => 0.66,
    };
    final h = size.height * share;
    return Rect.fromLTWH(margin, size.height - h, size.width - margin * 2, h);
  }

  Rect closed(StagePanel p) => _below(open(p));
}

/// Spacing constants used only by the phone bench.
abstract final class AppSpacingPhone {
  static const gap = 8.0;
}

/// The brass tag on the board's corner: "Closer" at rest, "Back to bench"
/// with the race brought closer. The one way in, and the one way out.
class RaceFocusTag extends ConsumerWidget {
  const RaceFocusTag({super.key, required this.focused});

  final bool focused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = LabTokens.of(context);
    final stage = ref.read(stageControllerProvider.notifier);
    final label = context.lab(focused ? 'Back to bench' : 'Closer');
    return Tooltip(
      message: context.lab(
        focused ? 'Back to the bench' : 'Bring the race closer',
      ),
      child: Semantics(
        button: true,
        label: context.lab(
          focused ? 'Back to the bench' : 'Bring the race closer',
        ),
        excludeSemantics: true,
        child: Material(
          key: const Key('race-focus'),
          color: t.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: t.brass, width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: focused ? stage.close : stage.focusRace,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      focused ? Icons.zoom_in_map : Icons.zoom_out_map,
                      size: 18,
                      color: t.ink,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      maxLines: 1,
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: t.ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The board seen past a tool: set back and dimmed, still there. A tap
/// on it brings the race forward instead (the tool goes back to its tray).
class RecededBoard extends ConsumerWidget {
  const RecededBoard({
    super.key,
    required this.receded,
    required this.duration,
    required this.child,
  });

  final bool receded;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = AnimatedScale(
      scale: receded ? 0.94 : 1,
      duration: duration,
      curve: Curves.easeInOutCubic,
      child: AnimatedOpacity(
        opacity: receded ? 0.55 : 1,
        duration: duration,
        curve: Curves.easeInOutCubic,
        child: ExcludeSemantics(
          excluding: receded,
          child: IgnorePointer(ignoring: receded, child: child),
        ),
      ),
    );
    if (!receded) return board;
    return Stack(
      fit: StackFit.expand,
      children: [
        board,
        Semantics(
          button: true,
          label: context.lab('Back to the race'),
          excludeSemantics: true,
          child: GestureDetector(
            key: const Key('bench-backdrop'),
            behavior: HitTestBehavior.opaque,
            onTap: ref.read(stageControllerProvider.notifier).focusRace,
          ),
        ),
      ],
    );
  }
}

/// Folds the fixtures strip up while the race is brought closer on a
/// phone, and back down after. Nothing inside it changes.
class FoldAway extends StatelessWidget {
  const FoldAway({
    super.key,
    required this.folded,
    required this.duration,
    required this.child,
  });

  final bool folded;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: folded ? 0 : 1),
      duration: duration,
      curve: Curves.easeInOutCubic,
      builder: (context, v, child) => Align(
        alignment: Alignment.bottomCenter,
        heightFactor: v,
        child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
      ),
      child: ExcludeSemantics(
        excluding: folded,
        child: ExcludeFocus(
          excluding: folded,
          child: IgnorePointer(ignoring: folded, child: child),
        ),
      ),
    ),
  );
}
