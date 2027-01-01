import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../thought_provider.dart';
import '../utils/goals.dart';

/// Asks for one small next step and saves it in that goal.
Future<void> addGoalStep(BuildContext context, String project) async {
  final provider = context.read<ThoughtProvider>();
  final text = TextEditingController();
  final step = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Next step for $project'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          key: const Key('checkin_step_field'),
          controller: text,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(dialog, v),
          // Saying when makes it far more likely to happen.
          decoration: const InputDecoration(hintText: 'e.g. After lunch, message one person', hintMaxLines: 2),
        ),
        const SizedBox(height: 12),
        const Text('Not sure of the step? Start one of these:', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in stepStarters)
            ActionChip(
              label: Text('${s.trim()}…'),
              onPressed: () => text.value = TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length)),
            ),
        ]),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, text.text), child: const Text('Add')),
      ],
    ),
  );
  if (step != null && step.trim().isNotEmpty) {
    await provider.addThought(step.trim(), 'thought', bucket: project);
  }
}
