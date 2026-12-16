import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/bench_fixtures.dart';
import 'package:portfolio/features/automation/experience_portal.dart';
import 'package:portfolio/features/automation/lab/mechanical_transition.dart';
import 'package:portfolio/features/automation/lab/phone_focus.dart';
import 'package:portfolio/features/automation/lab/site_sequence.dart';
import 'package:portfolio/features/automation/lab/stage_controller.dart';
import 'package:portfolio/shared/layout/page_turn_effects.dart';
import 'package:portfolio/shared/layout/transition_region.dart';

/// Shell for everything under `/automation`: the workbench. No navbar,
/// no drawer, no inspector; its own theme, English or Arabic. The
/// bench's fixtures stand in for navigation: the nameplate, the lamp
/// pull-chain (theme), the brass contact tag, and the page corner back to
/// the Flutter studio.
class AutomationShell extends ConsumerStatefulWidget {
  const AutomationShell({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  /// Height of the strip the fixtures stand in.
  static const fixturesHeight = 64.0;

  @override
  ConsumerState<AutomationShell> createState() => _AutomationShellState();
}

class _AutomationShellState extends ConsumerState<AutomationShell> {
  @override
  void initState() {
    super.initState();
    // The Flutter inspector's banner lives on the app-wide messenger.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
    });
  }

  @override
  void didUpdateWidget(AutomationShell old) {
    super.didUpdateWidget(old);
    // Leaving the laboratory page ends the sequence.
    if (old.location == AppRoutes.automation &&
        widget.location != AppRoutes.automation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(siteSequenceProvider.notifier).stop();
      });
    }
  }

  void _contact() {
    if (widget.location == AppRoutes.automation) {
      ref.read(siteSequenceProvider.notifier).stop();
      ref.read(stageControllerProvider.notifier).open(StagePanel.contact);
    } else {
      context.go(AppRoutes.automationContact);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Read above the Automation theme: the Flutter studio's own paper, ink
    // and ember, for the page corner that shows it.
    final flutter = Theme.of(context).colorScheme;
    final ember = AppDecorations.of(context).accent;
    final glowing = ref.watch(
      siteSequenceProvider.select((s) => s.current == SiteNode.contact),
    );
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < AppBreakpoints.mobile;
    // Phones, with the race brought closer: the fixtures fold up out of
    // its way, and come back down on the way back to the bench.
    final seqActive = ref.watch(siteSequenceProvider.select((s) => s.active));
    final folded =
        widget.location == AppRoutes.automation &&
        width < phoneBenchWidth &&
        !seqActive &&
        ref.watch(stageControllerProvider.select((s) => s.raceFocused));
    final fold = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : ref.watch(siteSequenceProvider.select((s) => s.timings.panelMove));
    return Theme(
      data: AutomationTheme.of(
        Theme.of(context).brightness,
        compact: AppBreakpoints.isMobile(context),
      ),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: LabTokens.of(context).ground,
          body: Stack(
            children: [
              Column(
                children: [
                  TransitionRegion(
                    id: TransitionRegionId.header,
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      label: context.lab('Automation laboratory'),
                      child: FoldAway(
                        folded: folded,
                        duration: fold,
                        child: SizedBox(
                          height: AutomationShell.fixturesHeight,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.margin(width),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Align(
                                      alignment: AlignmentDirectional.topStart,
                                      // Large text on a small phone: the
                                      // plate shrinks, never clips.
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: MechanicalPiece(
                                          id: 'fixture:nameplate',
                                          kind: PieceKind.workbench,
                                          child: Nameplate(
                                            compact: compact,
                                            onPressed: () => context.go(
                                              AppRoutes.automation,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: MechanicalPiece(
                                    id: 'fixture:contact',
                                    kind: PieceKind.workbench,
                                    motion: PieceMotion.flutter,
                                    child: ContactTag(
                                      glowing: glowing,
                                      onPressed: _contact,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.s8),
                                const LanguageKey(),
                                const SizedBox(width: AppSpacing.s8),
                                const MechanicalPiece(
                                  id: 'fixture:lamp',
                                  kind: PieceKind.workbench,
                                  motion: PieceMotion.flutter,
                                  child: LampChain(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TransitionRegion(
                      id: TransitionRegionId.content,
                      child: widget.child,
                    ),
                  ),
                ],
              ),
              PositionedDirectional(
                start: 0,
                bottom: 0,
                child: MechanicalPiece(
                  id: 'fixture:page-corner',
                  kind: PieceKind.workbench,
                  motion: PieceMotion.curl,
                  child: PageCorner(
                    key: const Key('page-corner'),
                    paper: flutter.surface,
                    ink: flutter.onSurface,
                    ember: ember,
                    flap: LabTokens.of(context).ground,
                    shadow: LabTokens.of(context).shadow,
                    focus: LabTokens.of(context).brass,
                    label: '← Flutter',
                    semanticLabel: context.lab('Switch to Flutter Engineering'),
                    rest: 96,
                    peeled: 108,
                    // The sheet turns over from this corner.
                    onPressed: () => switchExperience(
                      context,
                      AppRoutes.home,
                      PageFlipEffect(
                        back: Color.lerp(
                          LabTokens.of(context).ground,
                          flutter.surface,
                          0.35,
                        )!,
                        shadow: LabTokens.of(context).shadow,
                        rtl: Directionality.of(context) == TextDirection.rtl,
                      ),
                    ),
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
