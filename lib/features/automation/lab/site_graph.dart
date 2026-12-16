import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/site_sequence.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';

/// What the sequence is doing, in a sentence, for every phase and node.
String sequenceCaption(SiteSequenceState s) => switch (s.phase) {
  SitePhase.idle => '',
  SitePhase.assemble => 'Placing the parts of this page.',
  SitePhase.connect => 'Connecting what each part hands the next.',
  SitePhase.arm => 'One test pulse through the whole graph.',
  SitePhase.done => 'Done. This page just ran its own workflow.',
  SitePhase.guide => switch (s.current!) {
    SiteNode.experiment => 'Experiment: two vans, the same package.',
    SiteNode.process => "Process: wiring car B's workflow.",
    SiteNode.execution => 'Execution: the race runs on the simulation.',
    SiteNode.results => 'Results: printed from the race that just ran.',
    SiteNode.projects => 'Projects: the archive of real work.',
    SiteNode.contact => 'Contact: bring one process you repeat.',
  },
};

Color _header(SiteNode n) => switch (n) {
  SiteNode.experiment => BlueprintColors.event,
  SiteNode.process => BlueprintColors.process,
  SiteNode.execution => BlueprintColors.function,
  SiteNode.results => BlueprintColors.output,
  SiteNode.projects || SiteNode.contact => BlueprintColors.supporting,
};

Color _onHeader(SiteNode n) =>
    n == SiteNode.process ? BlueprintColors.node : BlueprintColors.text;

(IconData, String) _stateCue(NodeState s) => switch (s) {
  NodeState.hidden ||
  NodeState.placed => (Icons.radio_button_unchecked, 'placed'),
  NodeState.connected => (Icons.link, 'connected'),
  NodeState.armed => (Icons.bolt, 'armed'),
  NodeState.running => (Icons.play_arrow_rounded, 'running'),
  NodeState.done => (Icons.check, 'done'),
};

/// Where the site graph's nodes sit, on a fixed logical canvas (scaled to
/// fit), across on wide stages and down on narrow ones. Its main path is
/// about [sitePulseLength] long, which the pulse's timing assumes.
class SiteGraphGeometry {
  SiteGraphGeometry({required this.vertical});

  final bool vertical;

  Size get canvas => vertical ? const Size(340, 490) : const Size(1060, 300);
  Size get node => vertical ? const Size(150, 76) : const Size(160, 76);

  Rect rect(SiteNode n) {
    final (x, y) = vertical
        ? switch (n) {
            SiteNode.experiment => (95.0, 8.0),
            SiteNode.process => (95.0, 104.0),
            SiteNode.execution => (95.0, 200.0),
            SiteNode.results => (95.0, 296.0),
            SiteNode.projects => (6.0, 408.0),
            SiteNode.contact => (184.0, 408.0),
          }
        : switch (n) {
            SiteNode.experiment => (10.0, 112.0),
            SiteNode.process => (230.0, 112.0),
            SiteNode.execution => (450.0, 112.0),
            SiteNode.results => (670.0, 112.0),
            SiteNode.projects => (890.0, 30.0),
            SiteNode.contact => (890.0, 194.0),
          };
    return Offset(x, y) & node;
  }

  Offset output(SiteNode n) =>
      vertical ? rect(n).bottomCenter : rect(n).centerRight;
  Offset input(SiteNode n) => vertical ? rect(n).topCenter : rect(n).centerLeft;

  Path wire(SiteWire w) {
    final a = output(w.from), b = input(w.to);
    final bend = vertical
        ? Offset(0, (b.dy - a.dy) / 2)
        : Offset((b.dx - a.dx) / 2, 0);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(
        (a + bend).dx,
        (a + bend).dy,
        (b - bend).dx,
        (b - bend).dy,
        b.dx,
        b.dy,
      );
  }
}

