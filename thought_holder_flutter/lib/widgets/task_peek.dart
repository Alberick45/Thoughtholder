import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../focus_screen.dart';
import '../idea_detail_screen.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/sub_steps.dart';

/// Everything about one task, so it is clear what to do and why it is there.
Future<void> showTaskPeek(BuildContext context, Map<String, dynamic> task) {
  final provider = context.read<ThoughtProvider>();
  final colors = AppColors.of(context.read<SettingsService>().theme);
  final text = (task['content'] ?? task['title'] ?? '').toString();
  final goal = [
    for (final b in provider.buckets)
      if (b['id'] == task['bucket']) (b['name'] ?? '').toString(),
  ].join();
  final steps = parseSubSteps(task['sub_steps']);
  final done = currentStepIndex(task['next_sub_step_index'], steps.length);
  final navigator = Navigator.of(context);

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) {
      void go(Widget screen) {
        Navigator.pop(ctx);
        navigator.push(MaterialPageRoute(builder: (_) => screen));
      }

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (goal.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('Part of: $goal', style: appFont(color: colors.gold, fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              Text(text, style: appFont(color: colors.text, fontSize: 17, height: 1.4)),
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
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                  onPressed: () => go(FocusScreen(taskIds: [task['id'] as String])),
                  icon: const Icon(Icons.center_focus_strong, size: 18),
                  label: const Text('Do this now'),
                ),
                OutlinedButton(
                  onPressed: () => go(IdeaDetailScreen(thought: task)),
                  child: const Text('Open and edit'),
                ),
                TextButton(
                  onPressed: () => go(FocusScreen(taskIds: [task['id'] as String], breakDownFirst: true)),
                  child: const Text('Too big? Break it down'),
                ),
              ]),
            ]),
          ),
        ),
      );
    },
  );
}
