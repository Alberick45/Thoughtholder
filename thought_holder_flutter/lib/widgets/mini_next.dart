import '../utils/goals.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/my_words.dart';
import '../utils/next_action.dart';
import '../utils/task_completion.dart';
import '../utils/today_list.dart';
import 'cheer_line.dart';
import 'motion.dart';
import 'task_info.dart';

/// The small "What's next?" window on computers: one task, and a way out.
class MiniNext extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onOpenApp;
  final VoidCallback? onPlan;
  const MiniNext({super.key, required this.onClose, required this.onOpenApp, this.onPlan});

  @override
  State<MiniNext> createState() => _MiniNextState();
}

class _MiniNextState extends State<MiniNext> {
  int _index = 0;
  String? _doneId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final today = tasksInState(provider.thoughts, settings.todayMarks, TodayState.today, DateTime.now());
    final goals = goalBuckets(provider.buckets, settings.goalChoice);
    final chosenGoals = goalsInOrder(provider.buckets, settings.goalChoice);
    final list = suggestions(today, provider.thoughts, goals,
        isSnoozed: settings.isSnoozed,
        pinned: settings.startHereTaskId,
        goalSteps: chosenGoals.isEmpty
            ? null
            : goalNextSteps(chosenGoals, provider.thoughts, settings.goalUnder, settings.isSnoozed));
    final task = list.isEmpty ? null : list[_index % list.length];
    final goal = task == null ? null : projectNamed(provider.buckets, task['bucket']?.toString());

    // Its own message area and overlay: a message from the app behind would
    // otherwise be drawn here, and its close button has nowhere to put a label.
    return ScaffoldMessenger(child: Overlay.wrap(child: CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.onClose},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: colors.bg,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text("What's next?",
                        style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                  TextButton(key: const Key('mini_close'), onPressed: widget.onClose, child: const Text('Close')),
                ]),
                CheerLine(
                  colors: colors,
                  goals: goalNames(goals),
                  own: ownWords(provider.thoughts),
                  cheeky: settings.cheekyLines,
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: SelectionArea(child: task == null
                        ? Text('Nothing waiting. Open the app and add one small step.',
                            style: appFont(color: colors.text, fontSize: 17, height: 1.35))
                        : TaskInfo(
                            key: ValueKey(task['id']),
                            task: task,
                            goal: (goal?['name'] ?? '').toString(),
                            colors: colors,
                            lines: 5)),
                  ),
                ),
                if (_doneId != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () {
                        provider.markDone(_doneId!, false);
                        justFinishedIn.value = null;
                        setState(() => _doneId = null);
                      },
                      child: const Text('Done. Undo'),
                    ),
                  ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (task != null)
                    Builder(builder: (inside) => FilledButton(
                      onPressed: () {
                        showDoneBurst(Overlay.maybeOf(inside), still: reduceMotion(inside, settings));
                        final id = task['id'] as String;
                        justFinishedIn.value = task['bucket']?.toString();
                        provider.markDone(id, true);
                        setState(() => _doneId = id);
                      },
                      child: const Text('Done'),
                    )),
                  if (list.length > 1)
                    OutlinedButton(onPressed: () => setState(() => _index++), child: const Text('Another one')),
                  if (task != null && today.any((t) => t['id'] == task['id']))
                    TextButton(
                      onPressed: () => settings.leaveOnList([task['id'] as String]),
                      child: const Text('Not today'),
                    ),
                  if (today.isEmpty && widget.onPlan != null)
                    FilledButton.tonal(onPressed: widget.onPlan, child: const Text('Plan my day')),
                  TextButton(onPressed: widget.onOpenApp, child: const Text('Open app')),
                ]),
              ]),
            ),
          ),
        ),
      ),
    )));
  }
}
