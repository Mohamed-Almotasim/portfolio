import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/core/theme/app_spacing.dart';
import 'package:portfolio/features/automation/automation_content.dart';
import 'package:portfolio/features/automation/automation_copy.dart';
import 'package:portfolio/features/automation/automation_theme.dart';
import 'package:portfolio/features/automation/lab/lab_controller.dart';
import 'package:portfolio/features/automation/lab/lab_sim.dart';

/// What changed for car B, from the two breakdowns; null when car B ran
/// the manual process.
String? whatChanged(RaceResult r) {
  if (r.workflowWasBaseline) return null;
  final a = breakdownOf(r.manualLegs), b = breakdownOf(r.workflowLegs);
  final waiting = a[LegKind.handover]! - b[LegKind.handover]!;
  final byHand = a[LegKind.manualWork]! - b[LegKind.manualWork]!;
  return '−$waiting waiting, −$byHand by hand. '
      'The approval still took ${b[LegKind.decision]}: a person decides.';
}

/// Who arrived first, from the result itself.
String resultSentence(RaceResult r) {
  final a = r.manualTotal, b = r.workflowTotal;
  if (a == b) return 'A tie: $a units each.';
  return b < a
      ? 'Car B wins by ${a - b} units.'
      : 'Car A wins by ${b - a} units.';
}

/// The kinds of time a car spends, in receipt order, with a label and the
/// fill its bar uses (each line also carries its numbers).
List<(LegKind, String, Color)> _kinds(LabTokens t) => [
  (LegKind.drive, 'Driving', BenchColors.paperMute),
  (LegKind.manualWork, 'Work by hand', t.manual),
  (LegKind.handover, 'Waiting for hand-overs', BenchColors.manualTint),
  (LegKind.automatedCheck, 'Done by the workflow', BenchColors.auto),
  (LegKind.decision, 'A person deciding', BenchColors.person),
];

const _ink = BenchColors.paperInk;
const _mute = BenchColors.paperMute;

/// The last race, printed as a receipt: the winner, each van's total, the
/// difference, where the time went, and the run before it. Every number
/// comes from the legs the vans actually ran. Paper stays paper in both
/// themes, so its text is always dark ink.
class ResultsPanel extends ConsumerWidget {
  const ResultsPanel({super.key, this.onContact});

  /// The receipt's last line: bring a process.
  final VoidCallback? onContact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lab = ref.watch(labControllerProvider);
    final result = lab.lastResult;
    final text = Theme.of(context).textTheme;
    final tokens = LabTokens.of(context);
    TextStyle mono([double size = 13, Color color = _ink]) =>
        LabType.readout(context, size: size, color: color);

    Widget rule() => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      child: Text(
        '- ' * 40,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: mono(12, _mute),
      ),
    );

    if (result == null) {
      return Column(
        key: const Key('lab-results'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.lab('NO RACE YET'), style: mono(13, _mute)),
          const SizedBox(height: AppSpacing.s8),
          Text(
            context.lab(labResultsEmpty),
            style: text.bodyMedium?.copyWith(color: _ink),
          ),
        ],
      );
    }
    final longest = result.manualTotal > result.workflowTotal
        ? result.manualTotal
        : result.workflowTotal;
    final a = breakdownOf(result.manualLegs);
    final b = breakdownOf(result.workflowLegs);
    final previous = lab.previousResult;
    return Column(
      key: const Key('lab-results'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.lab('LAB RECEIPT · SIMULATION'), style: mono(12, _mute)),
        const SizedBox(height: AppSpacing.s4),
        Text(
          context.lab(resultSentence(result)),
          key: const Key('result-sentence'),
          style: text.titleLarge?.copyWith(color: _ink),
        ),
        if (whatChanged(result) case final changed?) ...[
          const SizedBox(height: AppSpacing.s4),
          Text(
            context.lab(changed),
            key: const Key('result-changed'),
            style: text.bodyMedium?.copyWith(color: _ink),
          ),
        ],
        rule(),
        _CarLine(
          name: 'Car A',
          tag: 'by hand',
          legs: result.manualLegs,
          longest: longest,
          tokens: tokens,
        ),
        const SizedBox(height: AppSpacing.s12),
        _CarLine(
          name: 'Car B',
          tag: result.workflowWasBaseline ? 'by hand' : 'workflow',
          legs: result.workflowLegs,
          longest: longest,
          tokens: tokens,
        ),
        rule(),
        for (final (kind, label, colour) in _kinds(tokens))
          if (a[kind]! + b[kind]! > 0)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colour,
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: _mute, width: 0.8),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.lab(label),
                      style: text.labelMedium?.copyWith(color: _ink),
                    ),
                  ),
                  Text('A ${a[kind]}  B ${b[kind]}', style: mono(12)),
                ],
              ),
            ),
        if (previous != null) ...[
          rule(),
          Text(
            context.lab(
              'Previous run: A ${previous.manualTotal} · '
              'B ${previous.workflowTotal}',
            ),
            key: const Key('result-previous'),
            style: mono(12),
          ),
        ],
        rule(),
        Text(
          context.lab(labUnitsNote),
          style: text.labelMedium?.copyWith(color: _mute),
        ),
        if (onContact != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const Key('receipt-contact'),
              onPressed: onContact,
              style: TextButton.styleFrom(
                foregroundColor: BenchColors.autoText,
                padding: EdgeInsets.zero,
              ),
              child: Text(context.lab('Bring one process you repeat →')),
            ),
          ),
      ],
    );
  }
}

/// One van's line: name, total, and its time bar scaled against the
/// slower van.
class _CarLine extends StatelessWidget {
  const _CarLine({
    required this.name,
    required this.tag,
    required this.legs,
    required this.longest,
    required this.tokens,
  });

  final String name;
  final String tag;
  final List<Leg> legs;
  final int longest;
  final LabTokens tokens;

  @override
  Widget build(BuildContext context) {
    final total = totalOf(legs);
    final parts = breakdownOf(legs);
    return Semantics(
      container: true,
      label:
          '${context.lab(name)}, ${context.lab(tag)}: ${context.lab('$total units')}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '${context.lab(name)} · ${context.lab(tag)}',
                style: LabType.readout(context, color: _ink),
              ),
              const Spacer(),
              Text(
                context.lab('$total units'),
                style: LabType.readout(context, size: 17, color: _ink),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final (kind, _, colour) in _kinds(tokens))
                    if (parts[kind]! > 0)
                      Expanded(
                        flex: parts[kind]!,
                        child: Container(
                          margin: const EdgeInsetsDirectional.only(end: 2),
                          color: colour,
                        ),
                      ),
                  if (longest > total)
                    Expanded(
                      flex: longest - total,
                      child: Container(
                        color: BenchColors.paperMute.withValues(alpha: 0.12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
