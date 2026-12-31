import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../utils/repeat_rule.dart';
import '../utils/sub_steps.dart';
import '../utils/title_generator.dart';
import 'more_text.dart';

/// All of the person's words, not the short name made from them.
String fullText(Map<String, dynamic> task) {
  final content = (task['content'] ?? '').toString().trim();
  if (content.isEmpty) return TitleGenerator.getIdeaName(task);
  final own = (task['title'] ?? '').toString().trim();
  // A title that is just the start of the words would repeat them.
  final extra = own.isNotEmpty && !content.toLowerCase().startsWith(own.toLowerCase());
  return task['title_source'] == 'user' && extra ? '$own\n$content' : content;
}

/// What a task is, which goal it serves and how far along its steps are.
class TaskInfo extends StatelessWidget {
  final Map<String, dynamic> task;
  final String goal;
  final AppColors colors;
  final int lines;
  const TaskInfo({super.key, required this.task, required this.goal, required this.colors, this.lines = 6});

  @override
  Widget build(BuildContext context) {
    final steps = parseSubSteps(task['sub_steps']);
    final done = currentStepIndex(task['next_sub_step_index'], steps.length);
    final repeat = repeatLabel(repeatOf(task['recurrence'] as String?));
    Text small(String s, Color c) => Text(s, style: appFont(color: c, fontSize: 13, fontWeight: FontWeight.w700));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (goal.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: small('Part of: $goal', colors.gold)),
      MoreText(fullText(task), lines: lines, style: appFont(color: colors.text, fontSize: 17, height: 1.4)),
      if (repeat != null) Padding(padding: const EdgeInsets.only(top: 8), child: small(repeat, colors.mute)),
      if (steps.isNotEmpty) ...[
        const SizedBox(height: 14),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(i < done ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 18, color: i < done ? colors.ok : colors.mute),
              const SizedBox(width: 8),
              Expanded(child: Text(steps[i], style: appFont(color: colors.text, fontSize: 14, height: 1.3))),
            ]),
          ),
      ],
    ]);
  }
}
