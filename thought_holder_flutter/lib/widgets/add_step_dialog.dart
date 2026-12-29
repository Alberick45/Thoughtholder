import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../thought_provider.dart';

/// Asks for one small next step and saves it in that goal.
Future<void> addGoalStep(BuildContext context, String project) async {
  final provider = context.read<ThoughtProvider>();
  final text = TextEditingController();
  final step = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Next step for $project'),
      content: TextField(
        key: const Key('checkin_step_field'),
        controller: text,
        autofocus: true,
        onSubmitted: (v) => Navigator.pop(dialog, v),
        // Saying when makes it far more likely to happen.
        decoration: const InputDecoration(hintText: 'e.g. After lunch, message one person', hintMaxLines: 2),
      ),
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
