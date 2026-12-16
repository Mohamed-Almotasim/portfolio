import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/content/automation_projects.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/automation_projects_provider.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/automation/automation_content.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_pages.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';
import 'package:portfolio/features/automation/lab/process_graph.dart';
import 'package:portfolio/features/automation/lab/results_panel.dart';
import 'package:portfolio/features/automation/lab/site_sequence.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';
import 'package:portfolio/shared/utils/link_launcher.dart';

/// What each desk tool is called, out loud and on its label.
(String, String) toolName(StagePanel p) => switch (p) {
  StagePanel.process => (
    'Process',
    "Open the process blueprint: car B's workflow",
  ),
  StagePanel.results => ('Results', 'Open the results receipt'),
  StagePanel.projects => ('Projects', 'Open the project drawer'),
  StagePanel.contact => ('Contact', 'Contact the engineer'),
};

/// A tool lying on the bench at rest: the blueprint roll, the receipt
/// printer or the card drawer. A real button: focusable, 44 px or more,
/// named for screen readers; it lifts a little on hover and focus.
class DeskTool extends ConsumerStatefulWidget {
  const DeskTool({super.key, required this.panel, required this.onPressed});

  final StagePanel panel;
  final VoidCallback onPressed;

  @override
  ConsumerState<DeskTool> createState() => _DeskToolState();
}

class _DeskToolState extends ConsumerState<DeskTool> {
  bool _hot = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    final (label, spoken) = toolName(widget.panel);
    final races = ref.watch(
      labControllerProvider.select(
        (l) =>
            (l.lastResult == null ? 0 : 1) + (l.previousResult == null ? 0 : 1),
      ),
    );
    final painter = switch (widget.panel) {
      StagePanel.process => _RollPainter(t),
      StagePanel.results => _PrinterPainter(t, races),
      _ => _DrawerPainter(t),
    };
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MechanicalPiece(
      id: 'tool:${widget.panel.name}',
      kind: PieceKind.workbench,
      motion: switch (widget.panel) {
        StagePanel.process => PieceMotion.roll,
        StagePanel.results => PieceMotion.flutter,
        _ => PieceMotion.plain,
      },
      child: Semantics(
        button: true,
        label: context.lab(spoken),
        excludeSemantics: true,
        child: AnimatedSlide(
          offset: _hot && !reduced ? const Offset(0, -0.03) : Offset.zero,
          duration: const Duration(milliseconds: 160),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: Key('tab-${widget.panel.name}'),
              onTap: widget.onPressed,
              onHover: (h) => setState(() => _hot = h || _focused),
              onFocusChange: (f) => setState(() {
                _focused = f;
                _hot = f;
              }),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _focused ? t.brass : t.brass.withValues(alpha: 0),
                    width: 2,
                  ),
                ),
                padding: const EdgeInsets.all(3),
                child: CustomPaint(
                  painter: painter,
                  child: Center(
                    child: widget.panel == StagePanel.process
                        ? LayoutBuilder(
                            builder: (_, c) => RotatedBox(
                              // Upright on the bench, lying flat in the tray.
                              quarterTurns: c.maxHeight > c.maxWidth ? 3 : 0,
                              child: _ToolLabel(
                                label,
                                color: BlueprintColors.text,
                              ),
                            ),
                          )
                        : Padding(
                            padding: EdgeInsets.only(
                              top: widget.panel == StagePanel.projects
                                  ? 10
                                  : 22,
                            ),
                            child: _ToolLabel(
                              label,
                              color: widget.panel == StagePanel.results
                                  ? t.roadMark
                                  : BenchColors.paperInk,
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

class _ToolLabel extends StatelessWidget {
  const _ToolLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      context.lab(text),
      maxLines: 1,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(color: color, letterSpacing: 0.3),
    ),
  );
}

Paint _outline([double w = 1.5]) => Paint()
  ..color = BenchColors.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = w;

/// The blueprint roll: a Prussian-blue cylinder, plywood end caps, tied
/// with string.
class _RollPainter extends CustomPainter {
  const _RollPainter(this.t);

  final LabTokens t;

  @override
  void paint(Canvas canvas, Size size) {
    // Lying flat in the phone tray: the same roll, turned a quarter.
    if (size.width > size.height) {
      canvas
        ..save()
        ..translate(size.width, 0)
        ..rotate(math.pi / 2);
      _roll(canvas, Size(size.height, size.width));
      canvas.restore();
    } else {
      _roll(canvas, size);
    }
  }

  void _roll(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(2, 8, size.width - 2, size.height - 8),
      Radius.circular(size.width / 2),
    );
    canvas
      ..drawRRect(
        body.shift(const Offset(4, 5)),
        Paint()..color = t.shadow.withValues(alpha: 0.18),
      )
      ..drawRRect(body, Paint()..color = BlueprintColors.canvas)
      // The lit side of the cylinder.
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(body.left + 4, body.top + 10, 5, body.height - 20),
          const Radius.circular(3),
        ),
        Paint()..color = BlueprintColors.gridMajor,
      )
      ..drawRRect(body, _outline());
    for (final y in [body.top + 2.0, body.bottom - 2.0]) {
      final cap = Rect.fromCenter(
        center: Offset(size.width / 2, y),
        width: size.width - 4,
        height: 10,
      );
      canvas
        ..drawOval(cap, Paint()..color = t.ply)
        ..drawOval(cap, _outline(1.2));
    }
    final y = size.height * 0.72;
    canvas
      ..drawLine(
        Offset(2, y),
        Offset(size.width - 2, y),
        Paint()
          ..color = t.brass
          ..strokeWidth = 2,
      )
      ..drawLine(
        Offset(size.width - 4, y),
        Offset(size.width + 2, y + 9),
        Paint()
          ..color = t.brass
          ..strokeWidth = 1.5,
      );
  }

  @override
  bool shouldRepaint(_RollPainter old) => old.t != t;
}

/// The receipt printer: a dark box with a paper slot. Its tongue of paper
/// grows with each finished race (up to two); the lamp is lit when there
/// is a receipt to read.
class _PrinterPainter extends CustomPainter {
  const _PrinterPainter(this.t, this.races);