/// The website's own workflow on a blueprint sheet laid over the board
/// while it assembles, connects and arms.
class SiteGraphSheet extends ConsumerWidget {
  const SiteGraphSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(siteSequenceProvider);
    final seq = ref.read(siteSequenceProvider.notifier);
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, c) {
        final g = SiteGraphGeometry(vertical: c.maxWidth < 560);
        return Container(
          key: const Key('site-graph'),
          decoration: BoxDecoration(
            color: BlueprintColors.canvas,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: BlueprintColors.nodeEdge, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: LabTokens.of(context).shadow.withValues(alpha: 0.25),
                offset: const Offset(4, 8),
                blurRadius: 14,
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_tree_outlined,
                    size: 18,
                    color: BlueprintColors.text,
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        context.lab(sequenceCaption(s)),
                        key: const Key('sequence-caption'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(
                          color: BlueprintColors.text,
                        ),
                      ),
                    ),
                  ),
                  _SheetKey(
                    key: const Key('sequence-next'),
                    icon: Icons.skip_next_rounded,
                    label: 'Next',
                    onPressed: seq.next,
                  ),
                  _SheetKey(
                    key: const Key('sequence-stop'),
                    icon: Icons.stop_rounded,
                    label: 'Stop',
                    onPressed: seq.stop,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Expanded(
                child: CustomPaint(
                  painter: const _GridPainter(),
                  child: Center(
                    child: FittedBox(
                      child: SizedBox.fromSize(
                        size: g.canvas,
                        child: SiteGraphCanvas(geometry: g, state: s),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SheetKey extends StatelessWidget {
  const _SheetKey({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: BlueprintColors.text,
      minimumSize: const Size(44, 44),
    ),
    icon: Icon(icon, size: 18),
    label: Text(context.lab(label)),
  );
}

/// The nodes and wires on the logical canvas.
class SiteGraphCanvas extends StatelessWidget {
  const SiteGraphCanvas({
    super.key,
    required this.geometry,
    required this.state,
  });

  final SiteGraphGeometry geometry;
  final SiteSequenceState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final t = s.timings;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (i, w) in siteWires.indexed)
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              // Drawn while it is the wire being connected, then latched.
              tween: Tween(
                end:
                    i < s.wiresDone ||
                        (s.phase == SitePhase.connect && i == s.wiresDone)
                    ? 1
                    : 0,
              ),
              duration: t.wireDraw,
              curve: Curves.easeInOutCubic,
              builder: (_, progress, _) => CustomPaint(
                painter: _WirePainter(
                  path: geometry.wire(w),
                  progress: progress,
                  latched: i < s.wiresDone,
                  carries: context.lab(w.carries),
                  showLabel: !geometry.vertical,
                ),
              ),
            ),
          ),
        if (s.phase == SitePhase.arm)
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: t.pulse(sitePulseLength),
              builder: (_, p, _) =>
                  CustomPaint(painter: _PulsePainter(geometry, p)),
            ),
          ),
        for (final n in SiteNode.values)
          Positioned.fromRect(
            rect: geometry.rect(n),
            child: _NodeCard(
              node: n,
              state: s.stateOf(n),
              duration: t.nodeAppear,
            ),
          ),
      ],
    );
  }
}

class _NodeCard extends StatelessWidget {
  const _NodeCard({
    required this.node,
    required this.state,
    required this.duration,
  });

