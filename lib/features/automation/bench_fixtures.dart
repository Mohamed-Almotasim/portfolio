import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:portfolio/core/state/theme_mode_provider.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';
import 'package:portfolio/l10n/app_localizations.dart';
import 'package:portfolio/shared/layout/locale_transition_host.dart';
import 'package:portfolio/shared/widgets/language_toggle.dart';

/// Things fixed to the bench instead of a navbar (docs/DESIGN.md §12.10):
/// the brass nameplate, the desk lamp's pull-chain (theme), the brass
/// contact tag and the page corner back to the Flutter studio. Each is a
/// real button with a spoken name; the physical motion only decorates it.

/// A press feedback shared by the fixtures: a short focus/hover ring in
/// brass.
BoxDecoration _ring(LabTokens t, bool on, double radius) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(
    color: on ? t.brass : t.brass.withValues(alpha: 0),
    width: 2,
  ),
);

/// Arabic glyphs for the mono plates.
final _arabicFallback = [GoogleFonts.ibmPlexSansArabic().fontFamily!];

Widget _screw(LabTokens t, {double size = 7}) => CustomPaint(
  size: Size.square(size),
  painter: _ScrewPainter(t.brassShade, t.topOf(t.brass)),
);

class _ScrewPainter extends CustomPainter {
  const _ScrewPainter(this.slot, this.head);

  final Color slot;
  final Color head;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final d = Offset(math.cos(math.pi / 4), math.sin(math.pi / 4)) * r * 0.7;
    canvas
      ..drawCircle(c, r, Paint()..color = head)
      ..drawCircle(
        c,
        r,
        Paint()
          ..color = slot
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      )
      ..drawLine(
        c - d,
        c + d,
        Paint()
          ..color = slot
          ..strokeWidth = 1.2,
      );
  }

  @override
  bool shouldRepaint(_ScrewPainter old) => old.head != head;
}

/// The brass nameplate: who made this bench. Back to the laboratory.
class Nameplate extends StatefulWidget {
  const Nameplate({super.key, required this.onPressed, this.compact = false});

  final VoidCallback onPressed;
  final bool compact;

  @override
  State<Nameplate> createState() => _NameplateState();
}

