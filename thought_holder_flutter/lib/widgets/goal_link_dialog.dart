import 'package:flutter/material.dart';

import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/goals.dart';
import '../utils/title_generator.dart';

/// "Maybe later" waits this long before asking again.
const goalAskEvery = Duration(days: 3);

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
