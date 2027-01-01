import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/goals.dart';
import '../utils/task_completion.dart';
import '../utils/title_generator.dart';
import '../weekly_checkin_screen.dart';
import 'add_step_dialog.dart';
import 'task_peek.dart';

/// One small step for each goal, next to the day's own plan.
class GoalSteps extends StatelessWidget {
  final AppColors colors;
  final List<String> goals;

  /// Already on today's list, so not shown twice.
  final Set<String> onToday;

  const GoalSteps({super.key, required this.colors, required this.goals, this.onToday = const {}});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final now = DateTime.now();
    // The day turns at 4am, as on the rest of Today.
    final shifted = now.subtract(const Duration(hours: 4));
    final dayStart = DateTime(shifted.year, shifted.month, shifted.day, 4).millisecondsSinceEpoch;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('My goals: one step each',
                style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          TextButton(
            key: const Key('goals_open'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WeeklyCheckinScreen())),
            child: const Text('Check-in'),
          ),
        ]),
        for (final goal in goals) _row(context, provider, settings, goal, dayStart),
      ]),
    );
  }

  Widget _row(
      BuildContext context, ThoughtProvider provider, SettingsService settings, String goal, int dayStart) {
    final done = movedToday(goal, provider.thoughts, dayStart, under: settings.goalUnder);
    final step = done
        ? null
        : nextGoalStep(goal, provider.thoughts, (id) => onToday.contains(id) || settings.isSnoozed(id),
            under: settings.goalUnder);
    final text = done
        ? 'Done for today. Well done.'
        : step == null
            ? 'What is the next step?'
            : TitleGenerator.getIdeaName(step);
    return Row(key: Key('goal_row_$goal'), children: [
      step == null
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(done ? Icons.check_circle : Icons.flag_outlined, color: colors.gold),
            )
          : IconButton(
              tooltip: 'Done',
              icon: Icon(Icons.radio_button_unchecked, color: colors.gold),
              onPressed: () => unawaited(completeMainTask(context, provider, step)),
            ),
      Expanded(
        child: InkWell(
          onTap: step == null ? null : () => unawaited(showTaskPeek(context, step)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(goal, style: appFont(color: colors.mute, fontSize: 12)),
              Text(text, style: appFont(color: colors.text, fontSize: 14, height: 1.3)),
            ]),
          ),
        ),
      ),
      TextButton(onPressed: () => unawaited(addGoalStep(context, goal)), child: const Text('Add step')),
    ]);
  }
}