  final LabTokens t;
  final int races;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTRB(2, 14, size.width - 2, size.height - 4);
    final top = Path()
      ..moveTo(body.left, body.top)
      ..lineTo(body.left + 5, body.top - 7)
      ..lineTo(body.right + 1, body.top - 7)
      ..lineTo(body.right, body.top)
      ..close();
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          body.shift(const Offset(4, 5)),
          const Radius.circular(6),
        ),
        Paint()..color = t.shadow.withValues(alpha: 0.18),
      )
      ..drawPath(top, Paint()..color = t.topOf(t.road))
      ..drawPath(top, _outline(1.2))
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(6)),
        Paint()..color = t.road,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(6)),
        _outline(),
      );
    // Paper tongue from the slot.
    final tongue = 6.0 + races * 7;
    final slot = Rect.fromLTRB(
      body.left + 10,
      body.top - 4,
      body.right - 8,
      body.top - 4,
    );
    final paper = Path()..moveTo(slot.left, slot.top);
    paper.lineTo(slot.left, slot.top - tongue);
    final teeth = ((slot.width) / 6).floor();
    for (var i = 0; i < teeth; i++) {
      paper
        ..lineTo(slot.left + i * 6 + 3, slot.top - tongue - 3)
        ..lineTo(slot.left + i * 6 + 6, slot.top - tongue);
    }
    paper
      ..lineTo(slot.right, slot.top)
      ..close();
    canvas
      ..drawPath(paper, Paint()..color = t.paper)
      ..drawPath(paper, _outline(1))
      ..drawLine(
        slot.topLeft,
        slot.topRight,
        Paint()
          ..color = t.shadow
          ..strokeWidth = 2,
      )
      ..drawCircle(
        Offset(body.right - 9, body.bottom - 9),
        3,
        Paint()..color = races > 0 ? t.lamp : t.inkMute,
      );
  }

  @override
  bool shouldRepaint(_PrinterPainter old) => old.t != t || old.races != races;
}

/// The card drawer: a birch drawer front, a brass pull, the tops of index
/// cards showing above it.
class _DrawerPainter extends CustomPainter {
  const _DrawerPainter(this.t);

  final LabTokens t;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTRB(2, 14, size.width - 2, size.height - 4);
    for (var i = 0; i < 3; i++) {
      final card = Rect.fromLTWH(
        body.left + 14 + i * 9.0,
        body.top - 9 + i * 2.0,
        body.width - 40,
        12,
      );
      canvas
        ..drawRect(card, Paint()..color = t.paper)
        ..drawRect(card, _outline(1));
    }
    final top = Path()
      ..moveTo(body.left, body.top)
      ..lineTo(body.left + 5, body.top - 6)
      ..lineTo(body.right + 2, body.top - 6)
      ..lineTo(body.right, body.top)
      ..close();
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          body.shift(const Offset(4, 5)),
          const Radius.circular(4),
        ),
        Paint()..color = t.shadow.withValues(alpha: 0.18),
      )
      ..drawPath(top, Paint()..color = t.topOf(t.ply))
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(4)),
        Paint()..color = t.ply,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(4)),
        _outline(),
      );
    // Label frame (the label is the widget on top) and the pull.
    final frame = Rect.fromCenter(
      center: body.center + const Offset(0, -2),
      width: 74,
      height: 20,
    );
    canvas
      ..drawRect(frame, Paint()..color = t.paper)
      ..drawRect(
        frame,
        Paint()
          ..color = t.brass
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(body.center.dx, body.bottom - 7),
            width: 32,
            height: 5,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = t.brass,
      );
  }

  @override
  bool shouldRepaint(_DrawerPainter old) => old.t != t;
}