  final SiteNode node;
  final NodeState state;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final hidden = state == NodeState.hidden;
    final (icon, word) = _stateCue(state);
    final hot = state == NodeState.running;
    return Semantics(
      label: '${context.lab(node.title)}, ${context.lab(word)}',
      excludeSemantics: true,
      child: AnimatedSlide(
        offset: hidden ? const Offset(0, -0.2) : Offset.zero,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: hidden ? 0 : 1,
          duration: duration,
          child: AnimatedContainer(
            key: ValueKey('site-node-${node.name}'),
            duration: duration,
            decoration: BoxDecoration(
              color: BlueprintColors.node,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: hot ? BlueprintColors.exec : BlueprintColors.nodeEdge,
                width: hot ? 2.5 : 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: _header(node),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    context.lab(node.title),
                    maxLines: 1,
                    style: TextStyle(
                      color: _onHeader(node),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 3, 8, 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Text(
                          context.lab(node.subtitle),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: BlueprintColors.textMute,
                            fontSize: 12,
                          ),
                        ),
                        Row(
                          children: [
                            Icon(icon, size: 14, color: BlueprintColors.text),
                            const SizedBox(width: 4),
                            Text(
                              context.lab(word),
                              style: LabType.readout(
                                context,
                                size: 11.5,
                                color: BlueprintColors.text,
                              ),
                            ),
                          ],
                        ),
                      ],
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

/// One wire, drawn from its output pin up to [progress]; dashed while it
/// is being laid, solid chalk once it latches. Triangular pins at both
/// ends.
class _WirePainter extends CustomPainter {
  _WirePainter({
    required this.path,
    required this.progress,
    required this.latched,
    required this.carries,
    required this.showLabel,
  });

  final Path path;
  final double progress;
  final bool latched;
  final String carries;
  final bool showLabel;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * progress);
    canvas.drawPath(
      drawn,
      Paint()
        ..color = latched ? BlueprintColors.exec : BlueprintColors.workflow
        ..style = PaintingStyle.stroke
        ..strokeWidth = latched ? 3 : 2,
    );
    final start = metric.getTangentForOffset(0)!.position;
    canvas.drawCircle(start, 4.5, Paint()..color = BlueprintColors.exec);
    if (progress >= 1) {
      final end = metric.getTangentForOffset(metric.length)!.position;
      canvas.drawCircle(
        end,
        4.5,
        Paint()
          ..color = latched ? BlueprintColors.exec : BlueprintColors.workflow,
      );
    }
    if (latched && showLabel) {
      final mid = metric.getTangentForOffset(metric.length / 2)!.position;
      final tp = TextPainter(
        text: TextSpan(
          text: carries,
          style:
              GoogleFonts.ibmPlexMono(
                color: BlueprintColors.textMute,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ).copyWith(
                fontFamilyFallback: [
                  GoogleFonts.ibmPlexSansArabic().fontFamily!,
                ],
              ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, mid - Offset(tp.width / 2, tp.height + 6));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_WirePainter old) =>
      old.progress != progress || old.latched != latched;
}

/// The execution pulse: a lamp-coloured spark down the main path, then
/// along both branches at once.
class _PulsePainter extends CustomPainter {
  _PulsePainter(this.g, this.p);

  final SiteGraphGeometry g;
  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    const legs = 4;
    final at = math.min(p * legs, legs - 0.0001);
    final leg = at.floor();
    final f = at - leg;
    final wires = leg < 3 ? [siteWires[leg]] : [siteWires[3], siteWires[4]];
    for (final w in wires) {
      final m = g.wire(w).computeMetrics().first;
      final pos = m.getTangentForOffset(m.length * f)!.position;
      canvas
        ..drawCircle(
          pos,
          10,
          Paint()..color = BenchColors.lamp.withValues(alpha: 0.35),
        )
        ..drawCircle(pos, 5, Paint()..color = BenchColors.lamp);
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.p != p;
}

/// The blueprint's faint drafting grid: it has a purpose here (the sheet
/// is a drawing), so it stays; the board has none.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final minor = Paint()
      ..color = BlueprintColors.grid
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), minor);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), minor);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

/// The graph folded into a strip above the board while the page runs its
/// workflow, with the sequence's keys. At the end it offers the ways on.
class SequenceStrip extends ConsumerWidget {
  const SequenceStrip({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(siteSequenceProvider);
    final seq = ref.read(siteSequenceProvider.notifier);
    final stage = ref.read(stageControllerProvider.notifier);
    final text = Theme.of(context).textTheme;
    final done = s.phase == SitePhase.done;

    Widget chip(SiteNode n) {
      final state = s.stateOf(n);
      final (icon, word) = _stateCue(state);
      final hot = state == NodeState.running;
      return Semantics(
        label: '${context.lab(n.title)}, ${context.lab(word)}',
        excludeSemantics: true,
        child: AnimatedContainer(
          key: ValueKey('strip-${n.name}'),
          duration: s.timings.panelMove,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: hot ? BlueprintColors.exec : BlueprintColors.node,
            borderRadius: BorderRadius.circular(6),
            border: Border(top: BorderSide(color: _header(n), width: 3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: hot ? BlueprintColors.node : BlueprintColors.text,
              ),
              if (!compact || hot) ...[
                const SizedBox(width: 4),
                Text(
                  context.lab(n.title),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: hot ? BlueprintColors.node : BlueprintColors.text,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final keys = done
        ? [
            _SheetKey(
              key: const Key('sequence-replay'),
              icon: Icons.replay,
              label: 'Replay',
              onPressed: seq.replay,
            ),
            _SheetKey(
              key: const Key('sequence-back'),
              icon: Icons.first_page,
              label: 'Back to the start',
              onPressed: seq.backToStart,
            ),
            IconButton(
              key: const Key('sequence-close'),
              tooltip: context.lab('Close'),
              onPressed: seq.stop,
              icon: const Icon(Icons.close, color: BlueprintColors.text),
            ),
          ]
        : [
            _SheetKey(
              key: const Key('sequence-next'),
              icon: Icons.skip_next_rounded,
              label: 'Next',
              onPressed: seq.next,
            ),
            _SheetKey(
              key: const Key('sequence-stop'),
              icon: Icons.stop_rounded,
              label: 'Stop',
              onPressed: seq.stop,
            ),
          ];

    return Container(
      key: const Key('sequence-strip'),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: BlueprintColors.canvas,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: BlueprintColors.nodeEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final n in SiteNode.values) ...[
                        if (n != SiteNode.experiment)
                          Container(
                            width: compact ? 6 : 12,
                            height: 2,
                            color: BlueprintColors.exec.withValues(alpha: 0.6),
                          ),
                        chip(n),
                      ],
                    ],
                  ),
                ),
              ),
              ...keys,
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(
                context.lab(sequenceCaption(s)),
                key: const Key('sequence-caption'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: BlueprintColors.text),
              ),
            ),
          ),
          if (done)
            Wrap(
              spacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.lab('Explore:'),
                  style: text.bodySmall?.copyWith(
                    color: BlueprintColors.textMute,
                  ),
                ),
                for (final (p, label) in const [
                  (StagePanel.process, 'Process'),
                  (StagePanel.results, 'Results'),
                  (StagePanel.projects, 'Projects'),
                  (StagePanel.contact, 'Contact'),
                ])
                  TextButton(
                    key: Key('explore-${p.name}'),
                    onPressed: () {
                      seq.stop();
                      stage.open(p);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: BlueprintColors.workflow,
                      minimumSize: const Size(44, 36),
                    ),
                    child: Text(context.lab(label)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
