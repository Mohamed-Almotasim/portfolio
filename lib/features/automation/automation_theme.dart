import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:portfolio/core/theme/app_decorations.dart';
import 'package:portfolio/core/theme/app_theme.dart';

/// "The model-maker's bench", the Automation laboratory's palette
/// (docs/DESIGN.md §12): a miniature delivery town on a plywood board, on
/// a workbench against the workshop wall. Materials, not UI greys: birch
/// ply, sage-painted terrain, matte asphalt, chalk, brass, receipt paper.
/// Light falls from the top left; everything is matte.
///
/// The three process colours always come with a second cue (a figure, a
/// fitted module, a glyph or text):
/// - by hand: amber, a worker in amber overalls;
/// - the workflow: cobalt, a fitted module and a cable conduit;
/// - a person deciding: violet, a booth with a seated person.
///
/// Dark is the same bench after hours, under the desk lamp: the wall goes
/// dark, the board dims but keeps its materials; windows, the street lamp
/// and the headlights come on. Contrast ratios are WCAG against the ground
/// of the same theme unless noted.
abstract final class BenchColors {
  // Light.
  static const ground = Color(0xFFE8E4DA); // the workshop wall
  static const panel = Color(0xFFF6F3EC);
  static const panelSunken = Color(0xFFDDD8CC);
  static const line = Color(0xFFC6BFAF);
  static const ink = Color(0xFF1B2024); // 13.6:1
  static const inkMute = Color(0xFF4E5652); // 6.1:1
  static const ply = Color(0xFFE0C79B);
  static const plyEdge = Color(0xFFBF9F72);
  static const terrain = Color(0xFFB4C49A);
  static const terrainShade = Color(0xFF9EB083);
  static const road = Color(0xFF3A3F45);
  static const roadMark = Color(0xFFF1ECE0); // chalk
  static const brass = Color(0xFFC1924A); // ink on it 6.4:1
  static const brassShade = Color(0xFF8E6A2E);
  static const paper = Color(0xFFFAF7F0); // receipt paper
  static const paperInk = Color(0xFF1B2024); // 15.7:1 on paper
  static const paperMute = Color(0xFF555B57); // 6.9:1 on paper
  static const lamp = Color(0xFFFFD27A);
  static const brake = Color(0xFFD5432B);
  static const auto = Color(0xFF2A55D6); // white on it 6.2:1
  static const autoText = Color(0xFF2347B5); // 6.1:1
  static const autoTint = Color(0xFFDCE4FA); // ink on it 13.2:1
  static const manual = Color(0xFFE3A21A); // ink on it 7.5:1
  static const manualText = Color(0xFF7D5200); // 5.4:1
  static const manualTint = Color(0xFFF5E3B6);
  static const person = Color(0xFF7450CF); // 5.3:1 on panel
  static const personText = Color(0xFF5C3BB0); // 6.1:1
  static const personTint = Color(0xFFE8E0FA);
  static const error = Color(0xFFB42318); // 5.2:1
  static const white = Color(0xFFFFFFFF);
  static const shadow = Color(0xFF0A0C0D);

  // Dark: after hours.
  static const groundNight = Color(0xFF121416);
  static const panelNight = Color(0xFF1C2023);
  static const panelSunkenNight = Color(0xFF24292D);
  static const lineNight = Color(0xFF363D42);
  static const inkNight = Color(0xFFE7E8E3); // 15.4:1
  static const inkMuteNight = Color(0xFFA3A9A4); // 7.6:1
  static const plyNight = Color(0xFF8A7454);
  static const plyEdgeNight = Color(0xFF5F4F3A);
  static const terrainNight = Color(0xFF55634A);
  static const terrainShadeNight = Color(0xFF48553F);
  static const roadNight = Color(0xFF1E2226);
  static const roadMarkNight = Color(0xFFD2CBB9);
  static const brassNight = Color(0xFFCB9C50); // ground on it 7.6:1
  static const brassShadeNight = Color(0xFF8A672C);
  static const paperNight = Color(0xFFEDE7DA); // lamp-lit paper
  static const lampNight = Color(0xFFFFCF73);
  static const autoNight = Color(0xFF7D9CFF); // ground on it 7.1:1
  static const autoTextNight = Color(0xFF9DB3FF); // 8.9:1
  static const autoTintNight = Color(0xFF1D2950);
  static const manualNight = Color(0xFFF0BC43); // 10.4:1
  static const manualTintNight = Color(0xFF3A2D0F);
  static const personNight = Color(0xFFB39AFF); // 7.0:1 on panel
  static const personTextNight = Color(0xFFC3B0FF); // 9.5:1
  static const personTintNight = Color(0xFF2B2246);
  static const errorNight = Color(0xFFFF8A7A); // 7.9:1
}