/// An open tool: its own material, a header with its name and a close
/// key, and its content.
class ToolPanel extends ConsumerWidget {
  const ToolPanel({super.key, required this.panel});

  final StagePanel panel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = LabTokens.of(context);
    final text = Theme.of(context).textTheme;
    final stage = ref.read(stageControllerProvider.notifier);
    final lab = ref.watch(labControllerProvider);
    final race = ref.read(labControllerProvider.notifier);
    final (title, _) = toolName(panel);

    final (Color bg, Color ink, Color edge) = switch (panel) {
      StagePanel.process => (
        BlueprintColors.canvas,
        BlueprintColors.text,
        BlueprintColors.nodeEdge,
      ),
      StagePanel.results => (t.paper, BenchColors.paperInk, t.line),
      StagePanel.projects => (t.ply, BenchColors.paperInk, t.plyEdge),
      StagePanel.contact => (t.panel, t.ink, t.brass),
    };

    final header = Row(
      children: [
        Expanded(
          child: Text(
            context.lab(switch (panel) {
              StagePanel.process => "Process · car B's workflow",
              StagePanel.contact => 'Contact the engineer',
              _ => title,
            }),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium?.copyWith(color: ink),
          ),
        ),
        if (panel == StagePanel.process) ...[
          IconButton(
            key: const Key('process-auto'),
            tooltip: context.lab('Wire car B for me'),
            onPressed: lab.busy
                ? null
                : () => race.automateIt(
                    instant: MediaQuery.disableAnimationsOf(context),
                  ),
            icon: Icon(Icons.auto_fix_high_outlined, color: ink),
          ),
          IconButton(
            key: const Key('process-reset'),
            tooltip: context.lab('Everything back to by hand'),
            onPressed: lab.busy || lab.workflow.isBaseline
                ? null
                : race.restoreManual,
            icon: Icon(Icons.restart_alt, color: ink),
          ),
        ],
        IconButton(
          key: Key('close-${panel.name}'),
          tooltip: context.lab('Close'),
          onPressed: () {
            ref.read(siteSequenceProvider.notifier).stop();
            stage.close();
          },
          icon: Icon(Icons.close, color: ink),
        ),
      ],
    );

    final body = switch (panel) {
      StagePanel.process => const ProcessGraph(),
      StagePanel.results => SingleChildScrollView(
        child: _Printed(
          child: ResultsPanel(onContact: () => stage.open(StagePanel.contact)),
        ),
      ),
      StagePanel.projects => const ProjectDrawer(),
      StagePanel.contact => const _ContactCard(),
    };

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (panel == StagePanel.process)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: Text(
                context.lab(labProcessHint),
                style: text.bodySmall?.copyWith(
                  color: BlueprintColors.textMute,
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: body,
            ),
          ),
        ],
      ),
    );

    final shape = panel == StagePanel.results
        ? const _ReceiptBorder()
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              panel == StagePanel.process ? 6 : LabShape.plate,
            ),
            side: BorderSide(
              color: edge,
              width: panel == StagePanel.contact ? 3 : 1.5,
            ),
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Material(
            key: Key('stage-panel-${panel.name}'),
            color: bg,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            shadowColor: t.shadow,
            child: content,
          ),
        ),
        // The blueprint's rolled edge, still curled at the top.
        if (panel == StagePanel.process)
          Positioned(
            left: -4,
            right: -4,
            top: -8,
            height: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: BlueprintColors.gridMajor,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: BenchColors.ink, width: 1.2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Receipt paper: square top, torn (zig-zag) bottom.
class _ReceiptBorder extends ShapeBorder {
  const _ReceiptBorder();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    const tooth = 8.0;
    final path = Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.bottom - tooth);
    final n = (rect.width / tooth).floor();
    final w = rect.width / n;
    for (var i = n; i > 0; i--) {
      path
        ..lineTo(rect.left + (i - 0.5) * w, rect.bottom)
        ..lineTo(rect.left + (i - 1) * w, rect.bottom - tooth);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

/// The receipt feeding out of the printer when a race result arrives.
/// Reduced motion: printed at once.
class _Printed extends ConsumerWidget {
  const _Printed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(labControllerProvider.select((l) => l.lastResult));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : ref.watch(siteSequenceProvider.select((s) => s.timings.ticketPrint));
    return TweenAnimationBuilder<double>(
      key: ValueKey(result),
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: v,
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// The automation project archive, as index cards in a drawer. Reads only
/// [automationProjectsProvider]; empty until there is real work.
class ProjectDrawer extends ConsumerStatefulWidget {
  const ProjectDrawer({super.key});

  @override
  ConsumerState<ProjectDrawer> createState() => _ProjectDrawerState();
}

class _ProjectDrawerState extends ConsumerState<ProjectDrawer> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(automationProjectsProvider);
    if (projects.isEmpty) return const _EmptyDrawer();
    final open = projects.where((p) => p.slug == _open).firstOrNull;
    if (open != null) {
      return _ProjectDetail(
        project: open,
        onBack: () => setState(() => _open = null),
      );
    }
    return ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final p in projects)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.s12),
            child: _IndexCard(
              key: Key('project-${p.slug}'),
              project: p,
              onPressed: () => setState(() => _open = p.slug),
            ),
          ),
      ],
    );
  }
}

