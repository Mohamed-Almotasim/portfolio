import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portfolio/core/content/portfolio_content.dart';
import 'package:portfolio/core/routing/app_router.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/features/work/case_studies_provider.dart';
import 'package:portfolio/shared/utils/link_launcher.dart';
import 'package:portfolio/shared/widgets/app_footer.dart';

import 'helpers/pump_app.dart';

void main() {
  test('every nav destination is a registered route', () {
    final paths = createRouter().configuration.routes
        .whereType<ShellRoute>()
        .expand((s) => s.routes)
        .whereType<GoRoute>()
        .map((r) => r.path)
        .toSet();
    for (final d in navDestinations) {
      expect(paths, contains(d.path), reason: d.label);
    }
  });

  test('shortBio is plain text (no emphasis markers)', () {
    expect(profile.shortBio, isNot(contains('*')));
  });

  test('contactLinks ends with a mailto for the profile email', () {
    expect(profile.contactLinks.last.url, 'mailto:${profile.email}');
  });

  test('owner social links and published project repositories are exact', () {
    final socials = {for (final link in profile.socials) link.label: link.url};
    expect(socials['GitHub'], 'https://github.com/Mohamed-Almotasim');
    expect(
      socials['LinkedIn'],
      'https://www.linkedin.com/in/mohamed-almotasim-salih-3a712b28a/',
    );
    expect(socials['Fiverr'], 'https://www.fiverr.com/mohamedalmotasi');
    expect(profile.email, 'moalmotasim98@gmail.com');
    expect(profile.resumeUrl, 'CV.pdf');
    expect(fiverrProfileUrl, 'https://www.fiverr.com/mohamedalmotasi');
    expect(
      caseStudies.singleWhere((s) => s.slug == 'dukkan').realLinks.single.url,
      'https://github.com/Mohamed-Almotasim/dukkan',
    );
    expect(
      caseStudies.singleWhere((s) => s.slug == 'recall').realLinks.single.url,
      'https://github.com/Mohamed-Almotasim/recall',
    );
    expect(
      caseStudies.singleWhere((s) => s.slug == 'attend').realLinks.single.url,
      'https://github.com/Mohamed-Almotasim/attend',
    );
  });

  testWidgets('every footer social link launches its specified destination', (
    tester,
  ) async {
    final launched = <Uri>[];
    await pumpApp(
      tester,
      size: const Size(948, 900),
      overrides: [
        linkLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return true;
        }),
      ],
    );
    final footer = find.byType(AppFooter);
    expect(
      find.descendant(of: footer, matching: find.text('Automation Lab')),
      findsNothing,
    );
    const destinations = {
      'GitHub': 'https://github.com/Mohamed-Almotasim',
      'LinkedIn':
          'https://www.linkedin.com/in/mohamed-almotasim-salih-3a712b28a/',
      'Fiverr': 'https://www.fiverr.com/mohamedalmotasi',
      'Email': 'mailto:moalmotasim98@gmail.com',
    };
    for (final MapEntry(key: label, value: destination)
        in destinations.entries) {
      final link = find.descendant(
        of: footer,
        matching: find.widgetWithText(TextButton, label),
      );
      await tester.ensureVisible(link);
      await settle(tester);
      await tester.tap(link);
      await settle(tester);
      expect(launched.last, Uri.parse(destination), reason: label);
    }
  });

  testWidgets(
    'contact Download CV button launches relative CV.pdf in EN and AR',
    (tester) async {
      final launched = <Uri>[];
      await pumpApp(
        tester,
        path: AppRoutes.contact,
        size: const Size(1280, 1800),
        overrides: [
          linkLauncherProvider.overrideWithValue((uri) async {
            launched.add(uri);
            return true;
          }),
        ],
      );
      final button = find.widgetWithText(OutlinedButton, 'Download CV');
      expect(button, findsOneWidget);
      await tester.tap(button);
      await settle(tester);
      expect(launched.single, Uri.parse('CV.pdf'));

      ProviderScope.containerOf(
        tester.element(button),
      ).read(localeProvider.notifier).set(const Locale('ar'));
      await settle(tester);
      final arButton = find.widgetWithText(
        OutlinedButton,
        'تحميل السيرة الذاتية',
      );
      expect(arButton, findsOneWidget);
      await tester.tap(arButton);
      await settle(tester);
      expect(launched.last, Uri.parse('CV.pdf'));
    },
  );

  test('featured provider returns only featured case studies', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final featured = container.read(featuredCaseStudiesProvider);
    expect(featured, isNotEmpty);
    expect(featured.every((c) => c.featured), isTrue);
  });

  test('page titles name the page and the owner', () {
    expect(
      pageTitle(AppRoutes.home, profile, caseStudies),
      '${profile.name} — ${profile.title}',
    );
    expect(
      pageTitle(AppRoutes.contact, profile, caseStudies),
      'Contact — ${profile.name}',
    );
    expect(
      pageTitle('/nope', profile, caseStudies),
      'Not found — ${profile.name}',
    );
    expect(
      pageTitle(
        AppRoutes.caseStudy(caseStudies.first.slug),
        profile,
        caseStudies,
      ),
      '${caseStudies.first.title} — ${profile.name}',
    );
    expect(
      pageTitle(AppRoutes.caseStudy('nope'), profile, caseStudies),
      'Not found — ${profile.name}',
    );
  });
}
