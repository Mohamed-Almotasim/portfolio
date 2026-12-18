import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_lab_loader.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/bench_fixtures.dart';
import 'package:portfolio/shared/layout/page_turn_effects.dart';
import 'package:portfolio/shared/layout/snapshot_transition.dart';

/// Switches experience to [path] under [effect]: a picture of this one
/// covers the screen, the router goes to [path] underneath (one history
/// entry, as any link), and [effect] takes the picture away. Reduced
/// motion gets the host's short crossfade. Ignored while a transition runs.
void switchExperience(
  BuildContext context,
  String path,
  SnapshotEffect effect,
) {
  final router = GoRouter.of(context);
  SnapshotTransitionHost.of(
    context,
  ).run(effect: effect, change: () => router.go(path));
}

/// The Flutter page's way into the laboratory (docs/DESIGN.md §12.7): its
/// bottom left corner is dog-eared, showing the bench's plywood underneath.
/// Pressing it rolls the page away ([PageRollEffect]). Always bottom left:
/// bottom right holds scroll-to-top, in either language.
class AutomationPortal extends StatelessWidget {
  const AutomationPortal({super.key});

  static const cornerRest = 36.0;
  static const cornerPeeled = 40.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lab = dark ? LabTokens.dark : LabTokens.light;
    final back = Color.lerp(scheme.surface, lab.ply, 0.35)!;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final label = isRtl
        ? '${context.lab('Automation Lab')} ←'
        : '${context.lab('Automation Lab')} →';
    return PageCorner(
      paper: lab.ply,
      ink: dark ? lab.roadMark : BenchColors.ink,
      ember: lab.brass,
      flap: scheme.surface,
      shadow: lab.shadow,
      focus: AppDecorations.of(context).accent,
      label: label,
      semanticLabel: context.lab('Switch to Automation Laboratory'),
      rest: cornerRest,
      peeled: cornerPeeled,
      restOpacity: 0.72,
      compactTab: true,
      rtl: false,
      onPressed: () {
        final effect = PageRollEffect(back: back, shadow: lab.shadow);
        if (isAutomationLabLoaded) {
          switchExperience(context, AppRoutes.automation, effect);
          return;
        }
        loadAutomationLab().then((_) {
          if (context.mounted) {
            switchExperience(context, AppRoutes.automation, effect);
          }
        });
      },
    );
  }
}