/// The process editor is a blueprint: Prussian-blue drafting paper with
/// chalk-white lines, in both themes. Node headers keep the process
/// identities; wires are chalk (execution) or coloured by what they carry.
abstract final class BlueprintColors {
  static const canvas = Color(0xFF173058);
  static const grid = Color(0xFF1E3A66);
  static const gridMajor = Color(0xFF284A7E);
  static const node = Color(0xFF13284A);
  static const nodeEdge = Color(0xFF4A6A9E);
  static const text = Color(0xFFF0F3F8); // 13.9:1 on node
  static const textMute = Color(0xFFB4C3DA); // 8.6:1 on node
  static const exec = Color(0xFFF2F4F3);
  static const event = Color(0xFFB0402F);
  static const function = Color(0xFF2A55D6);
  static const output = Color(0xFF2E8556); // white on it 4.6:1
  static const supporting = Color(0xFF6B4FC4);
  static const process = Color(0xFFF0BC43);
  static const workflow = Color(0xFF9DB3FF);
  static const timings = Color(0xFF5FCB8E);
  static const findings = Color(0xFFC3B0FF);
}

/// Corner radii: the laboratory is rounded and tactile, unlike the Flutter
/// site's 2 px drafting corners.
abstract final class LabShape {
  /// Buttons, chips, task rows.
  static const control = 12.0;

  /// Tools and cards.
  static const plate = 16.0;

  /// The board.
  static const board = 22.0;
}

/// The laboratory's own tokens, beside (not instead of) AppDecorations,
/// which shared widgets still read.
@immutable
class LabTokens extends ThemeExtension<LabTokens> {
  const LabTokens({
    required this.night,
    required this.ground,
    required this.panel,
    required this.panelSunken,
    required this.line,
    required this.ink,
    required this.inkMute,
    required this.ply,
    required this.plyEdge,
    required this.terrain,
    required this.terrainShade,
    required this.road,
    required this.roadMark,
    required this.brass,
    required this.brassShade,
    required this.paper,
    required this.lamp,
    required this.brake,
    required this.auto,
    required this.autoText,
    required this.autoTint,
    required this.onAuto,
    required this.manual,
    required this.manualText,
    required this.manualTint,
    required this.onManual,
    required this.person,
    required this.personText,
    required this.personTint,
    required this.onPerson,
    required this.error,
    required this.shadow,
  });

  static const light = LabTokens(
    night: false,
    ground: BenchColors.ground,
    panel: BenchColors.panel,
    panelSunken: BenchColors.panelSunken,
    line: BenchColors.line,
    ink: BenchColors.ink,
    inkMute: BenchColors.inkMute,
    ply: BenchColors.ply,
    plyEdge: BenchColors.plyEdge,
    terrain: BenchColors.terrain,
    terrainShade: BenchColors.terrainShade,
    road: BenchColors.road,
    roadMark: BenchColors.roadMark,
    brass: BenchColors.brass,
    brassShade: BenchColors.brassShade,
    paper: BenchColors.paper,
    lamp: BenchColors.lamp,
    brake: BenchColors.brake,
    auto: BenchColors.auto,
    autoText: BenchColors.autoText,
    autoTint: BenchColors.autoTint,
    onAuto: BenchColors.white,
    manual: BenchColors.manual,
    manualText: BenchColors.manualText,
    manualTint: BenchColors.manualTint,
    onManual: BenchColors.ink,
    person: BenchColors.person,
    personText: BenchColors.personText,
    personTint: BenchColors.personTint,
    onPerson: BenchColors.white,
    error: BenchColors.error,
    shadow: BenchColors.shadow,
  );

