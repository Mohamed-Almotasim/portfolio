import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/content/portfolio_content.dart' as en;
import 'package:portfolio/core/content/portfolio_content_ar.dart' as ar;
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/locale_provider.dart';

import 'helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  test(
    'Stage 3: Dukkan, Attend, Recall have all 4 beats and no excluded apps',
    () {
      final slugs = en.caseStudies.map((c) => c.slug).toSet();
      expect(slugs, {'dukkan', 'recall', 'attend'});
      expect(en.caseStudies.length, 3);
      expect(ar.caseStudies.length, 3);

      for (final list in [en.caseStudies, ar.caseStudies]) {
        for (final study in list) {
          expect(study.problem, isNotEmpty, reason: '${study.slug} problem');
          expect(
            study.constraint,
            isNotEmpty,
            reason: '${study.slug} constraint',
          );
          expect(study.solution, isNotEmpty, reason: '${study.slug} solution');
          expect(study.result, isNotEmpty, reason: '${study.slug} result');
        }
      }

      final dukkan = en.caseStudies.singleWhere((c) => c.slug == 'dukkan');
      expect(dukkan.solution, contains('Sembast'));
      expect(dukkan.solution.toLowerCase(), contains('audit'));

      final attend = en.caseStudies.singleWhere((c) => c.slug == 'attend');
      expect(attend.solution, contains('30 m'));
      expect(attend.solution, contains('20 m'));

      final recall = en.caseStudies.singleWhere((c) => c.slug == 'recall');
      expect(recall.solution, contains('SM-2'));
      expect(recall.solution, contains('Clock'));
    },
  );

  for (final slug in ['dukkan', 'attend', 'recall']) {
    testWidgets(
      '/work/$slug shows Problem, Constraint, Solution, Result cleanly at 1280px and 390px',
      (tester) async {
        for (final size in const [Size(1280, 2400), Size(390, 2400)]) {
          final errors = await collectFlutterErrors(() async {
            await pumpApp(tester, path: AppRoutes.caseStudy(slug), size: size);
          });
          expect(errors, isEmpty, reason: '$slug at ${size.width}');
          for (final heading in [
            'Problem',
            'Constraint',
            'Solution',
            'Result',
          ]) {
            expect(
              find.text(heading),
              findsOneWidget,
              reason: '$slug heading $heading',
            );
          }
        }
      },
    );
  }

  testWidgets('/work/dukkan renders Arabic 4-beat headings without overflow', (
    tester,
  ) async {
    final errors = await collectFlutterErrors(() async {
      await pumpApp(
        tester,
        path: AppRoutes.caseStudy('dukkan'),
        size: const Size(390, 2400),
      );
      ProviderScope.containerOf(
        tester.element(find.text('Dukkan').first),
      ).read(localeProvider.notifier).set(const Locale('ar'));
      await settle(tester);
    });
    expect(errors, isEmpty);
    for (final heading in ['المشكلة', 'القيد', 'الحل', 'النتيجة']) {
      expect(find.text(heading), findsOneWidget);
    }
  });
}
