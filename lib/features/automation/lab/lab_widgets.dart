import 'package:flutter/material.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';

/// The console's two kinds of key (docs/DESIGN.md §12.4).
enum LabKey {
  /// Race / Race again: a chalk key with a flag, on the dark console.
  start,

  /// Automate it: a cobalt key, the workflow's colour.
  automate,
}

/// A raised key with a hard lip under it, so it reads as something to
/// press. Disabled keys sink: no lip, sunken fill.
class LabButton extends StatelessWidget {
  const LabButton({
    super.key,
    required this.kind,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.expand = false,
  });

  final LabKey kind;
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Fill the available width (phones).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final lab = LabTokens.of(context);
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(LabShape.control);
    final (bg, fg) = switch (kind) {
      LabKey.start => (lab.roadMark, lab.road),
      LabKey.automate => (lab.auto, lab.onAuto),
    };
    final style = FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      disabledBackgroundColor: lab.panelSunken,
      disabledForegroundColor: lab.inkMute,
      minimumSize: Size(expand ? double.infinity : 0, 52),
      padding: EdgeInsets.symmetric(horizontal: expand ? 8 : 22, vertical: 14),
      textStyle: expand
          ? Theme.of(context).textTheme.labelMedium
          : Theme.of(context).textTheme.labelLarge,
      shape: RoundedRectangleBorder(borderRadius: radius),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: enabled
            ? [BoxShadow(color: lab.lipOf(bg), offset: const Offset(0, 3))]
            : null,
      ),
      child: FilledButton.icon(
        style: style,
        onPressed: onPressed,
        icon: Icon(icon, size: expand ? 16 : 20),
        label: Text(context.lab(label)),
      ),
    );
  }
}
