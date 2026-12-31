import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../focus_screen.dart';
import '../idea_detail_screen.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import 'task_info.dart';

/// Everything about one task, so it is clear what to do and why it is there.
Future<void> showTaskPeek(BuildContext context, Map<String, dynamic> task) {
  final provider = context.read<ThoughtProvider>();
  final colors = AppColors.of(context.read<SettingsService>().theme);
  final goal = [
    for (final b in provider.buckets)
      if (b['id'] == task['bucket']) (b['name'] ?? '').toString(),
  ].join();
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
          child: SelectionArea(child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TaskInfo(task: task, goal: goal, colors: colors, lines: 8),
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
          )),
        ),
      );
    },
  );
}
