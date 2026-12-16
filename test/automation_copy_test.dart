import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/core/state/locale_provider.dart';
import 'package:portfolio/features/automation/automation_copy.dart';

import 'helpers/pump_app.dart';

class _Arabic extends LocaleNotifier {
  @override
  Locale build() => const Locale('ar');
}

/// Latin words allowed on the Arabic bench: the car letters' plate,
/// the monogram, the language key (its own name) and brand names.
final _allowed = RegExp(
  r'^(MA|EN|Flutter|API|English|GitHub|LinkedIn|Fiverr)$',
);

/// Every piece of text a visitor can see or hear on screen now.
Iterable<String> _shown(WidgetTester tester) sync* {
  for (final t in tester.widgetList<Text>(find.byType(Text))) {
    yield t.data ?? t.textSpan?.toPlainText() ?? '';
  }
  for (final s in tester.widgetList<Semantics>(find.byType(Semantics))) {
    if (s.properties.label case final l?) yield l;
  }
  for (final t in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
    if (t.message case final m?) yield m;
  }
}

/// English words left over, with the string they are in.
Set<String> _english(WidgetTester tester) => {
  for (final s in _shown(tester))
    for (final w in RegExp('[A-Za-z]{2,}').allMatches(s))
      if (!_allowed.hasMatch(w[0]!)) s,
};

void main() {
  setUpAll(loadAppFonts);

  test('templates translate their parts', () {
    expect(labArabic('Waiting for the order details'), 'بانتظار تفاصيل الطلب');
    expect(
      labArabic('Car B wins by 12 units.'),
      'السيارة B تفوز بفارق 12 وحدة.',
    );
    expect(labArabic('Time 7 units'), 'الوقت 7 وحدة');
    expect(
      labArabic('Car A is stopped at Payment check: Checking the bank.'),
      'السيارة A متوقفة عند فحص الدفع: يراجع البنك.',
    );
    expect(labArabic('no entry'), 'no entry');
    // Already Arabic stays as it is, so translating twice is harmless.
    expect(labArabic(labArabic('Race again')), labArabic('Race again'));
  });

  for (final size in const [Size(1280, 900), Size(390, 844)]) {
    testWidgets('the Arabic bench shows no English at $size', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final errors = await collectFlutterErrors(() async {
        await pumpApp(
          tester,
          path: '/automation',
          size: size,
          overrides: [localeProvider.overrideWith(_Arabic.new)],
        );
        final left = <String>{..._english(tester)};
        // A finished race fills the receipt and the slates.
        await tester.tap(find.byKey(const Key('start-experiment')));
        await settle(tester);
        left.addAll(_english(tester));
        for (final tool in ['process', 'results', 'projects']) {
          await tester.tap(find.byKey(Key('tab-$tool')));
          await settle(tester);
          left.addAll(_english(tester));
          await tester.tap(find.byKey(Key('close-$tool')));
          await settle(tester);
        }
        if (size.width > 600) {
          await tester.tap(find.byKey(const Key('contact-tag')));
          await settle(tester);
          left.addAll(_english(tester));
          await tester.tap(find.byKey(const Key('close-contact')));
          await settle(tester);
        }
        // The website's own workflow, finished at once (reduced motion).
        await tester.tap(find.byKey(const Key('automate-it')));
        await settle(tester);
        left.addAll(_english(tester));
        expect(left, isEmpty);
      });
      expect(errors, isEmpty);
    });
  }

  testWidgets('the Arabic contact page shows no English', (tester) async {
    await pumpApp(
      tester,
      path: '/automation/contact',
      overrides: [localeProvider.overrideWith(_Arabic.new)],
    );
    expect(_english(tester), isEmpty);
  });
}
