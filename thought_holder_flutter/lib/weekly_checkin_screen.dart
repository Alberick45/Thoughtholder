import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'direction/direction_screen.dart';
import 'settings_service.dart';
import 'thought_provider.dart';
import 'utils/next_action.dart';

/// How often Today suggests a check-in, once a direction is set.
const checkinEvery = Duration(days: 7);

bool checkinDue(SettingsService s, DateTime now) =>
    s.hasDirection && now.difference(DateTime.fromMillisecondsSinceEpoch(s.lastCheckinAt)) >= checkinEvery;

/// Are you still moving towards what you said you want?
class WeeklyCheckinScreen extends StatelessWidget {
  const WeeklyCheckinScreen({super.key});

  Future<void> _addStep(BuildContext context, String project) async {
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
          decoration: const InputDecoration(hintText: 'Something small'),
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final weekAgo = DateTime.now().subtract(checkinEvery).millisecondsSinceEpoch;
    final finished = provider.thoughts.where((t) =>
        (t['trashed'] as num?)?.toInt() != 1 && ((t['done_at'] as num?)?.toInt() ?? 0) >= weekAgo).toList();
    final projects = activeProjects(provider.buckets);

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
        for (final p in projects)
          card([
            strong((p['name'] ?? '').toString()),
            const SizedBox(height: 4),
            Builder(builder: (_) {
              final steps = stepsOf(p['name'], provider.thoughts);
              return small(steps.isEmpty ? 'No next step yet.' : 'Next: ${steps.first['content']}');
            }),
            TextButton(onPressed: () => _addStep(context, (p['name'] ?? '').toString()), child: const Text('Add a step')),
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
