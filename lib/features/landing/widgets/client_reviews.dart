import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/core/content/portfolio_content.dart' as content;
import 'package:portfolio/core/content/portfolio_content_ar.dart' as ar;
import 'package:portfolio/core/content/testimonial.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/l10n/app_localizations.dart';
import 'package:portfolio/shared/layout/inspectable.dart';
import 'package:portfolio/shared/utils/link_launcher.dart';
import 'package:portfolio/shared/widgets/app_section.dart';

final testimonialsProvider = Provider<List<Testimonial>>(
  (ref) => content.testimonials,
);
final handoffGuaranteesProvider = Provider<List<String>>(
  (ref) => ref.watch(isArabicProvider)
      ? ar.handoffGuarantees
      : content.handoffGuarantees,
);
final trustSignalsProvider = Provider<List<(String, String)>>(
  (ref) => ref.watch(isArabicProvider) ? ar.trustSignals : content.trustSignals,
);

/// Handoff & maintainability proof strip paired with ruled client reviews:
/// two quote columns from tablet up, one on phones.
class ClientReviews extends ConsumerWidget {
  const ClientReviews({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(testimonialsProvider);
    if (reviews.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _HandoffProofStrip(),
        const SizedBox(height: AppSpacing.s32),
        LayoutBuilder(
          builder: (context, c) {
            final columns = c.maxWidth >= 720 ? 2 : 1;
            const gap = AppSpacing.s48;
            final itemWidth = (c.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: AppSpacing.s32,
              children: [
                for (final (i, r) in reviews.indexed)
                  SizedBox(
                    width: itemWidth,
                    child: _Review(review: r, index: i),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Compact ruled spec-sheet strip: verified trust signals and six handoff
/// guarantees in mono.
class _HandoffProofStrip extends ConsumerWidget {
  const _HandoffProofStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guarantees = ref.watch(handoffGuaranteesProvider);
    final signals = ref.watch(trustSignalsProvider);
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    final l10n = AppLocalizations.of(context);

    return Inspectable(
      label: 'HandoffProofStrip',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
        decoration: BoxDecoration(
          border: Border.symmetric(
            horizontal: BorderSide(color: deco.ruleStrong),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.s32,
              runSpacing: AppSpacing.s16,
              children: [
                for (final (label, value) in signals)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: text.labelSmall?.copyWith(color: deco.inkMute),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(value, style: text.labelLarge),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: AppSpacing.s12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: deco.rule)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.handoffProofTitle,
                    style: text.labelSmall?.copyWith(color: deco.inkMute),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Wrap(
                    spacing: AppSpacing.s24,
                    runSpacing: AppSpacing.s8,
                    children: [
                      for (final item in guarantees)
                        Text('· $item', style: text.labelMedium),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({required this.review, required this.index});

  final Testimonial review;
  final int index;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final deco = AppDecorations.of(context);
    final mute = text.labelSmall?.copyWith(color: deco.inkMute);

    return Inspectable(
      label: 'Review',
      child: Container(
        padding: const EdgeInsets.only(top: AppSpacing.s16),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: deco.ruleStrong)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${(index + 1).toString().padLeft(2, '0')} · '
              '${AppLocalizations.of(context).reviewLabel(review.source)}',
              style: mute,
            ),
            const SizedBox(height: AppSpacing.s12),
            // Quotes stay in English: laid out left-to-right, on the reading side.
            Text(
              '“${review.quote}”',
              style: text.titleMedium,
              textDirection: TextDirection.ltr,
              textAlign: Directionality.of(context) == TextDirection.rtl
                  ? TextAlign.right
                  : TextAlign.left,
            ),
            const SizedBox(height: AppSpacing.s12),
            Text(
              '${review.author} · ${review.country}',
              style: text.labelMedium?.copyWith(color: deco.accentText),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section action: opens the full review list on Fiverr.
class FiverrReviewsLink extends ConsumerWidget {
  const FiverrReviewsLink({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ArrowLink(
    label: AppLocalizations.of(context).allReviewsFiverr,
    onPressed: () =>
        openLink(context, ref, Uri.parse(content.fiverrProfileUrl)),
  );
}
