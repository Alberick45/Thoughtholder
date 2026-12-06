import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../focus_screen.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/title_generator.dart';
import 'game_widgets.dart';
import 'mind_sfx.dart';

const _tint = Color(0xFF66BB6A);

/// How many tasks a sprint asks for at a level: 2 at first, one more every two levels, up to 6.
int sprintGoal(int level) => min(6, 2 + (max(1, level) - 1) ~/ 2);

/// A game made of your own real tasks: pick the sprint's tasks, do them in
/// Focus mode, clear them all to level up. It needs no hearts, because the
/// real work is the point.
class TaskSprintScreen extends StatefulWidget {
  const TaskSprintScreen({super.key});
  @override
  State<TaskSprintScreen> createState() => _TaskSprintScreenState();
}

class _TaskSprintScreenState extends State<TaskSprintScreen> {
  final Set<String> _picked = {};
  String _result = '';

  Future<void> _start(ThoughtProvider p, SettingsService settings) async {
    final ids = _picked.toList();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => FocusScreen(taskIds: ids)));
    if (!mounted) return;
    await p.loadThoughts();
    final done = ids.where((id) {
      for (final t in p.thoughts) {
        if (t['id'] == id) return (t['done'] as num?)?.toInt() == 1;
      }
      return true; // it left the list, so it was dealt with
    }).length;
    if (!mounted) return;
    if (done == 0) {
      setState(() => _result = 'No tasks finished this time. That is okay. Try a smaller pick.');
      return;
    }
    await settings.recordGameScore('task_sprint', done);
    final cleared = done >= ids.length;
    if (cleared) {
      playMindSfx(context, MindSfx.win);
      await settings.setGameLevel('task_sprint', settings.gameLevel('task_sprint') + 1);
    }
    // Real work pays in hearts: a cleared sprint is a whole heart, a part-done one is half.
    final paid = await settings.earnSprintHalves(cleared ? 2 : 1);
    if (!mounted) return;
    final heartNote = paid == 0 ? '' : (paid == 1 ? ' +half a heart.' : ' +1 heart.');
    setState(() {
      _picked.clear();
      _result = cleared
          ? 'Sprint cleared! $done done. Level ${settings.gameLevel('task_sprint')} unlocked.$heartNote'
          : '$done of ${ids.length} done. Finish them all to level up.$heartNote';
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final p = context.watch<ThoughtProvider>();
    final level = settings.gameLevel('task_sprint');
    final tasks = p.sortedThoughts.where((t) => (t['done'] as num?)?.toInt() != 1).take(40).toList();
    final goal = min(sprintGoal(level), max(1, tasks.length));
    final ready = _picked.length == goal;
    return Scaffold(
      appBar: AppBar(title: const Text('Task Sprint')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), children: [
                  Row(children: [
                    Tag('Level $level', color: _tint),
                    const SizedBox(width: 8),
                    Tag('Pick $goal task${goal == 1 ? '' : 's'}', color: colors.mute),
                  ]),
                  const SizedBox(height: 10),
                  Text('Do real tasks, level up',
                      style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'Choose the tasks for this sprint. Focus mode takes you through them one small step at a time. Finish them all to clear the level. Harder levels ask for more tasks.',
                    style: appFont(color: colors.mute, fontSize: 14, height: 1.45),
                  ),
                  if (_result.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(_result, style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
                    ),
                  const SizedBox(height: 14),
                  if (tasks.isEmpty)
                    Text('You have no open tasks. Capture an idea, sort it, then come back.',
                        style: appFont(color: colors.mute)),
                  for (final t in tasks)
                    Builder(builder: (_) {
                      final id = t['id'] as String;
                      final on = _picked.contains(id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: on ? _tint.withValues(alpha: .16) : colors.card,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() {
                              if (on) {
                                _picked.remove(id);
                              } else if (_picked.length < goal) {
                                _picked.add(id);
                              }
                            }),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: on ? _tint : colors.line, width: on ? 1.6 : 1),
                              ),
                              child: Row(children: [
                                Icon(on ? Icons.check_circle : Icons.radio_button_unchecked,
                                    color: on ? _tint : colors.mute),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(TitleGenerator.getIdeaName(t),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w600)),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      );
                    }),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: ready ? () => _start(p, settings) : null,
                    icon: const Icon(Icons.bolt_rounded),
                    label: Text(ready ? 'Start sprint' : 'Pick ${goal - _picked.length} more',
                        style: appFont(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
