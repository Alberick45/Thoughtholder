import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings/notifications_group.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/next_action.dart';
import '../utils/bucket_kind.dart';

const maxGoals = 3;
const _reserved = {'main', 'sides', 'raw'};

/// A short setup, one question at a time, that ends with something to do.
/// Long-term answers stay in settings on this device. Each goal becomes a
/// Project and each first step an idea inside it. Every question can be skipped.
class DirectionScreen extends StatefulWidget {
  const DirectionScreen({super.key});

  @override
  State<DirectionScreen> createState() => _DirectionScreenState();
}

class _DirectionScreenState extends State<DirectionScreen> {
  late final SettingsService _settings = context.read<SettingsService>();
  late final _want = TextEditingController(text: _settings.lifeWant);
  late final _future = TextEditingController(text: _settings.lifeFuture);
  final _goals = List.generate(maxGoals, (_) => TextEditingController());
  final _steps = List.generate(maxGoals, (_) => TextEditingController());
  int _page = 0;
  bool _saving = false;
  String? _first; // the step to start with, shown on the last page
  String? _reminderNote;

  static const _lastQuestion = 4;

  @override
  void dispose() {
    for (final c in [_want, _future, ..._goals, ..._steps]) {
      c.dispose();
    }
    super.dispose();
  }

  List<int> get _named => [for (var i = 0; i < maxGoals; i++) if (_goals[i].text.trim().isNotEmpty) i];

  /// One tap: a 9:00 reminder of the next step. Never lowers what is already on.
  Future<void> _remindAtNine() async {
    if (Platform.isAndroid && !(await Permission.notification.request()).isGranted) {
      if (mounted) setState(() => _reminderNote = 'Notifications are off for this app. Turn them on in your phone settings.');
      return;
    }
    final times = [..._settings.startHereTimes];
    times.isEmpty ? times.add('09:00') : times[0] = '09:00';
    await _settings.setStartHereTimes(times);
    if (_settings.startHereFrequency == 'off') await _settings.setStartHereFrequency('once');
    if (mounted) setState(() => _reminderNote = 'Done. You will be reminded at 9:00 each morning.');
  }

  Future<void> _save() async {
    final provider = context.read<ThoughtProvider>();
    final want = _want.text.trim(), future = _future.text.trim();
    // Only a real change is stamped, so a blank run here never beats another device.
    if (want != _settings.lifeWant || future != _settings.lifeFuture) {
      await _settings.setDirection(want: want, future: future);
    }
    await _settings.dismissDirection(); // setup was done, stop offering it
    final hadProjects = activeProjects(provider.buckets).isNotEmpty;
    final added = <String>[];
    for (final i in _named) {
      var name = _goals[i].text.trim();
      if (_reserved.contains(name.toLowerCase())) name = 'Goal: $name';
      final bucket = await provider.addBucket(name, icon: 'folder', kind: BucketKinds.project);
      added.add(name);
      final step = _steps[i].text.trim();
      if (step.isNotEmpty) {
        await provider.addThought(step, 'thought', bucket: bucket);
        _first ??= step;
      }
    }
    // With older projects around and no choice yet, the check-in asks instead.
    final chosen = _settings.goalChoice;
    if (added.isNotEmpty && (chosen != null || !hadProjects)) {
      await _settings.setGoalChoice({...?chosen, ...added});
    }
  }

  Future<void> _next() async {
    if (_saving) return;
    var page = _page + 1;
    if (page == 4 && _named.isEmpty) page = 5; // no goals, no first steps to ask for
    if (page > _lastQuestion) {
      _saving = true;
      try {
        await _save();
      } finally {
        _saving = false;
      }
    }
    if (mounted) setState(() => _page = page);
  }

  Widget _field(AppColors colors, TextEditingController c, String hint, {int lines = 1, Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: key,
          controller: c,
          minLines: lines,
          maxLines: lines + 2,
          style: appFont(color: colors.text, fontSize: 16),
          decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final (title, body, fields) = switch (_page) {
      0 => (
          'Know what to do next',
          'A few short questions. At the end you have one small thing to start on. Skip anything you like.',
          <Widget>[],
        ),
      1 => (
          'What do you want in life?',
          'Rough words are fine. This stays on this device.',
          [_field(colors, _want, 'For example: to be free with my time and look after my family', lines: 3, key: const Key('direction_want'))],
        ),
      2 => (
          'Where do you see yourself in a few years?',
          'Your long-term picture.',
          [_field(colors, _future, 'For example: running my own business', lines: 3, key: const Key('direction_future'))],
        ),
      3 => (
          'What will you work on in the next few months?',
          'Up to $maxGoals goals. One is enough.',
          [for (var i = 0; i < maxGoals; i++) _field(colors, _goals[i], 'Goal ${i + 1}', key: Key('direction_goal_$i'))],
        ),
      4 => (
          'What is the first small step?',
          'Something you could do today in a few minutes.',
          [
            for (final i in _named) ...[
              Text(_goals[i].text.trim(), style: appFont(color: colors.gold, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              _field(colors, _steps[i], 'First step', key: Key('direction_step_$i')),
            ],
          ],
        ),
      _ => (
          _first == null ? 'You are set' : 'Do this next',
          _first ?? 'Add a goal or a task whenever you are ready. Today will show what to do.',
          <Widget>[
            if (_reminderNote == null)
              OutlinedButton.icon(
                key: const Key('direction_remind'),
                onPressed: _remindAtNine,
                icon: const Icon(Icons.notifications_none_outlined),
                label: const Text('Remind me every morning at 9'),
              )
            else
              Text(_reminderNote!, style: appFont(color: colors.gold, fontSize: 14)),
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsGroupScreen())),
              child: const Text('Other reminder choices'),
            ),
          ],
        ),
    };
    final end = _page > _lastQuestion;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(children: [
              Row(children: [
                if (_page > 0 && !end)
                  TextButton(onPressed: () => setState(() => _page--), child: const Text('Back')),
                const Spacer(),
                if (!end) TextButton(key: const Key('direction_skip'), onPressed: () => Navigator.pop(context), child: const Text('Not now')),
              ]),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(24, 24, 24, 12), children: [
                  Text(title, style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
                  const SizedBox(height: 10),
                  Text(body, style: appFont(color: colors.mute, fontSize: 15, height: 1.4)),
                  const SizedBox(height: 20),
                  ...fields,
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    key: const Key('direction_next'),
                    onPressed: end ? () => Navigator.pop(context) : _next,
                    child: Text(end ? 'Go to Today' : 'Next'),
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
