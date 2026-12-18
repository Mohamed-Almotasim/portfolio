import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/content/portfolio_content.dart' as en;
import 'package:portfolio/core/content/portfolio_content_ar.dart' as ar;
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/features/landing/widgets/home_sections.dart';

import 'helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  test(
    'Stage 2 content defines 3 process steps, pricing anchors, and 1-day reply',
    () {
      expect(en.processSteps, hasLength(3));
      expect(ar.processSteps, hasLength(3));
      expect(en.processSteps[0].description.toLowerCase(), contains('scope'));
      expect(
        en.processSteps[1].description.toLowerCase(),
        contains('48 hours'),
      );
      expect(
        en.processSteps[2].description.toLowerCase(),
        contains('handover'),
      );
      expect(
        en.profile.responseTime?.toLowerCase(),
        contains('one business day'),
      );
      expect(ar.profile.responseTime, contains('يوم عمل'));

      final prices = {for (final (k, v) in en.pricingAnchors) k: v};
      expect(prices.values.join(' '), contains(r'$100'));
      expect(prices.values.join(' '), contains(r'$150'));
      expect(prices.values.join(' '), contains(r'+$150'));
      expect(ar.pricingAnchors, hasLength(3));
    },
  );

  for (final (size, scale) in const [
    (Size(1280, 900), 1.0),
    (Size(390, 844), 1.3),
  ]) {
    testWidgets(
      'Home How I Work block shows steps, pricing, hosting note, and reply time without overflow at ${size.width.toInt()}px x$scale',
      (tester) async {
        final errors = await collectFlutterErrors(() async {
          await pumpApp(tester, size: size, textScale: scale);
          await tester.scrollUntilVisible(
            find.byType(ProcessLine),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await settle(tester);
        });
        expect(errors, isEmpty);
        final block = find.byType(ProcessLine);
        expect(
          find.descendant(of: block, matching: find.textContaining(r'$100')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: block,
            matching: find.textContaining(r'From $150'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: block, matching: find.textContaining(r'+$150')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: block,
            matching: find.textContaining('Hosting not included'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: block,
            matching: find.textContaining('one business day'),
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'Arabic RTL How I Work renders pricing and hosting note cleanly',
    (tester) async {
      final errors = await collectFlutterErrors(() async {
        await pumpApp(tester, size: const Size(390, 844));
        ProviderScope.containerOf(
          tester.element(find.byType(ProcessLine)),
        ).read(localeProvider.notifier).set(const Locale('ar'));
        await settle(tester);
        await tester.scrollUntilVisible(
          find.byType(ProcessLine),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
      });
      expect(errors, isEmpty);
      final block = find.byType(ProcessLine);
      expect(
        find.descendant(
          of: block,
          matching: find.textContaining('الاستضافة غير مشمولة'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Contact page stays aligned on pricing anchors and reply time', (
    tester,
  ) async {
    await pumpApp(
      tester,
      path: AppRoutes.contact,
      size: const Size(1280, 1800),
    );
    expect(find.textContaining(r'$100'), findsWidgets);
    expect(find.textContaining(r'+$150'), findsWidgets);
    expect(find.textContaining('one business day'), findsOneWidget);
  });
}