  static const dark = LabTokens(
    night: true,
    ground: BenchColors.groundNight,
    panel: BenchColors.panelNight,
    panelSunken: BenchColors.panelSunkenNight,
    line: BenchColors.lineNight,
    ink: BenchColors.inkNight,
    inkMute: BenchColors.inkMuteNight,
    ply: BenchColors.plyNight,
    plyEdge: BenchColors.plyEdgeNight,
    terrain: BenchColors.terrainNight,
    terrainShade: BenchColors.terrainShadeNight,
    road: BenchColors.roadNight,
    roadMark: BenchColors.roadMarkNight,
    brass: BenchColors.brassNight,
    brassShade: BenchColors.brassShadeNight,
    paper: BenchColors.paperNight,
    lamp: BenchColors.lampNight,
    brake: BenchColors.brake,
    auto: BenchColors.autoNight,
    autoText: BenchColors.autoTextNight,
    autoTint: BenchColors.autoTintNight,
    onAuto: BenchColors.groundNight,
    manual: BenchColors.manualNight,
    manualText: BenchColors.manualNight,
    manualTint: BenchColors.manualTintNight,
    onManual: BenchColors.ink,
    person: BenchColors.personNight,
    personText: BenchColors.personTextNight,
    personTint: BenchColors.personTintNight,
    onPerson: BenchColors.groundNight,
    error: BenchColors.errorNight,
    shadow: BenchColors.shadow,
  );

  /// After hours: lamps, windows and headlights are on.
  final bool night;

  /// The workshop wall around the bench.
  final Color ground;

  /// Raised surfaces: cards, keys.
  final Color panel;

  /// Recessed wells: readouts, disabled keys.
  final Color panelSunken;
  final Color line;
  final Color ink;
  final Color inkMute;

  /// Birch plywood: the board's rim, the drawer, wooden details.
  final Color ply;
  final Color plyEdge;

  /// The board's painted terrain.
  final Color terrain;
  final Color terrainShade;

  /// Matte asphalt and chalk (roads, signs, the console).
  final Color road;
  final Color roadMark;

  /// Hardware: screws, plates, the lamp chain, the contact tag.
  final Color brass;
  final Color brassShade;

  /// Receipt and index-card paper, light in both themes (lamp-lit). Text
  /// on it is always [BenchColors.paperInk] or [BenchColors.paperMute].
  final Color paper;

  /// Warm light: windows, the street lamp, headlights, the lamp pool.
  final Color lamp;
  final Color brake;

  /// The workflow: fill, text, tint, and text on the fill.
  final Color auto;
  final Color autoText;
  final Color autoTint;
  final Color onAuto;

  /// Work by hand, and waiting for someone.
  final Color manual;
  final Color manualText;
  final Color manualTint;
  final Color onManual;

  /// A person deciding (approval).
  final Color person;
  final Color personText;
  final Color personTint;
  final Color onPerson;
  final Color error;

  /// Contact shadows and lips.
  final Color shadow;

  static LabTokens of(BuildContext context) =>
      Theme.of(context).extension<LabTokens>() ?? light;

  /// The darker edge under a raised [surface].
  Color lipOf(Color surface) => Color.lerp(surface, shadow, 0.45)!;

  /// The lit top face of an object whose front is [surface].
  Color topOf(Color surface) =>
      Color.lerp(surface, BenchColors.white, night ? 0.12 : 0.3)!;

  /// The face turned away from the light.
  Color sideOf(Color surface) => Color.lerp(surface, shadow, 0.22)!;

  @override
  LabTokens copyWith() => this;

  @override
  LabTokens lerp(covariant ThemeExtension<LabTokens>? other, double t) =>
      other is LabTokens && t >= 0.5 ? other : this;
}

