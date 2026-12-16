// Renders the Automation laboratory and the website-wide "Automate it"
// sequence to PNG, in light and dark. Opt-in:
//   SHOT_DIR=out SHOT_LAB=1 flutter test test/tool/automation_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/app.dart';
import 'package:portfolio/core/routing/app_router.dart';
import 'package:portfolio/core/state/theme_mode_provider.dart';
import 'package:portfolio/core/theme/app_typography.dart';

class _Dark extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.dark;
}

class _Light extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.light;
}

void main() {
  final out = Platform.environment['SHOT_DIR'];
  if (out == null || Platform.environment['SHOT_LAB'] == null) return;
  setUpAll(() async {
    await preloadFonts();
    final dir =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('$dir/MaterialIcons-Regular.otf').readAsBytesSync(),
          ),
        ),
      );
    await icons.load();
  });

  const desktop = Size(1280, 900);
  const laptop = Size(1024, 700);
  const phone = Size(390, 844);
  Future<void> press(
    WidgetTester t,
    String key, [
    Duration wait = Duration.zero,
  ]) async {
    await t.tap(find.byKey(Key(key)));
    for (var d = Duration.zero; d <= wait; d += _step) {
      await t.pump(_step);
    }
  }

  // (name, size, path, what to do before the shot).
  final shots = <(String, Size, String, Future<void> Function(WidgetTester)?)>[
    ('initial', desktop, '/automation', null),
    (
      'process_open',
      desktop,
      '/automation',
      (t) => press(t, 'tab-process', const Duration(seconds: 1)),
    ),
    (
      'results_open',
      desktop,
      '/automation',
      (t) async {
        await press(t, 'start-experiment', const Duration(seconds: 8));
        await press(t, 'tab-results', const Duration(seconds: 2));
      },
    ),
    (
      'projects_empty',
      desktop,
      '/automation',
      (t) => press(t, 'tab-projects', const Duration(seconds: 1)),
    ),
    (
      'contact_tag',
      desktop,
      '/automation',
      (t) => press(t, 'contact-tag', const Duration(seconds: 1)),
    ),
    (
      'seq_assemble',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 1500)),
    ),
    (
      'seq_connected',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 5400)),
    ),
    (
      'seq_armed',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 6300)),
    ),
    (
      'seq_experiment',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 8400)),
    ),
    (
      'seq_process',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 12000)),
    ),
    (
      'seq_execution',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 17500)),
    ),
    (
      'seq_done',
      desktop,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 32000)),
    ),
    (
      'laptop_process',
      laptop,
      '/automation',
      (t) => press(t, 'tab-process', const Duration(seconds: 1)),
    ),
    ('mobile_initial', phone, '/automation', null),
    (
      'mobile_graph',
      phone,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 5400)),
    ),
    (
      'mobile_racing',
      phone,
      '/automation',
      (t) => press(t, 'automate-it', const Duration(milliseconds: 17500)),
    ),
    (
      'mobile_projects',
      phone,
      '/automation',
      (t) => press(t, 'tab-projects', const Duration(seconds: 1)),
    ),
    for (final (w, h) in const [
      (360.0, 740.0),
      (390.0, 844.0),
      (430.0, 932.0),
    ]) ...[
      ('focus_${w.toInt()}_rest', Size(w, h), '/automation', null),
      (
        'focus_${w.toInt()}_race',
        Size(w, h),
        '/automation',
        (t) => press(t, 'race-focus', const Duration(seconds: 1)),
      ),
      (
        'focus_${w.toInt()}_process',
        Size(w, h),
        '/automation',
        (t) => press(t, 'tab-process', const Duration(seconds: 1)),
      ),
      (
        'focus_${w.toInt()}_results',
        Size(w, h),
        '/automation',
        (t) => press(t, 'tab-results', const Duration(seconds: 1)),
      ),
    ],
    ('flutter_home', desktop, '/', null),
    ('flutter_phone', phone, '/', null),
  ];

  for (final light in [true, false]) {
    for (final (name, size, path, before) in shots) {
      testWidgets('lab shot $name light=$light', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: ProviderScope(
              overrides: [
                routerProvider.overrideWithValue(
                  createRouter(initialLocation: path),
                ),
                themeModeProvider.overrideWith(light ? _Light.new : _Dark.new),
              ],
              child: const PortfolioApp(),
            ),
          ),
        );
        for (var i = 0; i < 8; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 150));
        }
        if (before != null) await before(tester);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$out/lab_${name}_${light ? 'light' : 'dark'}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        // Dispose the app so no sequence or race timer outlives the test.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
    }
  }
}

const _step = Duration(milliseconds: 100);
