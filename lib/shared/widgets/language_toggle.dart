import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:portfolio/l10n/app_localizations.dart';
import 'package:portfolio/shared/layout/locale_transition_host.dart';

/// The other language, to switch to.
Locale otherLocale(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar'
    ? const Locale('en')
    : const Locale('ar');

/// The toggle's label: the other language's own name. Always in the Arabic
/// face, because the English theme's fonts have no Arabic glyphs.
Text languageLabel(BuildContext context) => Text(
  AppLocalizations.of(context).switchLanguage,
  style: GoogleFonts.ibmPlexSansArabic(
    textStyle: Theme.of(context).textTheme.labelMedium,
    letterSpacing: 0,
  ),
);

/// The navbar's language key: the other language's first letter (ع, or
/// EN from Arabic), its full name in the tooltip and for screen readers.
/// Switches through the [LocaleTransitionHost]; disabled while it runs.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final host = LocaleTransitionHost.of(context);
    final toArabic = otherLocale(context).languageCode == 'ar';
    final name = AppLocalizations.of(context).switchLanguage;
    return ValueListenableBuilder(
      valueListenable: host.running,
      builder: (context, running, _) => Tooltip(
        message: name,
        child: Semantics(
          label: name,
          button: true,
          excludeSemantics: true,
          child: TextButton(
            onPressed: running
                ? null
                : () => host.switchLocale(otherLocale(context)),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
              shape: const CircleBorder(),
            ),
            child: Text(
              toArabic ? 'ع' : 'EN',
              style: GoogleFonts.ibmPlexSansArabic(
                textStyle: Theme.of(context).textTheme.titleMedium,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
