import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/content/case_study.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/work/case_studies_provider.dart';
import 'package:portfolio/features/work/widgets/project_phone.dart';
import 'package:portfolio/l10n/app_localizations.dart';
import 'package:portfolio/shared/layout/inspectable.dart';
import 'package:portfolio/shared/widgets/app_navbar.dart';
import 'package:portfolio/shared/widgets/app_section.dart';

/// Matches the phone's screen cross-fade, so row, title bar and screen move
/// together.
const _fade = Duration(milliseconds: 250);
const _idle = Duration(seconds: 5);

/// The bench: a register of projects beside a phone playing the selected
/// one. Auto-advances when a cycle ends, holding while the visitor hovers,
/// touches or has focus inside, until 5s after the last interaction.
class ProjectBench extends ConsumerStatefulWidget {
  const ProjectBench({super.key});

  @override
  ConsumerState<ProjectBench> createState() => _ProjectBenchState();
}

class _ProjectBenchState extends ConsumerState<ProjectBench> {
  final _progress = ValueNotifier<double>(0);
  final _phoneKey = GlobalKey();
  final _deviceKey = GlobalKey();
  int _index = 0;
  bool _automate = false;
  bool _hold = false;
  bool _focused = false;
  Timer? _idleTimer;
  ScrollPosition? _position;
  double _stickyY = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_stick);
      _position = position?..addListener(_stick);
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _position?.removeListener(_stick);
    _progress.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    _progress.value = 0;
    setState(() {
      _index = i;
      _automate = false;
    });
  }

  /// Any interaction holds auto-advance; 5s of quiet releases it.
  void _poke([Object? _]) {
    _idleTimer?.cancel();
    if (!_hold) setState(() => _hold = true);
    _idleTimer = Timer(_idle, () {
      if (mounted && !_focused) setState(() => _hold = false);
    });
  }

  /// Keeps the phone below the navbar while the list scrolls past, within
  /// the bench. A no-op while the phone is the taller column.
  void _stick() {
    if (MediaQuery.sizeOf(context).width < AppBreakpoints.tablet) return;
    final bench = context.findRenderObject() as RenderBox?;
    final phone = _phoneKey.currentContext?.findRenderObject() as RenderBox?;
    if (bench == null || phone == null || !bench.hasSize || !phone.hasSize) {
      return;
    }
    final top = bench.localToGlobal(Offset.zero).dy;
    final room = math.max(0.0, bench.size.height - phone.size.height);
    final y = (AppNavbar.height + AppSpacing.s24 - top).clamp(0.0, room);
    if (y != _stickyY) setState(() => _stickyY = y);
  }

  @override
  Widget build(BuildContext context) {
    final studies = ref.watch(featuredCaseStudiesProvider);
    if (studies.isEmpty) return const SizedBox.shrink();
    final n = studies.length;
    final i = _index % n;
    final study = studies[i];
    final l10n = AppLocalizations.of(context);
    final automationNodes = _automationNodes(study.slug, l10n);
    final hasAutomation = automationNodes != null;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final wide = viewportWidth >= (hasAutomation ? 900 : AppBreakpoints.tablet);
    final reduced = MediaQuery.disableAnimationsOf(context);
    void open() => context.go(AppRoutes.caseStudy(study.slug));

    final phone = ProjectPhone(
      key: _phoneKey,
      study: study,
      deviceKey: hasAutomation ? _deviceKey : null,
      // Compact loads only the active video.
      next: wide ? studies[(i + 1) % n] : null,
      autoAdvance: !_hold && !reduced,
      onCycleEnd: () => _select((i + 1) % n),
      onOpen: open,
      onSwipe: wide
          ? null
          : (d) {
              _poke();
              _select((i + d) % n);
            },
      progress: _progress,
    );
    final toggle = hasAutomation
        ? _ShopAutomationToggle(
            key: const Key('shop-automation-toggle'),
            automate: _automate,
            onChanged: (value) => setState(() => _automate = value),
          )
        : null;

    Widget leftDetail() {
      if (!hasAutomation) return _ActiveSpec(study: study);
      return SizedBox(
        height: 260,
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: _ActiveSpec(key: ValueKey(study.slug), study: study),
        ),
      );
    }

    final list = Inspectable(
      label: 'BenchList',
      note:
          'Every row keeps the same height whether active or not; the action '
          'fades in place and the progress line has its own 2px slot.',
      source: 'lib/features/landing/widgets/project_bench.dart:148',
      tokens: const ['AppDecorations.ruleStrong', 'AppSpacing.s16'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _HeaderRow(),
          for (final (j, s) in studies.indexed)
            _BenchRow(
              number: j + 1,
              study: s,
              active: j == i,
              progress: _progress,
              onSelect: () {
                _poke();
                _select(j);
              },
            ),
        ],
      ),
    );

    final body = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    list,
                    const SizedBox(height: AppSpacing.s32),
                    // What the phone is showing: the outcome, then its stack
                    // and role, so the list side carries as much as the
                    // phone instead of trailing off into empty space.
                    leftDetail(),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s48),
              AnimatedContainer(
                duration: AppMotion.of(
                  context,
                  const Duration(milliseconds: 350),
                ),
                curve: AppMotion.curve,
                width: viewportWidth >= 1100
                    ? (hasAutomation && _automate ? 640.0 : 560.0)
                    : 500.0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (toggle != null) ...[
                      toggle,
                      const SizedBox(height: AppSpacing.s16),
                    ] else
                      const SizedBox(height: 62),
                    if (hasAutomation)
                      _ShopPhoneFrame(
                        phone: phone,
                        deviceKey: _deviceKey,
                        nodes: automationNodes,
                        automate: _automate,
                        stickyY: _stickyY,
                      )
                    else
                      Transform.translate(
                        offset: Offset(0, _stickyY),
                        child: phone,
                      ),
                  ],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Tabs(
                studies: studies,
                index: i,
                progress: _progress,
                onSelect: (j) {
                  _poke();
                  _select(j);
                },
              ),
              const SizedBox(height: AppSpacing.s24),
              if (toggle != null) ...[
                toggle,
                const SizedBox(height: AppSpacing.s16),
              ],
              if (hasAutomation)
                _ShopPhoneFrame(
                  phone: phone,
                  deviceKey: _deviceKey,
                  nodes: automationNodes,
                  automate: _automate,
                  stickyY: 0,
                )
              else
                phone,
              const SizedBox(height: AppSpacing.s16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: open,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(
                    '${l10n.openCaseStudy} ${directionalArrow(context)}',
                    semanticsLabel: l10n.openCaseStudyOf(study.title),
                  ),
                ),
              ),
            ],
          );

    return Inspectable(
      label: 'ProjectBench',
      note:
          'Hover, touch or focus holds auto-advance; it resumes after 5s of '
          'quiet. Off-screen or in a hidden tab, playback pauses.',
      source: 'lib/features/landing/widgets/project_bench.dart:269',
      tokens: const ['AppBreakpoints.tablet', 'AppSpacing.s48'],
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (f) {
          _focused = f;
          _poke();
        },
        child: Listener(
          onPointerDown: _poke,
          onPointerHover: _poke,
          onPointerSignal: _poke,
          child: body,
        ),
      ),
    );
  }
}