class _NameplateState extends State<Nameplate> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    return Semantics(
      button: true,
      label: context.lab('Automation Laboratory, back to the bench'),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('nameplate'),
          onTap: widget.onPressed,
          onFocusChange: (f) => setState(() => _focus = f),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: _ring(t, _focus, 8),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: t.brass,
                borderRadius: BorderRadius.circular(5),
                border: Border(
                  bottom: BorderSide(color: t.brassShade, width: 3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _screw(t),
                  const SizedBox(width: 8),
                  Text(
                    context.lab(
                      widget.compact
                          ? 'MA · Lab'
                          : 'MA · Automation Laboratory',
                    ),
                    maxLines: 1,
                    style: GoogleFonts.ibmPlexMono(
                      color: BenchColors.ink,
                      fontSize: widget.compact ? 13 : 14,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.4,
                    ).copyWith(fontFamilyFallback: _arabicFallback),
                  ),
                  const SizedBox(width: 8),
                  _screw(t),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The desk lamp's pull-chain: the theme switch. A tug drops the bead and
/// lets it spring back; the lamp (the theme) changes.
class LampChain extends ConsumerStatefulWidget {
  const LampChain({super.key});

  @override
  ConsumerState<LampChain> createState() => _LampChainState();
}

class _LampChainState extends ConsumerState<LampChain> {
  int _tugs = 0;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final spoken = context.lab(
      'Desk lamp: ${dark ? l10n.themeToLight : l10n.themeToDark}',
    );
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: spoken,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: spoken,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('lamp-chain'),
            onTap: () {
              setState(() => _tugs++);
              ref.read(themeModeProvider.notifier).toggle(brightness);
            },
            onFocusChange: (f) => setState(() => _focus = f),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 44,
              height: 56,
              decoration: _ring(t, _focus, 10),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_tugs),
                tween: Tween(begin: 0, end: 1),
                duration: reduced || _tugs == 0
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                builder: (_, v, _) => CustomPaint(
                  painter: _ChainPainter(
                    t,
                    // Down and back up.
                    drop: math.sin(v * math.pi) * 7,
                    lit: !dark,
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

class _ChainPainter extends CustomPainter {
  const _ChainPainter(this.t, {required this.drop, required this.lit});

  final LabTokens t;
  final double drop;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final end = 34 + drop;
    for (var y = 0.0; y < end; y += 5) {
      canvas.drawCircle(Offset(x, y), 1.6, Paint()..color = t.brass);
    }
    final knob = Offset(x, end + 7);
    canvas
      ..drawOval(
        Rect.fromCenter(center: knob, width: 11, height: 15),
        Paint()..color = t.brass,
      )
      ..drawOval(
        Rect.fromCenter(center: knob, width: 11, height: 15),
        Paint()
          ..color = t.brassShade
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      )
      ..drawCircle(
        knob - const Offset(2, 3),
        1.8,
        Paint()..color = t.topOf(t.brass),
      );
  }

  @override
  bool shouldRepaint(_ChainPainter old) =>
      old.drop != drop || old.lit != lit || old.t != t;
}

/// The brass contact tag, hanging from a screw on its string: always on
/// the bench. [glowing] while the sequence points at it.
class ContactTag extends StatefulWidget {
  const ContactTag({super.key, required this.onPressed, this.glowing = false});

  final VoidCallback onPressed;
  final bool glowing;

  @override
  State<ContactTag> createState() => _ContactTagState();
}

class _ContactTagState extends State<ContactTag> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: context.lab('Hire me: contact the engineer'),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('contact-tag'),
          onTap: widget.onPressed,
          onHover: (h) => setState(() => _hot = h),
          onFocusChange: (f) => setState(() => _hot = f),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _screw(t, size: 8),
                Container(width: 1.5, height: 6, color: t.inkMute),
                AnimatedRotation(
                  // Swings a little on its string when touched.
                  turns: _hot && !reduced ? 0.012 : -0.008,
                  duration: const Duration(milliseconds: 220),
                  alignment: Alignment.topCenter,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.fromLTRB(10, 5, 12, 6),
                    decoration: BoxDecoration(
                      color: t.brass,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(4),
                        right: Radius.circular(12),
                      ),
                      border: Border.all(
                        color: widget.glowing || _hot ? t.lamp : t.brassShade,
                        width: widget.glowing || _hot ? 2.5 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: t.shadow.withValues(alpha: 0.2),
                          offset: const Offset(2, 3),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.ground,
                            border: Border.all(color: t.brassShade),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.lab('Hire me'),
                          style: GoogleFonts.ibmPlexMono(
                            color: BenchColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ).copyWith(fontFamilyFallback: _arabicFallback),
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

/// A dog-eared page corner, the portal between the two experiences
/// (docs/DESIGN.md §12.7). The sheet's corner is folded back, showing the
/// other experience underneath ([paper] with a ruler in [ink], the [ember]
/// and [label]). Hover or focus peels it further; pressing it switches.
/// On the bench it shows the Flutter page; on the Flutter page, the bench.
class PageCorner extends StatefulWidget {
  const PageCorner({
    super.key,
    required this.paper,
    required this.ink,
    required this.ember,
    required this.flap,
    required this.shadow,
    required this.focus,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
    this.rest = 72,
    this.peeled = 96,
    this.restOpacity = 1,
    this.compactTab = false,
    this.rtl,
  });

  /// The experience underneath.
  final Color paper;
  final Color ink;
  final Color ember;

  /// This sheet's back (the folded flap), its shadow and focus ring.
  final Color flap;
  final Color shadow;
  final Color focus;

  /// Painted on the uncovered corner, e.g. `Flutter`.
  final String label;

  /// Spoken name and tooltip.
  final String semanticLabel;
  final VoidCallback onPressed;

  /// Corner size at rest and peeled.
  final double rest;
  final double peeled;

  /// Artwork opacity at rest; the label stays legible over the page.
  final double restOpacity;

  /// When true, collapses the corner to a compact bottom-edge dog-ear label
  /// tab so it never occludes content above it.
  final bool compactTab;

  /// Mirrored for the bottom right corner; defaults to the text direction.
  final bool? rtl;

  @override
  State<PageCorner> createState() => _PageCornerState();
}

class _PageCornerState extends State<PageCorner> {
  bool _hot = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final rtl = widget.rtl ?? Directionality.of(context) == TextDirection.rtl;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final label = widget.semanticLabel;
    if (widget.compactTab) {
      return TweenAnimationBuilder<double>(
        tween: Tween(end: _hot || _focus ? widget.peeled : widget.rest),
        duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (_, h, _) => Semantics(
          container: true,
          button: true,
          label: label,
          onTap: widget.onPressed,
          excludeSemantics: true,
          child: ClipPath(
            clipper: _CornerTabHitClipper(rtl: rtl),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const Key('page-corner-control'),
                onTap: widget.onPressed,
                onHover: (v) => setState(() => _hot = v),
                onFocusChange: (f) => setState(() => _focus = f),
                splashFactory: NoSplash.splashFactory,
                overlayColor: WidgetStatePropertyAll(
                  widget.flap.withValues(alpha: 0),
                ),
                child: SizedBox(
                  height: h,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            key: const Key('page-corner-artwork'),
                            opacity: _hot || _focus ? 1 : widget.restOpacity,
                            duration: reduced
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            child: CustomPaint(
                              painter: _CornerTabPainter(
                                paper: widget.paper,
                                ink: widget.ink,
                                ember: widget.ember,
                                flap: widget.flap,
                                shadow: widget.shadow,
                                focus: _focus ? widget.focus : null,
                                rtl: rtl,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          rtl ? 22 : 12,
                          6,
                          rtl ? 12 : 22,
                          8,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            textDirection: Directionality.of(context),
                            style: GoogleFonts.ibmPlexMono(
                              color: widget.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ).copyWith(fontFamilyFallback: _arabicFallback),
                          ),
                        ),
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
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _hot || _focus ? widget.peeled : widget.rest),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (_, s, _) => SizedBox.square(
        dimension: s,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: AnimatedOpacity(
                key: const Key('page-corner-artwork'),
                opacity: _hot || _focus ? 1 : widget.restOpacity,
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                child: CustomPaint(
                  size: Size.square(s),
                  painter: _CornerPainter(
                    size: s,
                    paper: widget.paper,
                    ink: widget.ink,
                    ember: widget.ember,
                    flap: widget.flap,
                    shadow: widget.shadow,
                    focus: _focus ? widget.focus : null,
                    rtl: rtl,
                  ),
                ),
              ),
            ),
            Positioned(
              left: rtl ? null : 14,
              right: rtl ? 14 : null,
              bottom: 18,
              width: s - 22,
              height: 18,
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    softWrap: false,
                    textDirection: Directionality.of(context),
                    style: GoogleFonts.ibmPlexMono(
                      color: widget.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ).copyWith(fontFamilyFallback: _arabicFallback),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: ClipPath(
                clipper: _CornerHitClipper(rtl: rtl),
                child: Semantics(
                  container: true,
                  button: true,
                  label: label,
                  onTap: widget.onPressed,
                  excludeSemantics: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: const Key('page-corner-control'),
                      onTap: widget.onPressed,
                      onHover: (h) => setState(() => _hot = h),
                      onFocusChange: (f) => setState(() => _focus = f),
                      splashFactory: NoSplash.splashFactory,
                      overlayColor: WidgetStatePropertyAll(
                        widget.flap.withValues(alpha: 0),
                      ),
                      child: const Listener(
                        behavior: HitTestBehavior.opaque,
                        child: SizedBox.expand(),
                      ),
                    ),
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

class _CornerTabHitClipper extends CustomClipper<Path> {
  const _CornerTabHitClipper({required this.rtl});

  final bool rtl;

  @override
  Path getClip(Size size) {
    const cut = 14.0;
    final path = Path();
    if (rtl) {
      path
        ..moveTo(cut, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..lineTo(0, cut);
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width - cut, 0)
        ..lineTo(size.width, cut)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_CornerTabHitClipper oldClipper) => oldClipper.rtl != rtl;
}

class _CornerTabPainter extends CustomPainter {
  const _CornerTabPainter({
    required this.paper,
    required this.ink,
    required this.ember,
    required this.flap,
    required this.shadow,
    required this.focus,
    required this.rtl,
  });

  final Color paper;
  final Color ink;
  final Color ember;
  final Color flap;
  final Color shadow;
  final Color? focus;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size box) {
    canvas.save();
    if (rtl) {
      canvas
        ..translate(box.width, 0)
        ..scale(-1, 1);
    }
    final w = box.width;
    final h = box.height;
    const cut = 14.0;
    final tab = Path()
      ..moveTo(0, 0)
      ..lineTo(w - cut, 0)
      ..lineTo(w, cut)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas
      ..drawPath(
        tab.shift(const Offset(2, -1)),
        Paint()
          ..color = shadow.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawPath(tab, Paint()..color = paper);

    // Subtle ruler line along the bottom edge.
    final rule = Paint()
      ..color = ink.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(4, h - 4), Offset(w - 4, h - 4), rule);
    for (var x = 8.0; x < w - 6; x += 12) {
      canvas.drawLine(Offset(x, h - 4), Offset(x, h - 7), rule);
    }

    // Small brass/ember dog-ear fold on the top-right bevel.
    final dogEar = Path()
      ..moveTo(w - cut, 0)
      ..lineTo(w, cut)
      ..lineTo(w - cut, cut)
      ..close();
    canvas
      ..drawPath(dogEar, Paint()..color = Color.lerp(flap, paper, 0.45)!)
      ..drawPath(
        dogEar,
        Paint()
          ..color = shadow.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      )
      ..drawRect(Rect.fromLTWH(0, 0, 3, h), Paint()..color = ember);

    if (focus != null) {
      canvas.drawPath(
        tab,
        Paint()
          ..color = focus!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CornerTabPainter old) =>
      old.focus != focus ||
      old.flap != flap ||
      old.paper != paper ||
      old.ink != ink ||
      old.ember != ember ||
      old.shadow != shadow ||
      old.rtl != rtl;
}

class _CornerHitClipper extends CustomClipper<Path> {
  const _CornerHitClipper({required this.rtl});

  final bool rtl;

  @override
  Path getClip(Size size) {
    final path = Path();
    if (rtl) {
      path
        ..moveTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height);
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(0, size.height)
        ..lineTo(size.width, size.height);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_CornerHitClipper oldClipper) => oldClipper.rtl != rtl;
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter({
    required this.size,
    required this.paper,
    required this.ink,
    required this.ember,
    required this.flap,
    required this.shadow,
    required this.focus,
    required this.rtl,
  });

  final double size;
  final Color paper;
  final Color ink;
  final Color ember;
  final Color flap;
  final Color shadow;
  final Color? focus;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size box) {
    canvas.save();
    // Drawn for the bottom-left corner; mirrored for RTL.
    if (rtl) {
      canvas
        ..translate(box.width, 0)
        ..scale(-1, 1);
    }
    final h = box.height;
    final s = size;
    // The other experience underneath: paper, a ruler, the ember.
    final under = Path()
      ..moveTo(0, h - s)
      ..lineTo(0, h)
      ..lineTo(s, h)
      ..close();
    canvas
      ..save()
      ..clipPath(under)
      ..drawRect(Rect.fromLTWH(0, h - s, s, s), Paint()..color = paper);
    final rule = Paint()
      ..color = ink
      ..strokeWidth = 1;
    canvas.drawLine(Offset(4, h - 8), Offset(s, h - 8), rule);
    for (var x = 4.0; x < s; x += 8) {
      canvas.drawLine(
        Offset(x, h - 8),
        Offset(x, h - 8 - ((x - 4) % 32 == 0 ? 6 : 3)),
        rule,
      );
    }
    canvas
      ..drawRect(Rect.fromLTWH(6, h - s * 0.55, 18, 4), Paint()..color = ember)
      ..restore();
    // The dog-ear: the bench's sheet folded back over itself along the
    // diagonal, casting a soft shadow.
    final flapPath = Path()
      ..moveTo(0, h - s)
      ..lineTo(s, h)
      ..lineTo(s * 0.9, h - s * 0.9)
      ..close();
    canvas
      ..drawPath(
        flapPath.shift(const Offset(3, -2)),
        Paint()
          ..color = shadow.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawPath(flapPath, Paint()..color = Color.lerp(flap, paper, 0.35)!)
      ..drawPath(
        flapPath,
        Paint()
          ..color = shadow.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    if (focus != null) {
      canvas.drawPath(
        under,
        Paint()
          ..color = focus!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CornerPainter old) =>
      old.size != size ||
      old.focus != focus ||
      old.flap != flap ||
      old.paper != paper ||
      old.ink != ink ||
      old.ember != ember ||
      old.shadow != shadow ||
      old.rtl != rtl;
}

/// The language key: a small brass key on the bench showing the other
/// language's first letter (ع, or EN from Arabic). Pressing it takes the
/// bench apart and rebuilds it in that language ([MechanicalEffect]);
/// disabled while a transition runs.
class LanguageKey extends StatefulWidget {
  const LanguageKey({super.key});

  @override
  State<LanguageKey> createState() => _LanguageKeyState();
}

class _LanguageKeyState extends State<LanguageKey> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final t = LabTokens.of(context);
    final host = LocaleTransitionHost.of(context);
    final toArabic = otherLocale(context).languageCode == 'ar';
    final name = AppLocalizations.of(context).switchLanguage;
    return ValueListenableBuilder(
      valueListenable: host.running,
      builder: (context, running, _) => Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          enabled: !running,
          label: name,
          excludeSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const Key('language-key'),
              onTap: running
                  ? null
                  : () => host.switchLocale(
                      otherLocale(context),
                      effect: MechanicalEffect(
                        spark: t.lamp,
                        shadow: t.shadow,
                        socket: t.brassShade,
                        timings: const MechanicalTimings(
                          stagger: 70,
                          detach: 120,
                          outMin: 140,
                          outMax: 240,
                          hold: 40,
                          returnStagger: 100,
                          returnMin: 180,
                          returnMax: 260,
                          settle: 120,
                        ),
                      ),
                    ),
              onFocusChange: (f) => setState(() => _focus = f),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(4),
                decoration: _ring(t, _focus, 10),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.brass,
                    borderRadius: BorderRadius.circular(6),
                    border: Border(
                      bottom: BorderSide(color: t.brassShade, width: 3),
                    ),
                  ),
                  child: Text(
                    toArabic ? 'ع' : 'EN',
                    style: GoogleFonts.ibmPlexSansArabic(
                      color: BenchColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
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
