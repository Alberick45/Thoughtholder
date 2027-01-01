import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'direction/direction_screen.dart';
import 'settings_service.dart';
import 'thought_provider.dart';
import 'utils/goals.dart';
import 'widgets/goal_link_dialog.dart';
import 'utils/next_action.dart';
import 'widgets/add_step_dialog.dart';

/// How often Today suggests a check-in, once a direction is set.
const checkinEvery = Duration(days: 7);

bool checkinDue(SettingsService s, DateTime now) =>
    s.hasDirection && now.difference(DateTime.fromMillisecondsSinceEpoch(s.lastCheckinAt)) >= checkinEvery;

Future<void> _chooseGoals(BuildContext context, SettingsService settings, List<Map<String, dynamic>> all) async {
  String key(Map<String, dynamic> b) => (b['name'] ?? '').toString().trim().toLowerCase();
  final names = {for (final b in all) key(b)};
  final picked = <String>{...?settings.goalChoice?.where(names.contains).take(goalsPerDay)};
  final save = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Pick up to 3, most important first'),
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
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    ),
  );
  if (save == true) await settings.setGoalChoice(picked);
}

/// Are you still moving towards what you said you want?
class WeeklyCheckinScreen extends StatelessWidget {
  const WeeklyCheckinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final weekAgo = DateTime.now().subtract(checkinEvery).millisecondsSinceEpoch;
    final finished = provider.thoughts.where((t) =>
        (t['trashed'] as num?)?.toInt() != 1 && ((t['done_at'] as num?)?.toInt() ?? 0) >= weekAgo).toList();
    final all = activeProjects(provider.buckets);
    final chosen = settings.goalChoice;
    final projects = goalBuckets(all, chosen);

    Widget card(List<Widget> children) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        );
    Text small(String s) => Text(s, style: appFont(color: colors.mute, fontSize: 13, height: 1.35));
    Text strong(String s) => Text(s, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700));

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        iconTheme: IconThemeData(color: colors.text),
        title: Text('Check-in', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        card([
          small('What you said you want'),
          const SizedBox(height: 6),
          strong(settings.lifeWant.isEmpty ? 'Not written yet.' : settings.lifeWant),
          if (settings.lifeFuture.isNotEmpty) ...[const SizedBox(height: 6), small('In a few years: ${settings.lifeFuture}')],
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DirectionScreen())),
            child: Text(settings.hasDirection ? 'Change it or add a goal' : 'Set my direction'),
          ),
        ]),
        card([
          strong('${finished.length} finished in the last 7 days'),
          const SizedBox(height: 4),
          small(finished.isEmpty ? 'That is fine. Pick one small step below.' : 'Good. Keep the next one small.'),
        ]),
        if (all.isNotEmpty)
          card([
            strong(chosen == null ? 'Which of these are your goals?' : 'Your goals: ${goalsInOrder(all, chosen).join(', ')}'),
            const SizedBox(height: 4),
            small(chosen == null
                ? 'Every project is listed below until you choose.'
                : 'Each one gets a step on Today.'),
            TextButton(
              key: const Key('checkin_choose_goals'),
              onPressed: () => _chooseGoals(context, settings, all),
              child: const Text('Choose my goals'),
            ),
            if (chosen != null)
              TextButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  if (!await offerGoalIdeas(context, provider, settings, force: true)) {
                    messenger.showSnackBar(const SnackBar(content: Text('No new ideas look like your goals yet.')));
                  }
                },
                child: const Text('Find ideas for my goals'),
              ),
          ]),
        for (final p in projects)
          card([
            strong((p['name'] ?? '').toString()),
            const SizedBox(height: 4),
            Builder(builder: (_) {
              final steps = stepsOf(p['name'], provider.thoughts);
              return small(steps.isEmpty ? 'No next step yet.' : 'Next: ${steps.first['content']}');
            }),
            TextButton(onPressed: () => addGoalStep(context, (p['name'] ?? '').toString()), child: const Text('Add a step')),
          ]),
        FilledButton(
          key: const Key('checkin_done'),
          onPressed: () {
            settings.setCheckedIn(DateTime.now());
            Navigator.of(context).maybePop();
          },
          child: const Text('I have checked in'),
        ),
      ]),
    );
  }
}
