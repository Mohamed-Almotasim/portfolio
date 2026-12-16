import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/profile_provider.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/core/theme/app_typography.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/shared/layout/transition_region.dart';
import 'package:portfolio/shared/utils/link_launcher.dart';

/// Scroll, max width and margins for an Automation page, then the footer.
/// The lab strip lives in AutomationShell, above the page, not over it.
class AutomationPageFrame extends StatefulWidget {
  const AutomationPageFrame({
    super.key,
    required this.child,
    this.top = AppSpacing.s48,
  });

  final Widget child;

  /// Space above the content, under the lab strip.
  final double top;

  @override
  State<AutomationPageFrame> createState() => _AutomationPageFrameState();
}

class _AutomationPageFrameState extends State<AutomationPageFrame> {
  final _scrollController = ScrollController();
  // Selectable text without an invisible tab stop (as AppPage).
  final _selectionFocus = FocusNode(skipTraversal: true);
  GoRouter? _router;
  String? _location;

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

  void _updateLocation(String location) {
    if (_location == location) return;
    _location = location;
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
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _scrollController.dispose();
    _selectionFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      controller: _scrollController,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.margin(width),
              widget.top,
              AppSpacing.margin(width),
              // Room for the support dock floating over the bottom end.
              AppSpacing.s96,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectionArea(focusNode: _selectionFocus, child: widget.child),
                const SizedBox(height: AppSpacing.s64),
                const TransitionRegion(
                  id: TransitionRegionId.footer,
                  child: AutomationFooter(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The close: the experience name, real contact links from the profile, the
/// way back to the Flutter site, and the colophon.
class AutomationFooter extends ConsumerWidget {
  const AutomationFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    return Semantics(
      container: true,
      label: context.lab('Footer'),
      child: Container(
        padding: const EdgeInsets.only(top: AppSpacing.s24),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: deco.rule)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(profile.name, style: text.headlineMedium),
            const SizedBox(height: AppSpacing.s4),
            Text(
              context.lab('Automation Engineering'),
              style: text.labelMedium?.copyWith(color: deco.inkMute),
            ),
            const SizedBox(height: AppSpacing.s16),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final l in profile.contactLinks)
                  TextButton(
                    onPressed: () => openLink(context, ref, Uri.parse(l.url)),
                    child: Text(context.lab(l.label)),
                  ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: Text(context.lab('Flutter Engineering')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              '© 2026 ${profile.name}',
              style: text.labelMedium?.copyWith(color: deco.inkMute),
            ),
          ],
        ),
      ),
    );
  }
}

/// A heading for a page or section, marked as a heading for screen readers.
class AutomationHeading extends StatelessWidget {
  const AutomationHeading(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      context.lab(text),
      style: style ?? Theme.of(context).textTheme.headlineLarge,
    ),
  );
}

/// The two ways to get in touch: email (mailto, primary) and the site's
/// project form on `/contact`. Both use the real profile data.
class AutomationContactActions extends ConsumerWidget {
  const AutomationContactActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(profileProvider).email;
    return Wrap(
      spacing: AppSpacing.s12,
      runSpacing: AppSpacing.s12,
      children: [
        FilledButton(
          onPressed: () => openLink(
            context,
            ref,
            Uri.parse(
              'mailto:$email?subject=${Uri.encodeComponent(context.lab('Automation enquiry'))}',
            ),
          ),
          child: Text(context.lab('Email about a workflow')),
        ),
        OutlinedButton(
          onPressed: () => context.go(AppRoutes.contact),
          child: Text(context.lab('Open the project form')),
        ),
      ],
    );
  }
}

/// `/automation/contact`.
class AutomationContactPage extends StatelessWidget {
  const AutomationContactPage({super.key});

  static const _include = [
    'The process, in a few sentences',
    'The tools and systems it touches',
    'How often it runs and who is involved today',
    'What must never happen without a person checking',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    return AutomationPageFrame(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AutomationHeading('Start with one process'),
            const SizedBox(height: AppSpacing.s16),
            Text(
              context.lab(
                'Describe a task your team repeats. I will map it as a '
                'workflow and tell you plainly whether automating it is '
                'worth doing.',
              ),
              style: AppTypography.lead(context),
            ),
            const SizedBox(height: AppSpacing.s32),
            Text(
              context.lab('Useful to include'),
              style: text.labelMedium?.copyWith(color: deco.inkMute),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final line in _include)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: deco.rule)),
                ),
                child: Text(context.lab(line), style: text.bodyLarge),
              ),
            const SizedBox(height: AppSpacing.s32),
            const AutomationContactActions(),
          ],
        ),
      ),
    );
  }
}

class AutomationNotFoundPage extends StatelessWidget {
  const AutomationNotFoundPage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => AutomationPageFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AutomationHeading('404'),
        const SizedBox(height: AppSpacing.s12),
        Text(
          context.lab('No automation page at $path'),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.s24),
        FilledButton(
          onPressed: () => context.go(AppRoutes.automation),
          child: Text(context.lab('Back to Automation')),
        ),
      ],
    ),
  );
}
