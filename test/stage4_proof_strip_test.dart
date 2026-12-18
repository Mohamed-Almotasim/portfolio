import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/content/portfolio_content.dart' as en;
import 'package:portfolio/core/content/portfolio_content_ar.dart' as ar;
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/features/landing/widgets/client_reviews.dart';

import 'helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  test(
    'Stage 4 defines 6 handoff guarantees, trust signals, and Ireland quote',
    () {
      expect(en.handoffGuarantees, hasLength(6));
      expect(ar.handoffGuarantees, hasLength(6));
      final joined = en.handoffGuarantees.join(' | ').toLowerCase();
      expect(joined, contains('clean architecture'));
      expect(joined, contains('conservative plugin'));
      expect(joined, contains('automated tests'));
      expect(joined, contains('documented code'));
      expect(joined, contains('full source ownership'));
      expect(joined, contains('5 client apps published'));

      expect(en.trustSignals, hasLength(3));
      expect(ar.trustSignals, hasLength(3));
      final trustText = en.trustSignals
          .map((e) => '${e.$1} ${e.$2}')
          .join(' | ');
      expect(trustText, contains('5.0'));
      expect(trustText, contains('9 reviews'));
      expect(trustText, contains('96%'));
      expect(trustText, contains('Dec 2026'));

      expect(
        en.testimonials.first.quote,
        contains(
          'Brilliant seller, app is perfectly as I described and the seller '
          'understood my idea.',
        ),
      );
      expect(en.testimonials.first.country, 'Ireland');
    },
  );

  for (final (size, scale) in const [
    (Size(1280, 900), 1.0),
    (Size(390, 844), 1.3),
  ]) {
    testWidgets(
      'Home ClientReviews renders handoff proof strip and trust signals cleanly at ${size.width.toInt()}px x$scale',
      (tester) async {
        final errors = await collectFlutterErrors(() async {
          await pumpApp(tester, size: size, textScale: scale);
          await tester.scrollUntilVisible(
            find.byType(ClientReviews),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await settle(tester);
        });
        expect(errors, isEmpty);
        final section = find.byType(ClientReviews);
        expect(
          find.descendant(of: section, matching: find.textContaining('5.0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: section, matching: find.textContaining('96%')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: section,
            matching: find.textContaining('Clean architecture'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: section,
            matching: find.textContaining('Full source ownership'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: section,
            matching: find.textContaining('Brilliant seller'),
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('Arabic RTL handoff proof strip renders cleanly at 390px', (
    tester,
  ) async {
    final errors = await collectFlutterErrors(() async {
      await pumpApp(tester, size: const Size(390, 844));
      ProviderScope.containerOf(
        tester.element(find.byType(ClientReviews)),
      ).read(localeProvider.notifier).set(const Locale('ar'));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.byType(ClientReviews),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
    });
    expect(errors, isEmpty);
    expect(find.textContaining('96%'), findsOneWidget);
    expect(find.textContaining('ملكية كاملة للكود المصدري'), findsOneWidget);
  });
}
