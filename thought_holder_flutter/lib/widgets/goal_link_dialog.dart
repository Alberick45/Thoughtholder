import 'package:flutter/material.dart';

import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/goals.dart';
import '../utils/next_action.dart';
import '../utils/title_generator.dart';

/// "Maybe later" waits this long before asking again.
const goalAskEvery = Duration(days: 3);

/// Lets the person pick up to three goals from their projects.
Future<void> chooseGoals(BuildContext context, SettingsService settings, List<Map<String, dynamic>> all) async {
  String key(Map<String, dynamic> b) => (b['name'] ?? '').toString().trim().toLowerCase();
  final names = {for (final b in all) key(b)};
  final picked = <String>{...?settings.goalChoice?.where(names.contains).take(goalsPerDay)};
  final save = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('What are your goals? Pick up to 3, most important first'),
        content: SizedBox(
          width: 360,
          child: ListView(shrinkWrap: true, children: [
            for (final b in all)
              CheckboxListTile(
                title: Text((b['name'] ?? '').toString()),
                subtitle: picked.contains(key(b)) ? Text('Goal ${picked.toList().indexOf(key(b)) + 1}') : null,
                value: picked.contains(key(b)),
                onChanged: picked.length >= goalsPerDay && !picked.contains(key(b))
                    ? null
                    : (on) => setState(() => on == true ? picked.add(key(b)) : picked.remove(key(b))),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    ),
  );
  if (save == true) await settings.setGoalChoice(picked);
}

/// "Does this project help a goal?", one at a time. Stops at Later or after [max].
Future<void> askProjectGoals(BuildContext context, ThoughtProvider provider, SettingsService settings,
    {int max = 5}) async {
  for (var i = 0; i < max && context.mounted; i++) {
    final goals = goalsInOrder(provider.buckets, settings.goalChoice);
    final project = projectToAsk(provider.buckets, goals, settings.goalUnder);
    if (project == null) return;
    final sample = stepsOf(project, provider.thoughts).firstOrNull;
    final answer = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Does "$project" help one of your goals?'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (sample != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('For example: ${TitleGenerator.getIdeaName(sample)}',
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            for (final goal in goals)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton(onPressed: () => Navigator.pop(context, goal), child: Text('Yes, $goal')),
              ),
            OutlinedButton(onPressed: () => Navigator.pop(context, ''), child: const Text('No')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later'))],
      ),
    );
    if (answer == null) return;
    await settings.setGoalUnder(project, answer);
  }
}

/// The occasional popup: pick goals, then which projects help them, then ideas
/// that look like them. One kind per visit, and not again for a few days.
Future<void> offerGoalQuestions(BuildContext context, ThoughtProvider provider, SettingsService settings) async {
  final now = DateTime.now();
  if (now.millisecondsSinceEpoch - settings.goalAskedAt < goalAskEvery.inMilliseconds) return;
  final projects = activeProjects(provider.buckets);
  final goals = goalsInOrder(provider.buckets, settings.goalChoice);
  if (goals.isEmpty) {
    if (projects.isEmpty) return;
    await settings.noteGoalAsked(now);
    if (!context.mounted) return;
    await chooseGoals(context, settings, projects);
    if (context.mounted) await askProjectGoals(context, provider, settings);
  } else if (projectToAsk(provider.buckets, goals, settings.goalUnder) != null) {
    await settings.noteGoalAsked(now);
    if (context.mounted) await askProjectGoals(context, provider, settings);
  } else {
    await offerGoalIdeas(context, provider, settings);
  }
}

/// Now and then: "these look like your goal". Linking moves nothing.
/// With [force] it asks even if it asked recently. Returns false if it had nothing to show.
Future<bool> offerGoalIdeas(
  BuildContext context,
  ThoughtProvider provider,
  SettingsService settings, {
  bool force = false,
}) async {
  final now = DateTime.now();
  if (!force && now.millisecondsSinceEpoch - settings.goalAskedAt < goalAskEvery.inMilliseconds) return false;
  final found = looksLikeGoal(goalsInOrder(provider.buckets, settings.goalChoice), provider.thoughts,
      skip: settings.goalNotThese);
  if (found == null) return false;
  await settings.noteGoalAsked(now);
  if (!context.mounted) return false;

  final picked = {for (final t in found.ideas) '${t['id']}'};
  final add = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('These look like "${found.goal}"'),
        content: SizedBox(
          width: 360,
          child: ListView(shrinkWrap: true, children: [
            for (final t in found.ideas)
              CheckboxListTile(
                title: Text(TitleGenerator.getIdeaName(t), maxLines: 2, overflow: TextOverflow.ellipsis),
                value: picked.contains('${t['id']}'),
                onChanged: (on) =>
                    setState(() => on == true ? picked.add('${t['id']}') : picked.remove('${t['id']}')),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Maybe later')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add to goal')),
        ],
      ),
    ),
  );
  if (add != true) return true;
  // Unticked ones are not offered again.
  await settings.noteGoalNotThese([
    for (final t in found.ideas)
      if (!picked.contains('${t['id']}')) '${t['id']}',
  ]);
  for (final id in picked) {
    await provider.setProjectId(id, found.goal);
  }
  return true;
}