List<(String, String)>? _automationNodes(String slug, AppLocalizations l10n) =>
    switch (slug) {
      'dukkan' => [
        (l10n.shopLowStock, l10n.shopLowStockDescription),
        (l10n.shopDailyReport, l10n.shopDailyReportDescription),
        (l10n.shopReorder, l10n.shopReorderDescription),
      ],
      'attend' => [
        (l10n.attendLateArrival, l10n.attendLateArrivalDescription),
        (l10n.attendDailyReport, l10n.attendDailyReportDescription),
        (l10n.attendAbsenceAlert, l10n.attendAbsenceAlertDescription),
      ],
      _ => null,
    };

class _ShopPhoneFrame extends StatefulWidget {
  const _ShopPhoneFrame({
    required this.phone,
    required this.deviceKey,
    required this.nodes,
    required this.automate,
    required this.stickyY,
  });

  final Widget phone;
  final GlobalKey deviceKey;
  final List<(String, String)> nodes;
  final bool automate;
  final double stickyY;

  @override
  State<_ShopPhoneFrame> createState() => _ShopPhoneFrameState();
}

class _ConnectorGeometry {
  const _ConnectorGeometry({this.deviceRect, this.dotCenters = const []});

  final Rect? deviceRect;
  final List<Offset?> dotCenters;

