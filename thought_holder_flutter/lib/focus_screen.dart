import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'app_theme.dart';
import 'games/game_widgets.dart';
import 'services/intent_detection_service.dart';
import 'settings_service.dart';
import 'thought_provider.dart';
import 'utils/snooze.dart';
import 'utils/sub_steps.dart';
import 'utils/task_completion.dart';
import 'utils/title_generator.dart';
import 'services/help_topics.dart';
import 'widgets/help_sheet.dart';
import 'widgets/smart_questions_card.dart';
import 'widgets/music_sheet.dart';

/// One task at a time, one small step at a time.
/// Done finishes it, Not now moves it to the back (no penalty), Break it down
/// turns a big task into small steps.
class FocusScreen extends StatefulWidget {
  /// Ids of the tasks to work through, in order.
  final List<String> taskIds;
  /// Opens "Break it down" for the first task straight away.
  final bool breakDownFirst;
  const FocusScreen({super.key, required this.taskIds, this.breakDownFirst = false});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  late List<String> _queue;
  late final int _initialCount;
  int _tasksDone = 0;
  int _stepsDone = 0;
  int _snoozed = 0;
  bool _busy = false;
  final DateTime _started = DateTime.now();

  Timer? _tick;
  Duration? _timerTotal;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _queue = List<String>.of(widget.taskIds);
    _initialCount = _queue.length;
    if (widget.breakDownFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _queue.isEmpty) return;
        final provider = context.read<ThoughtProvider>();
        final task = _task(provider, _queue.first);
        if (task != null) _breakDown(provider, task, AppColors.of(context.read<SettingsService>().theme));
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Map<String, dynamic>? _task(ThoughtProvider p, String id) {
    for (final t in p.thoughts) {
      if (t['id'] == id) return t;
    }
    return null;
  }

