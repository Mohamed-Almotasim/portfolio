import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/shared/layout/transition_region.dart';
import 'package:portfolio/shared/widgets/app_footer.dart';
import 'package:portfolio/shared/widgets/app_navbar.dart';
import 'package:portfolio/shared/widgets/scroll_to_top_button.dart';

/// Page content wrapper: own scroll view (so every page opens at the top),
/// max width, padding, optional title, footer and a back-to-top button.
/// The navbar and drawer live in AppShell.
class AppPage extends StatefulWidget {
  const AppPage({super.key, required this.child, this.title});

  final Widget child;
  final String? title;

  /// Incremented by nav/logo taps so clicking the current route or section
  /// also scrolls back to the top.
  static final scrollToTopSignal = ValueNotifier<int>(0);

  static void scrollToTop() => scrollToTopSignal.value++;

  @override
  State<AppPage> createState() => _AppPageState();
}

class _AppPageState extends State<AppPage> {
  final _scrollController = ScrollController();
  // Text stays selectable with mouse and touch, but the selection area is
  // not a keyboard tab stop (it would be an invisible, useless one).
  final _selectionFocus = FocusNode(skipTraversal: true);
  GoRouter? _router;
  String? _location;

  @override
  void initState() {
    super.initState();
    AppPage.scrollToTopSignal.addListener(_onScrollToTopSignal);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.of(context);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router;
      router.routerDelegate.addListener(_onRouteChanged);
    }
    _updateLocation(router.routerDelegate.currentConfiguration.uri.toString());
  }

  void _onRouteChanged() {
    final location = _router?.routerDelegate.currentConfiguration.uri
        .toString();
    if (location != null) _updateLocation(location);
  }

  void _onScrollToTopSignal() => _resetScroll();

  void _updateLocation(String location) {
    if (_location == location) return;
    _location = location;
    final uri = Uri.tryParse(location);
    if (uri?.queryParameters['section'] == 'built') return;
    _resetScroll();
  }

  void _resetScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _scrollController.hasClients &&
          _scrollController.position.pixels != 0) {
        _scrollController.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    AppPage.scrollToTopSignal.removeListener(_onScrollToTopSignal);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _scrollController.dispose();
    _selectionFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scrollController,
          // Content starts below the overlaid navbar and scrolls under it.
          padding: const EdgeInsets.only(top: AppNavbar.height),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.margin(MediaQuery.sizeOf(context).width),
                  AppSpacing.s24,
                  AppSpacing.margin(MediaQuery.sizeOf(context).width),
                  AppSpacing.s64,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectionArea(
                      focusNode: _selectionFocus,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.title != null) ...[
                            Text(
                              widget.title!,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: AppSpacing.s24),
                          ],
                          widget.child,
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s64),
                    const TransitionRegion(
                      id: TransitionRegionId.footer,
                      child: AppFooter(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ScrollToTopButton(scrollController: _scrollController),
      ],
    );
  }
}