class _EmptyDrawer extends ConsumerWidget {
  const _EmptyDrawer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = LabTokens.of(context);
    final text = Theme.of(context).textTheme;
    Widget slot() => Container(
      width: 120,
      margin: const EdgeInsetsDirectional.only(start: AppSpacing.s12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: t.plyEdge, width: 1.5),
      ),
    );
    return LayoutBuilder(
      builder: (context, c) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                key: const Key('projects-empty'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                decoration: BoxDecoration(
                  color: t.paper,
                  borderRadius: BorderRadius.circular(4),
                  border: Border(
                    top: BorderSide(
                      color: t.auto.withValues(alpha: 0.5),
                      width: 2,
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.lab(labProjectsEmptyTitle),
                        style: text.titleMedium?.copyWith(
                          color: BenchColors.paperInk,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        context.lab(labProjectsEmpty),
                        style: text.bodyMedium?.copyWith(
                          color: BenchColors.paperInk,
                        ),
                      ),
                      TextButton(
                        key: const Key('projects-contact'),
                        onPressed: () => ref
                            .read(stageControllerProvider.notifier)
                            .open(StagePanel.contact),
                        style: TextButton.styleFrom(
                          foregroundColor: BenchColors.autoText,
                          padding: EdgeInsets.zero,
                        ),
                        child: Text(
                          context.lab('Bring one process you repeat →'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Empty slots behind it: the drawer is waiting, not broken.
          if (c.maxWidth > 640) ...[slot(), slot()],
        ],
      ),
    );
  }
}

class _IndexCard extends StatelessWidget {
  const _IndexCard({super.key, required this.project, required this.onPressed});

  final AutomationProject project;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 240,
      child: Material(
        color: t.paper,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${project.category} · ${project.status.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LabType.readout(
                    context,
                    size: 11,
                    color: BenchColors.paperMute,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  project.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(color: BenchColors.paperInk),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Text(
                    project.summary,
                    overflow: TextOverflow.fade,
                    style: text.bodySmall?.copyWith(
                      color: BenchColors.paperInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectDetail extends ConsumerWidget {
  const _ProjectDetail({required this.project, required this.onBack});

  final AutomationProject project;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = LabTokens.of(context);
    final text = Theme.of(context).textTheme;
    const ink = BenchColors.paperInk;
    return Container(
      key: Key('project-detail-${project.slug}'),
      decoration: BoxDecoration(
        color: t.paper,
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: ListView(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onBack,
              style: TextButton.styleFrom(
                foregroundColor: BenchColors.autoText,
              ),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: Text(context.lab('All projects')),
            ),
          ),
          Text(
            '${project.category} · ${project.status.label}',
            style: LabType.readout(
              context,
              size: 12,
              color: BenchColors.paperMute,
            ),
          ),
          Text(project.title, style: text.titleLarge?.copyWith(color: ink)),
          const SizedBox(height: AppSpacing.s8),
          for (final para in project.description.split('\n\n'))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Text(para, style: text.bodyMedium?.copyWith(color: ink)),
            ),
          if (project.technologies.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tech in project.technologies)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: BenchColors.paperMute),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      tech,
                      style: LabType.readout(context, size: 12, color: ink),
                    ),
                  ),
              ],
            ),
          for (final image in project.images)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.asset(image.asset, semanticLabel: image.alt),
              ),
            ),
          if (project.links.isNotEmpty)
            Wrap(
              spacing: AppSpacing.s8,
              children: [
                for (final link in project.links)
                  TextButton(
                    onPressed: () =>
                        openLink(context, ref, Uri.parse(link.url)),
                    style: TextButton.styleFrom(
                      foregroundColor: BenchColors.autoText,
                    ),
                    child: Text('${link.label} ↗'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The contact card the brass tag opens: one line, the real contact
/// actions, and the page that says what to send.
class _ContactCard extends StatelessWidget {
  const _ContactCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.lab(labContactLine), style: text.titleMedium),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const AutomationContactActions(),
              TextButton(
                key: const Key('to-contact'),
                onPressed: () => context.go(AppRoutes.automationContact),
                child: Text(context.lab('What to send')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