  void _startTimer(int? minutes) {
    _tick?.cancel();
    if (minutes == null) {
      setState(() {
        _timerTotal = null;
        _remaining = Duration.zero;
      });
      return;
    }
    setState(() {
      _timerTotal = Duration(minutes: minutes);
      _remaining = _timerTotal!;
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_remaining.inSeconds <= 1) {
        t.cancel();
        setState(() => _remaining = Duration.zero);
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time is up. Keep going if you are on a roll, or take a short break.')),
        );
      } else {
        setState(() => _remaining -= const Duration(seconds: 1));
      }
    });
  }

  Future<void> _finishStepOrTask(ThoughtProvider provider, Map<String, dynamic> task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final id = task['id'] as String;
      final steps = parseSubSteps(task['sub_steps']);
      final idx = currentStepIndex(task['next_sub_step_index'], steps.length);
      final isLastStep = steps.isEmpty || idx >= steps.length - 1;
      if (steps.isNotEmpty) {
        _stepsDone++;
        await provider.updateActionPlan(id, nextSubStepIndex: idx + 1);
      }
      HapticFeedback.lightImpact();
      if (isLastStep) {
        if (!mounted) return;
        await completeMainTask(context, provider, task, showUndo: false);
        if (!mounted) return;
        setState(() {
          _tasksDone++;
          _queue.remove(id);
        });
      } else if (mounted) {
        setState(() {});
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _notNow(Map<String, dynamic> task, AppColors colors) async {
    final settings = context.read<SettingsService>();
    final now = DateTime.now();
    final canReorder = _queue.length >= 2;

    Widget option(BuildContext ctx, IconData icon, String title, String subtitle, Object value) {
      return ListTile(
        leading: Icon(icon, color: colors.gold),
        title: Text(title, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: appFont(color: colors.mute, fontSize: 12)),
        onTap: () => Navigator.pop(ctx, value),
      );
    }

    final choice = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text('Not now is okay', style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('When should it come back? It stays safe on your list.',
                  style: appFont(color: colors.mute, fontSize: 13)),
            ),
            if (canReorder) option(ctx, Icons.low_priority, 'Later this session', 'Move it to the back of this focus', 'later'),
            option(ctx, Icons.schedule, 'In 1 hour', snoozeLabel(snoozeUntil(SnoozeChoice.inOneHour, now), now), SnoozeChoice.inOneHour),
            if (eveningAvailable(now))
              option(ctx, Icons.wb_twilight, 'This evening', snoozeLabel(snoozeUntil(SnoozeChoice.thisEvening, now), now), SnoozeChoice.thisEvening),
            option(ctx, Icons.wb_sunny_outlined, 'Tomorrow morning', snoozeLabel(snoozeUntil(SnoozeChoice.tomorrowMorning, now), now),
                SnoozeChoice.tomorrowMorning),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'later') {
      setState(() => _queue = deferToEnd(_queue, 0));
      return;
    }
    final c = choice as SnoozeChoice;
    final id = task['id'] as String;
    unawaited(settings.snoozeTask(id, snoozeUntil(c, now))); // in-memory update is instant
    if (!mounted) return;
    setState(() {
      _queue.remove(id);
      _snoozed++;
    });
  }

  Future<void> _breakDown(ThoughtProvider provider, Map<String, dynamic> task, AppColors colors) async {
    final id = task['id'] as String;
    final title = TitleGenerator.getIdeaName(task);
    var existing = parseSubSteps(task['sub_steps']);
    // Steps already finished stay put; only the ones still to do can move.
    var doneCount = existing.isEmpty ? 0 : currentStepIndex(task['next_sub_step_index'], existing.length);
    if (doneCount >= existing.length) doneCount = 0; // everything was done: start the list fresh
    if (existing.isEmpty) {
      final d = IntentDetectionService.detect((task['content'] as String?) ?? title);
      existing = IntentDetectionService.defaultSubSteps(d.intentType, (d.action ?? title));
    }
    final doneSteps = existing.take(doneCount).toList();
    final ctrls = existing.skip(doneCount).map((s) => TextEditingController(text: s)).toList();
    if (ctrls.isEmpty) ctrls.add(TextEditingController());

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Break it down', style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Think of it like a recipe. Each step is one thing you can do in two minutes or less. Start with what you would physically do first.',
                  style: appFont(color: colors.mute, fontSize: 13, height: 1.35)),
              const SizedBox(height: 14),
              for (var d = 0; d < doneSteps.length; d++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Icon(Icons.check_circle, size: 28, color: colors.ok),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(doneSteps[d],
                          style: appFont(color: colors.mute, fontSize: 15)
                              .copyWith(decoration: TextDecoration.lineThrough)),
                    ),
                  ]),
                ),
              SmartQuestionsCard(
                text: '${task['content'] ?? ''} $title',
                colors: colors,
                currentSteps: ctrls.map((e) => e.text).toList(),
                onToggle: (step, add) => setSheet(() {
                  if (add) {
                    final empty = ctrls.indexWhere((e) => e.text.trim().isEmpty);
                    if (empty >= 0) {
                      ctrls[empty].text = step;
                    } else if (doneSteps.length + ctrls.length < 8) {
                      ctrls.add(TextEditingController(text: step));
                    }
                  } else {
                    final at = ctrls.indexWhere((e) => e.text.trim().toLowerCase() == step.trim().toLowerCase());
                    if (at >= 0 && ctrls.length > 1) ctrls.removeAt(at).dispose();
                  }
                }),
              ),
              if (ctrls.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Hold and drag the handle to change the order.',
                      style: appFont(color: colors.mute, fontSize: 12)),
                ),
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorder: (from, to) => setSheet(() {
                  final next = reorderList(ctrls, from, to);
                  ctrls
                    ..clear()
                    ..addAll(next);
                }),
                children: [
              for (var i = 0; i < ctrls.length; i++)
                Padding(
                  key: ObjectKey(ctrls[i]),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Tooltip(
                          message: 'Drag to reorder',
                          child: Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: colors.goldBg, shape: BoxShape.circle),
                            child: Stack(alignment: Alignment.center, children: [
                              Icon(Icons.drag_indicator, size: 22, color: colors.gold.withValues(alpha: .35)),
                              Text('${doneSteps.length + i + 1}',
                                  style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.w800, height: 1)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4, left: 2),
                          child: Text(stepQuestion(i, ctrls.length),
                              style: appFont(color: colors.mute, fontSize: 12, height: 1.3)),
                        ),
                        TextField(
                          controller: ctrls[i],
                          onChanged: (_) => setSheet(() {}),
                          style: appFont(color: colors.text, fontSize: 15),
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: 'A tiny step',
                            hintStyle: appFont(color: colors.mute),
                            isDense: true,
                            filled: true,
                            fillColor: colors.bg,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.line)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.line)),
                          ),
                        ),
                        if (stepHint(ctrls[i].text) != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4, left: 2),
                            child: Text(stepHint(ctrls[i].text)!,
                                style: appFont(color: colors.gold, fontSize: 12, height: 1.3)),
                          ),
                      ]),
                    ),
                    IconButton(
                      tooltip: 'Remove step',
                      onPressed: ctrls.length <= 1 ? null : () => setSheet(() => ctrls.removeAt(i)),
                      icon: Icon(Icons.close, size: 18, color: colors.mute),
                    ),
                  ]),
                ),
                ],
              ),
              if (doneSteps.length + ctrls.length < 8)
                TextButton.icon(
                  onPressed: () => setSheet(() => ctrls.add(TextEditingController())),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add a step'),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Save steps')),
                ),
              ),
            ]),
          ),
        );
      }),
    );

    final joined = joinSteps(doneSteps, ctrls.map((c) => c.text).toList());
    for (final c in ctrls) {
      c.dispose();
    }
    if (saved == true && joined.steps.length > doneSteps.length) {
      await provider.updateActionPlan(id,
          subStepsJson: encodeSubSteps(joined.steps), nextSubStepIndex: joined.nextIndex);
    }
  }

  /// One question, one next move: why is it hard, then do the thing that helps.
  Future<void> _stuck(ThoughtProvider provider, Map<String, dynamic> task, AppColors colors) async {
    final pick = await showModalBottomSheet<StuckAdvice>(
      context: context,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text('What is making this hard?',
                  style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Pick the closest one. There is no wrong answer.',
                  style: appFont(color: colors.mute, fontSize: 13)),
            ),
            for (final o in stuckOptions)
              ListTile(
                title: Text(o.label, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
                subtitle: Text(o.advice, style: appFont(color: colors.mute, fontSize: 12, height: 1.3)),
                onTap: () => Navigator.pop(ctx, o),
              ),
          ]),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    if (pick.action == 'timer') {
      _startTimer(5);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('5 minutes. Just start. You can stop when it rings.')));
    } else {
      await _breakDown(provider, task, colors); // 'break' and 'addStep' both open the steps sheet
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);

    // Drop tasks that vanished (deleted, filed elsewhere) so we never show a ghost.
    final settings = context.watch<SettingsService>();
    final live = _queue.where((id) => _task(provider, id) != null && !settings.isSnoozed(id)).toList();
    final task = live.isEmpty ? null : _task(provider, live.first);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        title: const Text('Focus'),
        actions: [
          // Quiet on purpose: music helps some people start. Opens the person's own songs and playlists.
          IconButton(
            tooltip: 'Your music',
            icon: Icon(Icons.music_note_outlined, color: colors.mute.withValues(alpha: .6), size: 20),
            onPressed: () => MusicSheet.show(context, colors),
          ),
          IconButton(
            tooltip: 'Help',
            icon: Icon(Icons.help_outline, color: colors.gold),
            onPressed: () => HelpSheet.show(context, colors: colors, topicId: 'focus'),
          ),
        ],
        leading: IconButton(
          tooltip: 'Finish for now',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: task == null ? _summary(colors) : _focusBody(provider, colors, task, live.length),
          ),
        ),
      ),
    );
  }

  Widget _focusBody(ThoughtProvider provider, AppColors colors, Map<String, dynamic> task, int left) {
    final title = TitleGenerator.getIdeaName(task);
    final content = ((task['content'] as String?) ?? '').trim();
    final steps = parseSubSteps(task['sub_steps']);
    final idx = currentStepIndex(task['next_sub_step_index'], steps.length);
    final hasSteps = steps.isNotEmpty;
    final onLast = !hasSteps || idx >= steps.length - 1;
    final cta = !hasSteps ? 'Done' : (onLast ? 'Finish task' : 'Step done');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        GameCard(
          colors: colors,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${_tasksDone + 1} of $_initialCount',
                    style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Text('$left left', style: appFont(color: colors.mute, fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            SegmentedProgress(total: _initialCount, done: _tasksDone, colors: colors),
          ]),
        ),
        const SizedBox(height: 12),
        _timerRow(colors),
        const SizedBox(height: 12),
        GameCard(
          colors: colors,
          accent: colors.gold,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('RIGHT NOW', style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
            const SizedBox(height: 8),
            Text(hasSteps && idx < steps.length ? steps[idx] : title,
                style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800, height: 1.25)),
            if (hasSteps) ...[
              const SizedBox(height: 8),
              Text('Part of: $title', style: appFont(color: colors.mute, fontSize: 13, height: 1.3)),
            ] else if (content.isNotEmpty && content != title) ...[
              const SizedBox(height: 10),
              Text(content, maxLines: 4, overflow: TextOverflow.ellipsis, style: appFont(color: colors.mute, fontSize: 14, height: 1.35)),
            ],
          ]),
        ),
        if (hasSteps) ...[
          const SizedBox(height: 12),
          GameCard(
            colors: colors,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(children: [
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Icon(
                      i < idx ? Icons.check_circle : (i == idx ? Icons.play_circle_fill : Icons.circle_outlined),
                      size: 22,
                      color: i < idx ? colors.ok : (i == idx ? colors.gold : colors.line),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        steps[i],
                        style: appFont(
                          color: i == idx ? colors.text : colors.mute,
                          fontSize: 14,
                          fontWeight: i == idx ? FontWeight.w700 : FontWeight.w500,
                        ).copyWith(decoration: i < idx ? TextDecoration.lineThrough : null),
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 18),
        SizedBox(
          height: 58,
          child: FilledButton.icon(
            onPressed: _busy ? null : () => _finishStepOrTask(provider, task),
            icon: const Icon(Icons.check_rounded, size: 24),
            label: Text(cta, style: appFont(fontSize: 18, fontWeight: FontWeight.w800, height: 1.1)),
            style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _breakDown(provider, task, colors),
              icon: const Icon(Icons.call_split, size: 18),
              label: Text(hasSteps ? 'Edit steps' : 'Break it down'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _notNow(task, colors),
              icon: const Icon(Icons.skip_next, size: 18),
              label: const Text('Not now'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: () => _stuck(provider, task, colors),
            icon: Icon(Icons.psychology_alt_outlined, size: 18, color: colors.gold),
            label: Text('I am stuck', style: appFont(color: colors.gold, fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ),
        if (!hasSteps)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Feels too big? Break it into small steps and do just the first one.',
                textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 12, height: 1.35)),
          ),
      ],
    );
  }

  Widget _timerRow(AppColors colors) {
    final running = _timerTotal != null;
    Widget chip(String label, int? minutes) {
      final selected = minutes == null ? !running : (running && _timerTotal!.inMinutes == minutes);
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => _startTimer(minutes),
        labelStyle: appFont(color: selected ? colors.gold : colors.mute, fontSize: 12, fontWeight: FontWeight.w700, height: 1.1),
        selectedColor: colors.goldBg,
        backgroundColor: colors.card,
        side: BorderSide(color: selected ? colors.gold.withValues(alpha: .6) : colors.line),
        showCheckmark: false,
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (running)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Icon(Icons.timer_outlined, size: 20, color: _remaining == Duration.zero ? colors.bad : colors.gold),
            const SizedBox(width: 8),
            Text(
              _remaining == Duration.zero ? 'Time is up' : formatClock(_remaining),
              style: appFont(
                color: _remaining == Duration.zero ? colors.bad : colors.text,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ]),
        ),
      Wrap(spacing: 8, runSpacing: 6, children: [
        chip('No timer', null),
        chip('5 min', 5),
        chip('10 min', 10),
        chip('15 min', 15),
        chip('25 min', 25),
      ]),
    ]);
  }

  Widget _summary(AppColors colors) {
    final mins = DateTime.now().difference(_started).inMinutes;
    final did = _tasksDone > 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(did ? Icons.celebration : Icons.inbox_outlined, size: 68, color: did ? colors.gold : colors.mute),
          const SizedBox(height: 16),
          Text(did ? 'Focus session done' : (_snoozed > 0 ? 'All set for now' : 'Nothing to focus on'),
              style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            did
                ? 'You finished $_tasksDone task${_tasksDone == 1 ? '' : 's'}'
                    '${_stepsDone > 0 ? ' and $_stepsDone step${_stepsDone == 1 ? '' : 's'}' : ''}'
                    '${mins > 0 ? ' in $mins min' : ''}. That counts.'
                : (_snoozed > 0
                    ? '$_snoozed task${_snoozed == 1 ? '' : 's'} will come back when you said. Nothing is lost.'
                    : 'Add a Main task from the Library, then come back.'),
            textAlign: TextAlign.center,
            style: appFont(color: colors.mute, fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 22),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Back to Today')),
        ]),
      ),
    );
  }
}