/// The laboratory's type: IBM Plex Sans throughout (no Archivo Expanded,
/// which is the Flutter site's voice), sentence case, headings heavier and
/// tighter; IBM Plex Mono only for instruments (clock, totals, status).
abstract final class LabType {
  static TextTheme textTheme(Color ink, {required bool compact}) {
    TextStyle sans(
      double size,
      FontWeight weight, {
      double height = 1.5,
      double tracking = 0,
    }) => GoogleFonts.ibmPlexSans(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: tracking * size,
    );
    TextStyle heading(double size, double desktop) => sans(
      compact ? size : desktop,
      FontWeight.w600,
      height: 1.15,
      tracking: -0.015,
    );
    return TextTheme(
      displayLarge: heading(36, 52),
      displayMedium: heading(32, 44),
      displaySmall: heading(28, 36),
      headlineLarge: heading(26, 32),
      headlineMedium: heading(22, 26),
      headlineSmall: heading(20, 22),
      titleLarge: sans(19, FontWeight.w600, height: 1.3),
      titleMedium: sans(17, FontWeight.w600, height: 1.35),
      titleSmall: sans(15, FontWeight.w600, height: 1.35),
      bodyLarge: sans(compact ? 16 : 17, FontWeight.w400),
      bodyMedium: sans(15, FontWeight.w400),
      bodySmall: sans(13, FontWeight.w400, height: 1.45),
      // Labels are Plex Sans too: checkpoint names and tags must scan.
      labelLarge: sans(15, FontWeight.w600, height: 1.2),
      labelMedium: sans(13, FontWeight.w400, height: 1.35),
      labelSmall: sans(12, FontWeight.w600, height: 1.25),
    ).apply(
      bodyColor: ink,
      displayColor: ink,
      fontFamilyFallback: [GoogleFonts.ibmPlexSansArabic().fontFamily!],
    );
  }

  /// Instruments: the clock, totals, per-car status, the receipt.
  static TextStyle readout(
    BuildContext context, {
    double size = 13,
    Color? color,
  }) => GoogleFonts.ibmPlexMono(
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: color ?? LabTokens.of(context).ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  ).copyWith(fontFamilyFallback: [GoogleFonts.ibmPlexSansArabic().fontFamily!]);
}

abstract final class AutomationTheme {
  static final _cache = <(Brightness, bool), ThemeData>{};

  /// The Automation theme for [brightness]; [compact] as in AppTheme.
  static ThemeData of(Brightness brightness, {bool compact = false}) =>
      _cache[(brightness, compact)] ??= _build(brightness, compact);

