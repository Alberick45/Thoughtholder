import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../services/smart_questions.dart';

/// "Sounds like studying. How will you go through it?" with tappable answers.
/// Tapping an answer adds it as a step; tapping again removes it.
/// Shows nothing when the words do not match a known kind of task.
class SmartQuestionsCard extends StatelessWidget {
  final String text;
  final AppColors colors;

  /// Steps currently in the list (to show which answers are already chosen).
  final List<String> currentSteps;
  final void Function(String step, bool add) onToggle;
  const SmartQuestionsCard({
    super.key,
    required this.text,
    required this.colors,
    required this.currentSteps,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final qs = smartQuestionsFor(text);
    if (qs.isEmpty) return const SizedBox.shrink();
    final have = currentSteps.map((s) => s.trim().toLowerCase()).toSet();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final q in qs)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.goldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.gold.withValues(alpha: .5)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.lightbulb_outline, size: 16, color: colors.gold),
              const SizedBox(width: 6),
              Expanded(child: Text(q.lead, style: appFont(color: colors.gold, fontSize: 12.5, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 4),
            Text(q.question, style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final o in q.options)
                FilterChip(
                  label: Text(o.label, style: appFont(color: colors.text, fontSize: 12.5)),
                  selected: have.contains(o.step.trim().toLowerCase()),
                  showCheckmark: true,
                  selectedColor: colors.gold.withValues(alpha: .35),
                  backgroundColor: colors.bg,
                  side: BorderSide(color: colors.line),
                  onSelected: (on) => onToggle(o.step, on),
                ),
            ]),
          ]),
        ),
    ]);
  }
}
