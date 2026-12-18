import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/routing/app_routes.dart';
import 'package:portfolio/core/theme/app_typography.dart';
import 'package:portfolio/features/automation/automation_lab_loader.dart';
import 'package:portfolio/features/automation/automation_shell.dart';

import 'helpers/pump_app.dart';

void main() {
  const expectedDescription =
      'Flutter developer building apps with automation wired in — order '
      'alerts, daily reports, follow-ups that happen on their own. Google Play '
      'Store Listing Certificate. Case studies: Dukkan, Attend, Recall.';

  group('Stage 1 — index.html splash, meta tags, and font preload audit', () {
    late String html;

    setUpAll(() {
      html = File('web/index.html').readAsStringSync();
    });

    test(
      'includes pure HTML/CSS branded loading screen removed on first frame',
      () {
        expect(html, contains('id="splash"'));
        expect(html, contains('Mohamed Almotasim Salih'));
        expect(html, contains('Flutter apps that run themselves'));
        expect(html, contains('class="progress"'));
        expect(html, contains("window.addEventListener('flutter-first-frame'"));
        expect(html, contains('prefers-reduced-motion: reduce'));
      },
    );

    test('meta, og, and twitter descriptions match exact copy', () {
      expect(
        html,
        contains('<meta name="description" content="$expectedDescription">'),
      );
      expect(
        html,
        contains(
          '<meta property="og:description" content="$expectedDescription">',
        ),
      );
      expect(
        html,
        contains(
          '<meta name="twitter:description" content="$expectedDescription">',
        ),
      );
    });

    test(
      'preloads only the 4 above-the-fold fonts (drops unused SemiBold)',
      () {
        expect(html, contains('ArchivoExpanded-SemiBold.ttf'));
        expect(html, contains('IBMPlexSans-Regular.ttf'));
        expect(html, contains('IBMPlexMono-Regular.ttf'));
        expect(html, contains('IBMPlexMono-Medium.ttf'));
        expect(
          html,
          isNot(contains('IBMPlexSans-SemiBold.ttf')),
          reason: 'IBMPlexSans-SemiBold is not used above the fold',
        );
      },
    );
  });

  testWidgets('above-fold and deferred font preloaders both succeed', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await preloadAboveFoldFonts();
      await preloadDeferredFonts();
    });
  });

  testWidgets('deferred Automation Lab loads on first fold tap', (
    tester,
  ) async {
    final router = await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('Switch to Automation Laboratory'));
    await settle(tester);
    expect(isAutomationLabLoaded, isTrue);
    expect(router.state.uri.path, AppRoutes.automation);
    expect(find.byType(AutomationShell), findsOneWidget);
  });
}
