import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/developer_mode_provider.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/l10n/app_localizations.dart';
import 'package:portfolio/shared/layout/app_page.dart';
import 'package:portfolio/shared/layout/inspectable.dart';
import 'package:portfolio/shared/widgets/brand_logo.dart';
import 'package:portfolio/shared/widgets/language_toggle.dart';
import 'package:portfolio/shared/widgets/theme_toggle_button.dart';

/// The title block: a plain paper strip with a full-ink bottom rule, mono
/// links, three small keys and one strong action. Collapses to a drawer below
/// the tablet breakpoint. No blur, no glass (docs/DESIGN.md §8).
class AppNavbar extends StatelessWidget {
  const AppNavbar({
    super.key,
    required this.location,
    this.scrolled = false,
    this.onMenuPressed,
  });

  static const double height = 64;

  final String location;

  /// Kept for AppShell; the bar looks the same at every scroll position.
  final bool scrolled;
  final VoidCallback? onMenuPressed;

  @override
  Widget build(BuildContext context) {
    final deco = AppDecorations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppBreakpoints.tablet;
    final isCompact = width < AppBreakpoints.mobile;
    final margin = AppSpacing.margin(width);
    final l10n = AppLocalizations.of(context);

    return Inspectable(
      label: 'AppNavbar',
      note:
          'The title block: a plain strip with one strong bottom rule. It '
          'overlays every page, which pads itself by AppNavbar.height.',
      source: 'lib/shared/widgets/app_navbar.dart:43',
      tokens: const [
        'AppNavbar.height',
        'AppSpacing.margin',
        'AppDecorations.ruleStrong',
        'labelMedium',
      ],
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(bottom: BorderSide(color: deco.ruleStrong)),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth + margin * 2,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: margin),
              child: Row(
                children: [
                  // Not flexible: the name must never be ellipsized. Compact
                  // drops the name instead; the overflow sweep guards the rest.
                  Flexible(
                    flex: 0,
                    child: Semantics(
                      button: true,
                      label: l10n.home,
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: () {
                          AppPage.scrollToTop();
                          context.go(AppRoutes.home);
                        },
                        // 48px hit area even when only the monogram shows.
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: 1,
                            heightFactor: 1,
                            child: BrandLogo(showName: !isCompact),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (isDesktop) ...[
                    const SizedBox(width: AppSpacing.s24),
                    Expanded(
                      // scaleDown only matters at 1024–1100.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Row(
                          children: [
                            for (final d in navDestinations)
                              _NavLink(
                                label: d.localizedLabel(l10n),
                                isActive: location == d.path,
                                onPressed: () {
                                  AppPage.scrollToTop();
                                  context.go(d.path);
                                },
                              ),
                            const SizedBox(width: AppSpacing.s16),
                            // Three small keys: language, theme, Inspect.
                            const LanguageToggle(),
                            const ThemeToggleButton(),
                            const InspectToggle(),
                            const SizedBox(width: AppSpacing.s16),
                            _HireButton(label: l10n.startProject),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    const Spacer(),
                    // Tablets: theme here; language and Inspect live in the
                    // drawer. Phones: all three in the drawer.
                    if (!isCompact) ...[
                      const ThemeToggleButton(),
                      const SizedBox(width: AppSpacing.s8),
                    ],
                    _HireButton(label: l10n.hireMe, compact: true),
                    const SizedBox(width: AppSpacing.s4),
                    IconButton(
                      tooltip: l10n.openMenu,
                      icon: const Icon(Icons.menu),
                      onPressed: onMenuPressed,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one strong action in the bar: start a project.
class _HireButton extends StatelessWidget {
  const _HireButton({required this.label, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: () {
      AppPage.scrollToTop();
      context.go(AppRoutes.contact);
    },
    style: FilledButton.styleFrom(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.s16 : AppSpacing.s24,
      ),
      minimumSize: const Size(48, 48),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, maxLines: 1),
        if (!compact) ...[
          const SizedBox(width: AppSpacing.s8),
          const Icon(Icons.arrow_forward, size: 18),
        ],
      ],
    ),
  );
}

/// Turns Inspector mode (developer mode) on and off: a magnifier key that
/// stays filled while Inspector mode is on.
class InspectToggle extends ConsumerWidget {
  const InspectToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(developerModeProvider);
    final deco = AppDecorations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      toggled: on,
      label: l10n.inspect,
      child: IconButton(
        tooltip: on ? l10n.inspectTooltipOn : l10n.inspectTooltipOff,
        isSelected: on,
        onPressed: () => ref.read(developerModeProvider.notifier).toggle(),
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurface,
          backgroundColor: on ? deco.accent.withValues(alpha: 0.16) : null,
        ),
        icon: const Icon(Icons.search),
        selectedIcon: Icon(Icons.search, color: deco.accentText),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  const _NavLink({
    required this.label,
    required this.isActive,
    required this.onPressed,
  });

  final String label;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final deco = AppDecorations.of(context);
    final text = Theme.of(context).textTheme;
    final active = widget.isActive;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: TextButton(
        onPressed: widget.onPressed,
        style: TextButton.styleFrom(
          foregroundColor: active ? deco.accentText : scheme.onSurface,
          textStyle: text.labelMedium,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        // Underline the width of the label: 2px accent active, 1px ink hover.
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.snap),
          curve: AppMotion.curve,
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color: active
                    ? deco.accent
                    : _hovered
                    ? scheme.onSurface
                    : deco.accent.withValues(alpha: 0),
              ),
            ),
          ),
          child: Text(widget.label),
        ),
      ),
    );
  }
}
