import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/developer_mode_provider.dart';
import 'package:portfolio/core/state/theme_mode_provider.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/l10n/app_localizations.dart';
import 'package:portfolio/shared/layout/app_page.dart';
import 'package:portfolio/shared/layout/inspectable.dart';
import 'package:portfolio/shared/layout/inspector_panel.dart';
import 'package:portfolio/shared/layout/locale_transition_host.dart';
import 'package:portfolio/shared/layout/transition_region.dart';
import 'package:portfolio/shared/widgets/app_navbar.dart';
import 'package:portfolio/shared/widgets/brand_logo.dart';
import 'package:portfolio/shared/widgets/language_toggle.dart';

/// Built once by the router's ShellRoute: navbar and drawer persist while
/// [child] (the current page) changes underneath.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
    this.portal,
  });

  final String location;
  final Widget child;

  /// The way into the other experience, pinned to the bottom left corner
  /// of the screen (the router passes the Automation page corner).
  final Widget? portal;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _scrolled = false;
  // The selected box while the inspector panel is open.
  RenderInspectable? _selected;

  @override
  void initState() {
    super.initState();
    RenderInspectable.selection.addListener(_onSelection);
  }

  @override
  void dispose() {
    RenderInspectable.selection.removeListener(_onSelection);
    super.dispose();
  }

  // The panel opens beside the page (see build), then the page scrolls so
  // the selection is still in view. Only when the box changes: the same
  // notification also fires on every layout of the selected box.
  void _onSelection() {
    final box = RenderInspectable.selection.box;
    if (identical(box, _selected)) return;
    setState(() => _selected = box);
    if (box == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !box.attached || !identical(box, _selected)) return;
      box.showOnScreen(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new page always starts at the top.
    if (oldWidget.location != widget.location) _scrolled = false;
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      final scrolled = n.metrics.pixels > 4;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    }
    return false;
  }

  bool _devBannerShown = false;

  /// Explains developer mode the first time it's switched on.
  void _maybeShowDevBanner(bool enabled) {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    if (!enabled) {
      messenger.hideCurrentMaterialBanner();
      return;
    }
    if (_devBannerShown) return;
    _devBannerShown = true;
    messenger.showMaterialBanner(
      MaterialBanner(
        leading: const Icon(Icons.code),
        content: Text(l10n.inspectorBanner),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              context.go(AppRoutes.aboutBuilt);
            },
            child: Text(l10n.howSiteBuilt),
          ),
          TextButton(
            onPressed: messenger.hideCurrentMaterialBanner,
            child: Text(l10n.gotIt),
          ),
        ],
      ),
    );
  }

  /// The page, narrowed (and told so) while the inspector panel is open.
  /// The wrappers are always there, so opening the panel never remounts it.
  Widget _pageBeside(BuildContext context) {
    final mq = MediaQuery.of(context);
    final inset = _selected == null ? EdgeInsets.zero : inspectorInset(mq.size);
    return Padding(
      padding: inset,
      child: MediaQuery(
        data: mq.copyWith(
          size: Size(
            mq.size.width - inset.horizontal,
            mq.size.height - inset.vertical,
          ),
        ),
        child: widget.child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(developerModeProvider, (_, enabled) {
      _maybeShowDevBanner(enabled);
    });
    final inspecting = ref.watch(developerModeProvider);
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppBreakpoints.isDesktop(context)
          ? null
          : _AppDrawer(location: widget.location),
      // The navbar is painted last (on top), but keyboard focus and screen
      // readers should reach it first, so both orders are set explicitly.
      body: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        // Invisible starting point: the first Tab goes to the first item in
        // the order above (the navbar). Routes don't take focus on push.
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          child: Stack(
            children: [
              Positioned.fill(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(2),
                  child: Semantics(
                    sortKey: const OrdinalSortKey(2),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScroll,
                      child: TransitionRegion(
                        id: TransitionRegionId.content,
                        child: _pageBeside(context),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: Semantics(
                    sortKey: const OrdinalSortKey(1),
                    container: true,
                    explicitChildNodes: true,
                    child: TransitionRegion(
                      id: TransitionRegionId.header,
                      child: AppNavbar(
                        location: widget.location,
                        scrolled: _scrolled,
                        onMenuPressed: () =>
                            _scaffoldKey.currentState?.openDrawer(),
                      ),
                    ),
                  ),
                ),
              ),
              // The page corner into Automation (bottom right holds
              // scroll-to-top), above the page.
              if (widget.portal case final portal?)
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: FocusTraversalOrder(
                    order: const NumericFocusOrder(3),
                    child: portal,
                  ),
                ),
              // Last child, so adding it never remounts the page.
              if (inspecting) const Positioned.fill(child: InspectorLayer()),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppDrawer extends ConsumerWidget {
  const _AppDrawer({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = navDestinations.indexWhere((d) => d.path == location);
    final brightness = Theme.of(context).brightness;
    final l10n = AppLocalizations.of(context);
    return NavigationDrawer(
      selectedIndex: index < 0 ? null : index,
      onDestinationSelected: (i) {
        Navigator.pop(context);
        AppPage.scrollToTop();
        context.go(navDestinations[i].path);
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Semantics(
            button: true,
            label: l10n.home,
            excludeSemantics: true,
            child: InkWell(
              onTap: () {
                Navigator.pop(context);
                AppPage.scrollToTop();
                context.go(AppRoutes.home);
              },
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: BrandLogo(),
              ),
            ),
          ),
        ),
        for (final d in navDestinations)
          NavigationDrawerDestination(
            icon: Icon(d.icon),
            label: Text(d.localizedLabel(l10n)),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 28, vertical: 8),
          child: Divider(),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          secondary: const Icon(Icons.dark_mode_outlined),
          title: Text(l10n.darkTheme),
          value: brightness == Brightness.dark,
          onChanged: (_) =>
              ref.read(themeModeProvider.notifier).toggle(brightness),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          secondary: const Icon(Icons.code),
          title: Text(l10n.inspect),
          value: ref.watch(developerModeProvider),
          onChanged: (v) => ref.read(developerModeProvider.notifier).set(v),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.translate),
          title: languageLabel(context),
          onTap: () {
            LocaleTransitionHost.of(context).switchLocale(otherLocale(context));
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