  bool closeTo(_ConnectorGeometry other) {
    if ((deviceRect == null) != (other.deviceRect == null)) return false;
    if (deviceRect != null && other.deviceRect != null) {
      final a = deviceRect!;
      final b = other.deviceRect!;
      if ((a.left - b.left).abs() > 0.5 ||
          (a.top - b.top).abs() > 0.5 ||
          (a.right - b.right).abs() > 0.5 ||
          (a.bottom - b.bottom).abs() > 0.5) {
        return false;
      }
    }
    if (dotCenters.length != other.dotCenters.length) return false;
    for (var i = 0; i < dotCenters.length; i++) {
      final a = dotCenters[i];
      final b = other.dotCenters[i];
      if ((a == null) != (b == null)) return false;
      if (a != null && b != null && (a - b).distance > 0.5) return false;
    }
    return true;
  }
}

class _ShopPhoneFrameState extends State<_ShopPhoneFrame>
    with TickerProviderStateMixin {
  static const _layoutDuration = Duration(milliseconds: 350);
  static const _staggerDuration = Duration(milliseconds: 900);
  static const _phoneScale = 0.82;

  late final AnimationController _layoutController;
  late final Animation<double> _layoutCurve;
  late final AnimationController _staggerController;

  final _frameKey = GlobalKey();
  final _dotKeys = List.generate(3, (_) => GlobalKey());
  final _geometry = ValueNotifier(const _ConnectorGeometry());

  double? _bezelTop;
  double? _bezelHeight;
  bool _measureScheduled = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _layoutController = AnimationController(
      vsync: this,
      duration: _layoutDuration,
    )..addListener(_scheduleMeasure);
    _layoutCurve = CurvedAnimation(
      parent: _layoutController,
      curve: AppMotion.curve,
      reverseCurve: AppMotion.curve.flipped,
    );
    _staggerController = AnimationController(
      vsync: this,
      duration: _staggerDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _syncControllers(immediate: true);
    }
  }

  @override
  void didUpdateWidget(covariant _ShopPhoneFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.automate != widget.automate) {
      _syncControllers(immediate: false);
    }
    if (oldWidget.stickyY != widget.stickyY) {
      _scheduleMeasure();
    }
  }

  void _syncControllers({required bool immediate}) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.automate) {
      if (reduced || immediate) {
        _layoutController.value = 1;
        _staggerController.value = 1;
      } else {
        _layoutController.forward();
        _staggerController.forward(from: 0);
      }
      _scheduleMeasure();
    } else {
      _staggerController.stop();
      _staggerController.value = 0;
      if (reduced || immediate) {
        _layoutController.value = 0;
      } else {
        _layoutController.reverse();
      }
    }
  }

  void _scheduleMeasure() {
    if (_measureScheduled || !mounted) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      _measure();
    });
  }

  void _measure() {
    final frameBox = _frameKey.currentContext?.findRenderObject() as RenderBox?;
    final deviceBox =
        widget.deviceKey.currentContext?.findRenderObject() as RenderBox?;
    if (frameBox == null ||
        deviceBox == null ||
        !frameBox.hasSize ||
        !deviceBox.hasSize) {
      return;
    }

    final topLeft = frameBox.globalToLocal(
      deviceBox.localToGlobal(Offset.zero),
    );
    final bottomRight = frameBox.globalToLocal(
      deviceBox.localToGlobal(deviceBox.size.bottomRight(Offset.zero)),
    );
    final deviceRect = Rect.fromPoints(topLeft, bottomRight);

    final dots = <Offset?>[];
    for (final key in _dotKeys) {
      final dotBox = key.currentContext?.findRenderObject() as RenderBox?;
      if (dotBox == null || !dotBox.hasSize) {
        dots.add(null);
      } else {
        final center = frameBox.globalToLocal(
          dotBox.localToGlobal(dotBox.size.center(Offset.zero)),
        );
        dots.add(center);
      }
    }

    final next = _ConnectorGeometry(deviceRect: deviceRect, dotCenters: dots);
    if (!_geometry.value.closeTo(next)) {
      _geometry.value = next;
    }

    final needsVerticalSync =
        _bezelTop == null ||
        _bezelHeight == null ||
        (_bezelTop! - deviceRect.top).abs() > 1.0 ||
        (_bezelHeight! - deviceRect.height).abs() > 1.0;
    if (needsVerticalSync && widget.automate) {
      setState(() {
        _bezelTop = deviceRect.top;
        _bezelHeight = deviceRect.height;
      });
      _scheduleMeasure();
    }
  }

  @override
  void dispose() {
    _layoutController.dispose();
    _staggerController.dispose();
    _geometry.dispose();
    super.dispose();
  }

  double _nodeProgress(int index) {
    // Staggered 150ms apart: 150ms, 300ms, 450ms over a 900ms total span.
    final start = (150 + index * 150) / 900;
    final end = start + (300 / 900);
    final t = ((_staggerController.value - start) / (end - start))
        .clamp(0.0, 1.0)
        .toDouble();
    return Curves.easeOutCubic.transform(t);
  }

  double _badgeProgress() {
    const start = 600 / 900;
    const end = 850 / 900;
    final t = ((_staggerController.value - start) / (end - start))
        .clamp(0.0, 1.0)
        .toDouble();
    return Curves.easeOutCubic.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    final nodes = widget.nodes;

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final vh = MediaQuery.sizeOf(context).height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile =
            viewportWidth < AppBreakpoints.mobile || constraints.maxWidth < 440;
        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: widget.phone),
              if (widget.automate) ...[
                const SizedBox(height: AppSpacing.s12),
                AnimatedBuilder(
                  animation: _staggerController,
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, node) in nodes.indexed)
                        _MobileAutomationNode(
                          label: node.$1,
                          description: node.$2,
                          progress: _nodeProgress(i),
                          isFirst: i == 0,
                          isLast: i == nodes.length - 1,
                          text: text,
                          deco: deco,
                        ),
                      const SizedBox(height: AppSpacing.s8),
                      Opacity(
                        opacity: _badgeProgress(),
                        child: Text(
                          l10n.shopAutomationBadge,
                          style: text.labelMedium?.copyWith(
                            color: deco.inkMute,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }

        if (widget.automate) _scheduleMeasure();

        final totalWidth = constraints.maxWidth;
        final phoneRatio = totalWidth >= 580 ? 0.52 : 0.54;
        final targetPhoneWidth = totalWidth * phoneRatio;
        final targetLaneWidth = totalWidth - targetPhoneWidth;

        // Fallback bezel estimate before the first post-frame measurement.
        final estTop = _bezelTop ?? (56.0 * _phoneScale);
        final estHeight = _bezelHeight ?? ((vh * 0.7) * _phoneScale);
        final y0 = estTop + estHeight * 0.20;
        final y1 = estTop + estHeight * 0.50;
        final slotGap = math.max(84.0, y1 - y0);
        // Dot center sits 8px below the top of a node row (4px top pad + 4px radius).
        final laneTopSpacer = math.max(0.0, y0 - 8.0);

        return Transform.translate(
          offset: Offset(0, widget.stickyY),
          child: AnimatedBuilder(
            animation: _layoutCurve,
            builder: (context, _) {
              final t = _layoutCurve.value;
              final phoneColWidth = lerpDouble(
                totalWidth,
                targetPhoneWidth,
                t,
              )!;
              final showLane = widget.automate || t > 0.01;
              final scale = lerpDouble(1.0, _phoneScale, t)!;

              return Stack(
                key: _frameKey,
                clipBehavior: Clip.none,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: phoneColWidth,
                        child: Transform.scale(
                          scale: scale,
                          alignment: rtl
                              ? Alignment.topRight
                              : Alignment.topLeft,
                          child: widget.phone,
                        ),
                      ),
                      if (showLane)
                        ClipRect(
                          clipBehavior: t < 1.0 ? Clip.hardEdge : Clip.none,
                          child: Align(
                            alignment: AlignmentDirectional.topStart,
                            widthFactor: t,
                            child: SizedBox(
                              width: targetLaneWidth,
                              child: AnimatedBuilder(
                                animation: _staggerController,
                                builder: (context, _) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(height: laneTopSpacer),
                                    for (final (i, node) in nodes.indexed)
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minHeight: i < nodes.length - 1
                                              ? slotGap
                                              : 0,
                                        ),
                                        child: Align(
                                          alignment:
                                              AlignmentDirectional.topStart,
                                          child: Opacity(
                                            opacity: _nodeProgress(i),
                                            child: Transform.translate(
                                              offset: Offset(
                                                0,
                                                6 * (1 - _nodeProgress(i)),
                                              ),
                                              child: _LaneNode(
                                                dotKey: _dotKeys[i],
                                                label: node.$1,
                                                description: node.$2,
                                                text: text,
                                                deco: deco,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: AppSpacing.s24),
                                    Opacity(
                                      opacity: _badgeProgress(),
                                      child: Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              start: 18,
                                            ),
                                        child: Text(
                                          l10n.shopAutomationBadge,
                                          style: text.labelMedium?.copyWith(
                                            color: deco.inkMute,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (widget.automate)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _LaneConnectorPainter(
                            repaint: Listenable.merge([
                              _staggerController,
                              _layoutCurve,
                              _geometry,
                            ]),
                            geometry: _geometry,
                            progressFor: _nodeProgress,
                            color: deco.accent,
                            rtl: rtl,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _LaneNode extends StatelessWidget {
  const _LaneNode({
    required this.dotKey,
    required this.label,
    required this.description,
    required this.text,
    required this.deco,
  });

  final GlobalKey dotKey;
  final String label;
  final String description;
  final TextTheme text;
  final AppDecorations deco;

  @override
  Widget build(BuildContext context) {
    final dot = Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Container(
        key: dotKey,
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: deco.accent, shape: BoxShape.circle),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dot,
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: text.labelSmall?.copyWith(color: deco.accentText),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(description, style: text.bodySmall?.copyWith(height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }
}

class _MobileAutomationNode extends StatelessWidget {
  const _MobileAutomationNode({
    required this.label,
    required this.description,
    required this.progress,
    required this.isFirst,
    required this.isLast,
    required this.text,
    required this.deco,
  });

  final String label;
  final String description;
  final double progress;
  final bool isFirst;
  final bool isLast;
  final TextTheme text;
  final AppDecorations deco;

  @override
  Widget build(BuildContext context) {
    final mobileMarker = SizedBox(
      width: 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 1, height: isFirst ? 14 : 8, color: deco.accent),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: deco.accent,
              shape: BoxShape.circle,
            ),
          ),
          if (!isLast) Container(width: 1, height: 20, color: deco.accent),
        ],
      ),
    );
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 8 * (1 - progress)),
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              mobileMarker,
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: isFirst ? 10 : 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: text.labelMedium?.copyWith(
                          color: deco.accentText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(description, style: text.bodyMedium),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LaneConnectorPainter extends CustomPainter {
  _LaneConnectorPainter({
    required super.repaint,
    required this.geometry,
    required this.progressFor,
    required this.color,
    required this.rtl,
  });

  final ValueNotifier<_ConnectorGeometry> geometry;
  final double Function(int index) progressFor;
  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry.value;
    final rect = g.deviceRect;
    if (rect == null || g.dotCenters.isEmpty) return;

    final phoneEdgeX = rtl ? rect.left : rect.right;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (var i = 0; i < g.dotCenters.length; i++) {
      final dot = g.dotCenters[i];
      if (dot == null) continue;
      final p = progressFor(i);
      if (p <= 0) continue;

      final y = dot.dy;
      final endX = lerpDouble(phoneEdgeX, dot.dx, p)!;
      linePaint.color = color.withValues(alpha: p);
      dotPaint.color = color.withValues(alpha: p);

      // Horizontal 1px accent line straight from the phone's bezel edge to the node dot.
      canvas.drawLine(Offset(phoneEdgeX, y), Offset(endX, y), linePaint);
      // Small accent anchor dot right on the phone's bezel edge at the same height.
      canvas.drawCircle(Offset(phoneEdgeX, y), 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_LaneConnectorPainter old) =>
      old.color != color || old.rtl != rtl;
}

/// Small local two-state control for the Dukkan shop showcase. State lives
/// only in [ProjectBench]; switching projects or revisiting the base app
/// clears the automation view.
class _ShopAutomationToggle extends StatelessWidget {
  const _ShopAutomationToggle({
    super.key,
    required this.automate,
    required this.onChanged,
  });

  final bool automate;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    final l10n = AppLocalizations.of(context);

    Widget option({
      required String label,
      required bool selected,
      required VoidCallback onTap,
      Key? key,
    }) {
      return Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: AnimatedContainer(
            duration: AppMotion.of(context, const Duration(milliseconds: 120)),
            curve: AppMotion.curve,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: AppSpacing.s12,
            ),
            color: selected
                ? deco.accent
                : Theme.of(context).colorScheme.surface,
            child: Text(
              label,
              style: text.labelMedium?.copyWith(
                color: selected ? deco.onAccent : deco.inkMute,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: deco.rule),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          option(
            label: l10n.shopBaseApp,
            selected: !automate,
            onTap: () => onChanged(false),
            key: const Key('shop-base-option'),
          ),
          option(
            label: l10n.shopAutomate,
            selected: automate,
            onTap: () => onChanged(true),
            key: const Key('shop-automate-option'),
          ),
        ],
      ),
    );
  }
}

/// The active project under the register: outcome, then stack and role as
/// mono spec lines.
class _ActiveSpec extends StatelessWidget {
  const _ActiveSpec({super.key, required this.study});

  final CaseStudy study;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    final label = text.labelSmall?.copyWith(color: deco.inkMute);
    final l10n = AppLocalizations.of(context);
    Widget line(String name, String value) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          SizedBox(width: 72, child: Text(name, style: label)),
          Expanded(child: Text(value, style: text.labelLarge)),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(study.outcome, style: text.bodyLarge),
          const SizedBox(height: AppSpacing.s12),
          line(l10n.stack, study.techStack.join(' / ')),
          line(l10n.role, study.role),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final deco = AppDecorations.of(context);
    final head = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: deco.inkMute);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: deco.ruleStrong)),
      ),
      child: _Columns(
        no: Text(l10n.colNo, style: head),
        name: Text(l10n.colProject, style: head),
        type: Text(l10n.colType, style: head),
        year: Text(l10n.colYear, style: head),
      ),
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns({
    required this.no,
    required this.name,
    required this.type,
    required this.year,
  });

  final Widget no, name, type, year;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final tight = c.maxWidth < 420;
        final noW = tight ? 32.0 : 48.0;
        final typeW = tight ? 112.0 : 152.0;
        final yearW = tight ? 44.0 : 72.0;
        final gap = tight ? AppSpacing.s8 : AppSpacing.s16;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            SizedBox(width: noW, child: no),
            Expanded(child: name),
            SizedBox(width: gap),
            SizedBox(width: typeW, child: type),
            SizedBox(width: gap),
            SizedBox(width: yearW, child: year),
          ],
        );
      },
    );
  }
}

/// One register row. Same height active or not: the action and the
/// progress line occupy their slots on every row and only fade.
class _BenchRow extends StatelessWidget {
  const _BenchRow({
    required this.number,
    required this.study,
    required this.active,
    required this.progress,
    required this.onSelect,
  });

  final int number;
  final CaseStudy study;
  final bool active;
  final ValueNotifier<double> progress;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fade = AppMotion.of(context, _fade);
    final mono = text.labelMedium?.copyWith(color: deco.inkMute);
    final l10n = AppLocalizations.of(context);

    return Semantics(
      selected: active,
      child: InkWell(
        onTap: onSelect,
        child: AnimatedContainer(
          duration: fade,
          curve: AppMotion.curve,
          color: active ? scheme.surfaceContainerLow : scheme.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s4,
                  AppSpacing.s16,
                  AppSpacing.s4,
                  0,
                ),
                child: _Columns(
                  no: AnimatedDefaultTextStyle(
                    duration: fade,
                    style: mono!.copyWith(
                      color: active ? deco.accentText : deco.inkMute,
                    ),
                    child: Text(number.toString().padLeft(2, '0')),
                  ),
                  name: Text(
                    study.title,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: text.titleMedium,
                    semanticsLabel: l10n.showOnPhone(study.title),
                  ),
                  type: Text(
                    study.type,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mono,
                  ),
                  year: Text(study.yearLabel, style: mono),
                ),
              ),
              LayoutBuilder(
                builder: (context, c) => Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: (c.maxWidth < 420 ? 32 : 48) + AppSpacing.s4,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AnimatedOpacity(
                      opacity: active ? 1 : 0,
                      duration: fade,
                      child: IgnorePointer(
                        ignoring: !active,
                        child: ExcludeFocus(
                          excluding: !active,
                          child: ExcludeSemantics(
                            excluding: !active,
                            child: TextButton(
                              onPressed: () =>
                                  context.go(AppRoutes.caseStudy(study.slug)),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              child: Text(
                                '${l10n.openCaseStudy} ${directionalArrow(context)}',
                                semanticsLabel: l10n.openCaseStudyOf(
                                  study.title,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _ProgressSlot(active: active, progress: progress),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2px at the bottom of a row: the rule, or the accent progress line.
class _ProgressSlot extends StatelessWidget {
  const _ProgressSlot({
    required this.active,
    required this.progress,
    this.rule = true,
  });

  final bool active;
  final ValueNotifier<double> progress;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final deco = AppDecorations.of(context);
    return SizedBox(
      height: 2,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (rule)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(height: 1, color: deco.rule),
            ),
          if (active)
            ValueListenableBuilder(
              valueListenable: progress,
              builder: (context, p, _) => FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: p,
                child: ColoredBox(color: deco.accent),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact: project names as a swipeable strip of tabs; the active one is
/// accent with the progress line as its underline.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.studies,
    required this.index,
    required this.progress,
    required this.onSelect,
  });

  final List<CaseStudy> studies;
  final int index;
  final ValueNotifier<double> progress;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final deco = AppDecorations.of(context);
    final label = Theme.of(context).textTheme.labelMedium;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: deco.rule)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (j, s) in studies.indexed)
              Semantics(
                selected: j == index,
                button: true,
                child: InkWell(
                  onTap: () => onSelect(j),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            AppSpacing.s4,
                            AppSpacing.s12,
                            AppSpacing.s16,
                            AppSpacing.s12 + 2,
                          ),
                          child: Text(
                            s.title,
                            style: label?.copyWith(
                              color: j == index
                                  ? deco.accentText
                                  : deco.inkMute,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _ProgressSlot(
                            active: j == index,
                            progress: progress,
                            rule: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