  static ThemeData _build(Brightness brightness, bool compact) {
    final light = brightness == Brightness.light;
    final lab = light ? LabTokens.light : LabTokens.dark;
    // AppTheme supplies the Material plumbing (scheme wiring, AppDecorations
    // for shared widgets). Everything visible is overridden below.
    final base = AppTheme.withPalette(
      light ? _light : _dark,
      light ? _lightDeco : _darkDeco,
      compact: compact,
    );
    final text = LabType.textTheme(lab.ink, compact: compact);
    final control = BorderRadius.circular(LabShape.control);
    final plate = BorderRadius.circular(LabShape.plate);
    const pad = EdgeInsets.symmetric(horizontal: 18, vertical: 12);

    return base.copyWith(
      scaffoldBackgroundColor: lab.ground,
      canvasColor: lab.ground,
      textTheme: text,
      extensions: [base.extension<AppDecorations>()!, lab],
      dividerTheme: DividerThemeData(color: lab.line, thickness: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lab.ink,
          foregroundColor: lab.ground,
          disabledBackgroundColor: lab.panelSunken,
          disabledForegroundColor: lab.inkMute,
          minimumSize: const Size(0, 48),
          padding: pad,
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: control),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: lab.ink,
          disabledForegroundColor: lab.inkMute,
          minimumSize: const Size(0, 44),
          padding: pad,
          textStyle: text.labelLarge,
          side: BorderSide(color: lab.line, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: control),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: lab.autoText,
          minimumSize: const Size(0, 44),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: control),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: lab.panel,
        foregroundColor: lab.ink,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 1,
        extendedTextStyle: text.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: plate,
          side: BorderSide(color: lab.line, width: 1.5),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: lab.ink,
        titleTextStyle: text.titleSmall,
        shape: RoundedRectangleBorder(borderRadius: control),
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodySmall?.copyWith(color: lab.ground),
        decoration: BoxDecoration(color: lab.ink, borderRadius: control),
      ),
    );
  }

  static const _light = ColorScheme(
    brightness: Brightness.light,
    primary: BenchColors.autoText,
    onPrimary: BenchColors.white,
    primaryContainer: BenchColors.autoTint,
    onPrimaryContainer: BenchColors.ink,
    secondary: BenchColors.inkMute,
    onSecondary: BenchColors.white,
    secondaryContainer: BenchColors.panelSunken,
    onSecondaryContainer: BenchColors.ink,
    tertiary: BenchColors.manualText,
    onTertiary: BenchColors.white,
    error: BenchColors.error,
    onError: BenchColors.white,
    surface: BenchColors.ground,
    onSurface: BenchColors.ink,
    onSurfaceVariant: BenchColors.inkMute,
    surfaceContainerLowest: BenchColors.panel,
    surfaceContainerLow: BenchColors.panel,
    surfaceContainer: BenchColors.panelSunken,
    surfaceContainerHigh: BenchColors.panelSunken,
    surfaceContainerHighest: BenchColors.line,
    outline: BenchColors.inkMute,
    outlineVariant: BenchColors.line,
    shadow: BenchColors.shadow,
    scrim: BenchColors.shadow,
    inverseSurface: BenchColors.ink,
    onInverseSurface: BenchColors.ground,
    inversePrimary: BenchColors.autoNight,
  );

  static const _dark = ColorScheme(
    brightness: Brightness.dark,
    primary: BenchColors.autoTextNight,
    onPrimary: BenchColors.groundNight,
    primaryContainer: BenchColors.autoTintNight,
    onPrimaryContainer: BenchColors.inkNight,
    secondary: BenchColors.inkMuteNight,
    onSecondary: BenchColors.groundNight,
    secondaryContainer: BenchColors.panelSunkenNight,
    onSecondaryContainer: BenchColors.inkNight,
    tertiary: BenchColors.manualNight,
    onTertiary: BenchColors.groundNight,
    error: BenchColors.errorNight,
    onError: BenchColors.groundNight,
    surface: BenchColors.groundNight,
    onSurface: BenchColors.inkNight,
    onSurfaceVariant: BenchColors.inkMuteNight,
    surfaceContainerLowest: BenchColors.panelNight,
    surfaceContainerLow: BenchColors.panelNight,
    surfaceContainer: BenchColors.panelSunkenNight,
    surfaceContainerHigh: BenchColors.panelSunkenNight,
    surfaceContainerHighest: BenchColors.lineNight,
    outline: BenchColors.inkMuteNight,
    outlineVariant: BenchColors.lineNight,
    shadow: BenchColors.shadow,
    scrim: BenchColors.shadow,
    inverseSurface: BenchColors.inkNight,
    onInverseSurface: BenchColors.groundNight,
    inversePrimary: BenchColors.autoText,
  );

  static final _lightDeco = AppDecorations.light.copyWith(
    cardBorder: BenchColors.line,
    rule: BenchColors.line,
    ruleStrong: BenchColors.inkMute,
    inkMute: BenchColors.inkMute,
    accent: BenchColors.auto,
    accentText: BenchColors.autoText,
    onAccent: BenchColors.white,
  );

  static final _darkDeco = AppDecorations.dark.copyWith(
    cardBorder: BenchColors.lineNight,
    rule: BenchColors.lineNight,
    ruleStrong: BenchColors.inkMuteNight,
    inkMute: BenchColors.inkMuteNight,
    accent: BenchColors.autoNight,
    accentText: BenchColors.autoTextNight,
    onAccent: BenchColors.groundNight,
  );
}
