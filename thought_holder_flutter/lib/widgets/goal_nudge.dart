import 'dart:async';

import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../games/game_widgets.dart';
import '../utils/next_action.dart';
import '../utils/task_completion.dart';
import '../utils/title_generator.dart';
import 'add_step_dialog.dart';
import 'task_peek.dart';

/// Goals the person said "Not now" to, until the app is restarted.
final ValueNotifier<Set<String>> _hidden = ValueNotifier(const {});

/// Keeps a goal moving: "Done. What's next?" after finishing a step, or a
/// question when a goal has no step at all. Never more than one card.
class GoalNudge extends StatelessWidget {
  final AppColors colors;
  final List<Map<String, dynamic>> thoughts;
  final List<Map<String, dynamic>> buckets;
  final bool Function(String id) isSnoozed;
  const GoalNudge(
      {super.key, required this.colors, required this.thoughts, required this.buckets, required this.isSnoozed});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([justFinishedIn, _hidden]),
      builder: (context, _) {
        final finished = projectNamed(buckets, justFinishedIn.value);
        if (finished != null) {
          final name = (finished['name'] ?? '').toString();
          final next = stepsOf(name, thoughts).where((t) => !isSnoozed('${t['id']}')).firstOrNull;
          if (next != null) {
            return _card("Done. What's next for $name?", TitleGenerator.getIdeaName(next), 'Show me',
                () => unawaited(showTaskPeek(context, next)), () => justFinishedIn.value = null);
          }
          if (stepsOf(name, thoughts).isEmpty) {
            return _card("Done. What's next for $name?", null, 'Add a step',
                () => unawaited(addGoalStep(context, name)), () => justFinishedIn.value = null);
          }
        }
        final empty = projectNeedingStep(thoughts, buckets, skip: _hidden.value);
        if (empty == null) return const SizedBox.shrink();
        return _card('What is the next move for $empty?', null, 'Add a step',
            () => unawaited(addGoalStep(context, empty)), () => _hidden.value = {..._hidden.value, empty});
      },
    );
  }

  Widget _card(String title, String? detail, String action, VoidCallback onTap, VoidCallback onDismiss) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        colors: colors,
        accent: colors.gold,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w800, height: 1.3)),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(detail, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: appFont(color: colors.mute, fontSize: 14, height: 1.3)),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: onTap, child: Text(action)),
            TextButton(onPressed: onDismiss, child: const Text('Not now')),
          ]),
        ]),
      ),
    );
  }
}
