import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_theme.dart';
import 'games/game_widgets.dart';
import 'desktop_manager.dart';
import 'focus_screen.dart';


import 'services/achievement_service.dart';
import 'services/daily_quests.dart';
import 'navigation_service.dart';
import 'services/economy_config.dart';
import 'now_screen.dart';
import 'services/gamification_service.dart';
import 'settings_service.dart';
import 'thought_provider.dart';
import 'direction/direction_screen.dart';
import 'utils/my_words.dart';
import 'utils/next_action.dart';
import 'utils/today_list.dart';
import 'widgets/cheer_line.dart';
import 'widgets/goal_nudge.dart';
import 'weekly_checkin_screen.dart';
import 'utils/repeat_rule.dart';
import 'utils/today_plan.dart';
import 'utils/do_next_picker.dart';
import 'utils/snooze.dart';
import 'utils/sub_steps.dart';
import 'utils/task_completion.dart';
import 'widgets/main_picker_sheet.dart';
import 'widgets/plan_day_sheet.dart';
import 'widgets/task_peek.dart';
import 'widgets/more_text.dart';
import 'widgets/task_info.dart';

/// Home. Answers one question: "what do I do next?"
/// Shows today's Main tasks as a short checklist with measurable progress,
/// plus the two easiest ways to move forward: capture a thought or sort a few.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  bool _isDone(Map<String, dynamic> t) =>
      (t['done'] as num?)?.toInt() == 1 || t['status'] == 'completed';

  bool _finishedToday(Map<String, dynamic> t) {
    final at = (t['done_at'] as num?)?.toInt();
    return at != null && DateUtils.isSameDay(DateTime.fromMillisecondsSinceEpoch(at), DateTime.now());
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'Still up?';
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _date() {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final n = DateTime.now();
    return '${days[n.weekday - 1]}, ${n.day} ${months[n.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final game = context.watch<GamificationService>();
    final nav = context.read<NavigationNotifier>();
    final colors = AppColors.of(settings.theme);

    // Today holds only what was chosen for today; older plans are asked about.
    final marks = settings.todayMarks;
    final now = DateTime.now();
    final all = todayRows(provider.thoughts, marks, now);
    final open = all.where((t) => !_isDone(t)).toList();
    final asking = [
      for (final t in tasksInState(provider.thoughts, marks, TodayState.ask, now))
        if (!settings.isSnoozed(t['id'])) t,
    ];
    final listed = [
      for (final t in tasksInState(provider.thoughts, marks, TodayState.listed, now))
        if (!settings.isSnoozed(t['id'])) t,
    ];
    final active = open.where((t) => !settings.isSnoozed(t['id'])).toList();
    // The task you chose to start with goes first.
    final pinned = settings.startHereTaskId;
    final pinIndex = pinned == null ? -1 : active.indexWhere((t) => t['id'] == pinned);
    if (pinIndex > 0) active.insert(0, active.removeAt(pinIndex));
    // Only the first few are shown at once; the rest wait under "Also on Main".
    final plan = planToday(active);
    final focus = plan.focus;
    final later = open.where((t) => settings.isSnoozed(t['id'])).toList();
    // Only today's: older finished tasks stay under Library > Browse > Finished.
    final done = all.where((t) => _isDone(t) && _finishedToday(t)).toList();
    final unsorted = provider.unsortedThoughts.length;
    final openIds = {for (final t in open) t['id']};
    final goalSteps = [
      for (final t in projectNextSteps(provider.thoughts, provider.buckets, isSnoozed: settings.isSnoozed))
        if (!openIds.contains(t['id'])) t,
    ];
    // Start focus on Main; with nothing there, on the next steps of the goals.
    final startOn = focus.isNotEmpty ? focus : goalSteps;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(_greeting(),
                          style: appFont(color: colors.text, fontSize: 26, fontWeight: FontWeight.w800, height: 1.1)),
                    ),
                    if (DesktopManager.isDesktop)
                      TextButton.icon(
                        onPressed: DesktopManager.instance.showMini,
                        style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        icon: const Icon(Icons.picture_in_picture_alt, size: 18),
                        label: const Text('Small window'),
                      ),
                  ]),
                  const SizedBox(height: 2),
                  Text(_date(), style: appFont(color: colors.mute, fontSize: 14)),
                  const SizedBox(height: 4),
                  CheerLine(
                    colors: colors,
                    goals: goalNames(provider.buckets),
                    own: ownWords(provider.thoughts),
                    cheeky: settings.cheekyLines,
                    onOpen: startOn.isEmpty ? null : () => unawaited(showTaskPeek(context, startOn.first)),
                  ),
                ]),
              ),
              _progressCard(colors, game, open.length + done.length, done.length, open),
              if (asking.isNotEmpty) _askCard(context, provider, settings, colors, asking),
              if (active.isEmpty && done.isEmpty && provider.thoughts.isNotEmpty)
                _FreshDay(
                  colors: colors,
                  thoughts: provider.thoughts,
                  buckets: provider.buckets,
                  skip: {for (final t in asking) '${t['id']}', for (final t in open) '${t['id']}'},
                  isSnoozed: settings.isSnoozed,
                  onPick: (t) async {
                    final id = t['id'] as String;
                    if (movesToMain(t)) await provider.fileThought(id, 'Main');
                    await settings.addToToday([id]);
                    await settings.setStartHereTask(id);
                  },
                ),
              GoalNudge(
                  colors: colors, thoughts: provider.thoughts, buckets: provider.buckets, isSnoozed: settings.isSnoozed),
              if (checkinDue(settings, DateTime.now()))
                _prompt(colors, 'Time for your weekly check-in', 'Check in',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WeeklyCheckinScreen())))
              else if (!settings.hasDirection && !settings.directionDismissed)
                _prompt(colors, 'Where are you heading? Answer a few questions and Today will suggest what to do next.',
                    'Set my direction',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DirectionScreen())),
                    onDismiss: settings.dismissDirection),
              if (startOn.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FocusScreen(taskIds: [for (final t in startOn) t['id'] as String]),
                        ),
                      ),
                      icon: const Icon(Icons.center_focus_strong, size: 22),
                      label: Text(
                        startOn.length == 1 ? 'Start focus' : 'Start focus (${startOn.length} tasks)',
                        style: appFont(fontSize: 17, fontWeight: FontWeight.w800, height: 1.1),
                      ),
                      style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    ),
                  ),
                ),
              if (settings.labsEnabled) const _QuestsCard(),
              if (goalSteps.isNotEmpty) ...[
                SectionTitle('Next for your goals', colors: colors),
                for (final t in goalSteps) _taskTile(context, provider, colors, t),
              ],
              if (open.isEmpty && done.isEmpty)
                _emptyMain(context, colors, nav)
              else ...[
                _DoNextSection(
                  colors: colors,
                  active: active,
                  focus: focus,
                  rest: plan.rest,
                  openEmpty: open.isEmpty,
                  isBackAgain: (id) => settings.isBackAgain(id),
                  onStartHere: (id) {
                    unawaited(settings.setStartHereTask(id));
                    unawaited(showTaskPeek(context, active.firstWhere((t) => t['id'] == id)));
                  },
                  buildTask: (t, {required bool highlight, required bool backAgain, VoidCallback? onStartHere}) =>
                      _taskTile(context, provider, colors, t,
                          highlight: highlight, backAgain: backAgain, onStartHere: onStartHere),
                ),
                Wrap(
                  alignment: WrapAlignment.start,
                  children: [
                    TextButton.icon(
                      onPressed: () => unawaited(showPlanMyDay(context)),
                      icon: const Icon(Icons.edit_note, size: 20),
                      label: const Text('Plan my day'),
                    ),
                    TextButton.icon(
                      onPressed: () => showMainPicker(context),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add from my ideas'),
                    ),
                    // Always there so nothing jumps; usable once there is more than one task.
                    TextButton.icon(
                      onPressed: active.length > 1 ? () => _moveRestToLater(context, settings, active) : null,
                      icon: const Icon(Icons.schedule, size: 18),
                      label: const Text('Too much? Keep the first, move the rest'),
                    ),
                  ],
                ),
                if (later.isNotEmpty) ...[
                  SectionTitle('Later', colors: colors, trailing: '${later.length}'),
                  for (final t in later) _laterTile(context, settings, colors, t),
                ],
                if (done.isNotEmpty)
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                    childrenPadding: EdgeInsets.zero,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text('Done today (${done.length})',
                        style: appFont(color: colors.mute, fontSize: 14, fontWeight: FontWeight.w700)),
                    children: [for (final t in done) _taskTile(context, provider, colors, t, done: true)],
                  ),
              ],
              if (listed.isNotEmpty)
                _AlsoOnMain(
                  colors: colors,
                  count: listed.length,
                  label: 'On your list, not today',
                  children: [for (final t in listed) _listTile(settings, colors, t)],
                ),
              SectionTitle('Quick moves', colors: colors),
              Row(children: [
                Expanded(
                  child: _move(
                    colors,
                    icon: Icons.bolt_outlined,
                    title: 'Now',
                    subtitle: 'What fits this moment',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NowScreen())),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _move(
                    colors,
                    icon: Icons.mic,
                    title: 'Capture',
                    subtitle: 'Get it out of your head',
                    onTap: nav.goToCapture,
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _move(
                    colors,
                    icon: Icons.swap_vert_circle_outlined,
                    title: 'Sort $unsorted',
                    subtitle: unsorted == 0
                        ? 'Nothing waiting'
                        : 'Earn +${EconomyConfig.sortBatchReward} coins at ${EconomyConfig.sortBatchSize}',
                    onTap: () => nav.goToStream(subTab: 'unsorted'),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(child: SizedBox()),
              ]),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () { nav.setMainTab(NavigationNotifier.tabLibrary); nav.goToStream(subTab: 'done'); },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('See completed'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _progressCard(AppColors colors, GamificationService game, int total, int doneCount, List<Map<String, dynamic>> open) {
    final frac = total == 0 ? 0.0 : doneCount / total;
    final String headline;
    final String sub;
    if (total == 0) {
      headline = 'Nothing planned yet';
      sub = 'One thing that moves a goal is a good day. Up to three is plenty.';
    } else if (doneCount == total) {
      headline = 'All done';
      sub = 'Everything on Main is finished. Well done.';
    } else {
      final left = total - doneCount;
      headline = '$doneCount of $total done';
      sub = left == 1 ? 'One to go.' : '$left to go. One at a time.';
    }
    return GameCard(
      colors: colors,
      accent: colors.gold,
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        Row(children: [
          SizedBox(
            width: 76,
            height: 76,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: frac,
                  strokeWidth: 7,
                  backgroundColor: colors.line,
                  valueColor: AlwaysStoppedAnimation(frac >= 1 ? colors.ok : colors.gold),
                ),
              ),
              Text('${(frac * 100).round()}%',
                  style: appFont(color: colors.text, fontSize: 17, fontWeight: FontWeight.w800, height: 1)),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(headline, style: appFont(color: colors.text, fontSize: 21, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 4),
              Text(sub, style: appFont(color: colors.mute, fontSize: 13, height: 1.3)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: StatPill(
              colors: colors,
              icon: Icons.local_fire_department,
              value: '${game.streak}',
              label: 'Day streak',
              tint: const Color(0xFFFF7043),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: StatPill(colors: colors, icon: Icons.monetization_on, value: '${game.coinBalance}', label: 'Coins')),
          const SizedBox(width: 10),
          Expanded(
            child: StatPill(
              colors: colors,
              icon: Icons.bolt,
              value: 'Lv ${game.level}',
              label: '${math.max(0, game.nextLevelTargetXp - game.currentLevelXp)} XP to go',
              tint: const Color(0xFF4FC3F7),
            ),
          ),
        ]),
      ]),
    );
  }

  /// One tap when the day fell apart: the first task stays, the rest return tomorrow morning.
  /// Undo puts them all back.
  void _moveRestToLater(BuildContext context, SettingsService settings, List<Map<String, dynamic>> active) {
    final ids = restToSnooze([for (final t in active) t['id'].toString()]);
    if (ids.isEmpty) return;
    final until = restReturnTime(DateTime.now());
    for (final id in ids) {
      unawaited(settings.snoozeTask(id, until));
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${ids.length} moved to later. They come back ${snoozeLabel(until, DateTime.now())}.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            for (final id in ids) {
              unawaited(settings.unsnoozeTask(id));
            }
          },
        ),
      ));
  }

  Widget _taskTile(BuildContext context, ThoughtProvider provider, AppColors colors, Map<String, dynamic> t,
      {bool highlight = false, bool done = false, bool backAgain = false, VoidCallback? onStartHere}) {
    final title = fullText(t);
    final steps = parseSubSteps(t['sub_steps']);
    final stepsDone = currentStepIndex(t['next_sub_step_index'], steps.length);
    final marked = context.read<SettingsService>().todayMarks.containsKey('${t['id']}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GameCard(
        colors: colors,
        accent: highlight ? colors.gold : null,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(children: [
          IconButton(
            tooltip: done ? 'Mark not done' : 'Mark done',
            iconSize: 30,
            onPressed: done ? () => provider.markDone(t['id'], false) : () => completeMainTask(context, provider, t),
            icon: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? colors.ok : colors.gold),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => unawaited(showTaskPeek(context, t)),
              child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MoreText(
                title,
                style: appFont(
                  color: done ? colors.mute : colors.text,
                  fontSize: highlight ? 17 : 15,
                  fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                  height: 1.3,
                ).copyWith(decoration: done ? TextDecoration.lineThrough : null),
              ),
                // A repeating task says so, so it never comes back as a surprise.
                if (repeatLabel(repeatOf(t['recurrence'] as String?)) case final String label)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.repeat, size: 13, color: colors.mute),
                      const SizedBox(width: 4),
                      Text(done ? '$label. Back ${repeatOf(t['recurrence'] as String?) == Repeat.weekly ? 'next week' : 'tomorrow'}' : label,
                          style: appFont(color: colors.mute, fontSize: 12, height: 1.2)),
                    ]),
                  ),
                if (steps.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      stepsDone >= steps.length ? 'All ${steps.length} steps done' : 'Step ${stepsDone + 1} of ${steps.length}',
                      style: appFont(color: colors.mute, fontSize: 12, height: 1.2),
                    ),
                  ),
              ]),
              ),
            ),
          ),
          // Main tasks can be taken off today; goal steps are only suggestions.
          if (!done && (marked || (t['bucket'] ?? '').toString().trim().toLowerCase() == 'main'))
            IconButton(
              tooltip: 'Not today',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close, size: 18, color: colors.mute),
              onPressed: () {
                final settings = context.read<SettingsService>();
                unawaited(settings.leaveOnList([t['id'] as String]));
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    content: const Text('Off today. Still on your list.'),
                    action: SnackBarAction(label: 'Undo', onPressed: () => settings.addToToday([t['id'] as String])),
                  ));
              },
            ),
          if (backAgain)
            // It used to be a plain label that nothing could clear. One tap now says "seen it".
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Tooltip(
                message: 'Tap to clear this label',
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    final settings = context.read<SettingsService>();
                    unawaited(settings.unsnoozeTask(t['id']));
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(content: Text('Cleared. It is a normal task again.')));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Tag('Back again', color: colors.ok),
                      const SizedBox(width: 4),
                      Icon(Icons.close, size: 16, color: colors.mute),
                    ]),
                  ),
                ),
              ),
            )
          else if (highlight)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(onTap: () => unawaited(showTaskPeek(context, t)), child: Tag('Start here', color: colors.gold)),
            )
          else if (onStartHere != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton(
                onPressed: onStartHere,
                child: Text('Start here', style: appFont(color: colors.gold, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      ),
    );
  }

  /// "Did you do this?" for what was planned on an earlier day.
  Widget _askCard(BuildContext context, ThoughtProvider provider, SettingsService settings, AppColors colors,
      List<Map<String, dynamic>> asking) {
    const shown = 3;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        colors: colors,
        accent: colors.gold,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('You planned ${asking.length == 1 ? 'this' : 'these'} before. Did you do ${asking.length == 1 ? 'it' : 'them'}?',
              style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800, height: 1.25)),
          for (final t in asking.take(shown)) ...[
            const SizedBox(height: 12),
            MoreText(fullText(t),
                lines: 2, style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.3)),
            Wrap(spacing: 8, children: [
              FilledButton.tonal(onPressed: () => settings.addToToday([t['id'] as String]), child: const Text('Today')),
              OutlinedButton(onPressed: () => completeMainTask(context, provider, t), child: const Text('I did it')),
              TextButton(onPressed: () => settings.leaveOnList([t['id'] as String]), child: const Text('Later')),
            ]),
          ],
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => settings.leaveOnList([for (final t in asking) t['id'] as String]),
            child: Text(asking.length > shown
                ? 'Put all ${asking.length} on my list and start fresh'
                : 'Start fresh: keep on my list'),
          ),
        ]),
      ),
    );
  }

  Widget _listTile(SettingsService settings, AppColors colors, Map<String, dynamic> t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GameCard(
          colors: colors,
          padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
          child: Row(children: [
            Expanded(
              child: MoreText(fullText(t),
                  lines: 2, style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.25)),
            ),
            TextButton(
              onPressed: () => settings.addToToday([t['id'] as String]),
              child: Text('Add to today', style: appFont(color: colors.gold, fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      );

  Widget _laterTile(BuildContext context, SettingsService settings, AppColors colors, Map<String, dynamic> t) {
    final until = settings.snoozedUntil(t['id']);
    final when = until == null ? '' : 'Back at ${snoozeLabel(until, DateTime.now())}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GameCard(
        colors: colors,
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Row(children: [
          Icon(Icons.schedule, size: 20, color: colors.mute),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MoreText(fullText(t),
                  lines: 2,
                  style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.25)),
              Text(when, style: appFont(color: colors.mute, fontSize: 12, height: 1.3)),
            ]),
          ),
          TextButton(
            onPressed: () => unawaited(settings.unsnoozeTask(t['id'])),
            child: Text('Bring back', style: appFont(color: colors.gold, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  Widget _prompt(AppColors colors, String text, String action, VoidCallback onTap, {VoidCallback? onDismiss}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        colors: colors,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text, style: appFont(color: colors.text, fontSize: 14, height: 1.35)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: onTap, child: Text(action)),
            if (onDismiss != null) TextButton(onPressed: onDismiss, child: const Text('Not now')),
          ]),
        ]),
      ),
    );
  }

  Widget _emptyMain(BuildContext context, AppColors colors, NavigationNotifier nav) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GameCard(
        colors: colors,
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.push_pin_outlined, color: colors.gold, size: 28),
          const SizedBox(height: 10),
          Text('Choose today\'s Main tasks', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Keep it small: two or three things you can finish today. Pin them to Main from the Library.',
            style: appFont(color: colors.mute, fontSize: 14, height: 1.35),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => unawaited(showPlanMyDay(context)),
            icon: const Icon(Icons.edit_note, size: 20),
            label: const Text('Plan my day'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => showMainPicker(context),
            icon: const Icon(Icons.checklist, size: 18),
            label: const Text('Pick from my ideas'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => nav.setMainTab(NavigationNotifier.tabLibrary),
            child: const Text('Or browse the Library'),
          ),
        ]),
      ),
    );
  }

  Widget _move(AppColors colors,
      {required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return GameCard(
      colors: colors,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: colors.gold, size: 26),
        const SizedBox(height: 10),
        Text(title, style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800, height: 1.1)),
        const SizedBox(height: 3),
        Text(subtitle, style: appFont(color: colors.mute, fontSize: 12, height: 1.25)),
      ]),
    );
  }
}

/// Three small daily quests that tie the games to real progress.
class _QuestsCard extends StatelessWidget {
  const _QuestsCard();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    // Re-read whenever an achievement/quest counter changes.
    return ValueListenableBuilder<int>(
      valueListenable: AchievementService.changes,
      builder: (context, _, __) => FutureBuilder<List<Quest>>(
        future: DailyQuests.instance.today(),
        builder: (context, snap) {
          final quests = snap.data;
          if (quests == null) return const SizedBox.shrink();
          final done = quests.where((q) => q.done).length;
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: GameCard(
              colors: colors,
              accent: DailyQuests.allDone(quests) ? colors.ok : null,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text("Today's quests",
                        style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  Text('$done/${quests.length}',
                      style: appFont(color: colors.mute, fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  FutureBuilder<bool>(
                    future: DailyQuests.instance.bonusClaimed(),
                    builder: (context, c) => Tag(
                      c.data == true ? 'Bonus claimed' : '+${EconomyConfig.dailyQuestsBonusCoins} coins',
                      color: c.data == true ? colors.ok : colors.gold,
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                for (final q in quests) _row(context, colors, q),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, AppColors colors, Quest q) {
    VoidCallback? go;
    if (!q.done) {
      if (q.id == 'sort') {
        go = () => context.read<NavigationNotifier>().goToStream(subTab: 'unsorted');
      } else if (q.id == 'trivia') {
        go = () { /* labs game hidden */ };
      }
    }
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: go,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Icon(q.done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: q.done ? colors.ok : colors.line, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(q.title,
                style: appFont(
                  color: q.done ? colors.mute : colors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ).copyWith(decoration: q.done ? TextDecoration.lineThrough : null)),
          ),
          if (q.target > 1)
            Text('${q.progress}/${q.target}', style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.w700)),
          if (go != null) Icon(Icons.chevron_right, color: colors.mute, size: 20),
        ]),
      ),
    );
  }
}

/// A day with nothing chosen: something from a goal, everyday and ideas.
class _FreshDay extends StatefulWidget {
  final AppColors colors;
  final List<Map<String, dynamic>> thoughts;
  final List<Map<String, dynamic>> buckets;
  final Set<String> skip;
  final bool Function(String id) isSnoozed;
  final void Function(Map<String, dynamic> t) onPick;
  const _FreshDay(
      {required this.colors,
      required this.thoughts,
      required this.buckets,
      required this.skip,
      required this.isSnoozed,
      required this.onPick});
  @override
  State<_FreshDay> createState() => _FreshDayState();
}

class _FreshDayState extends State<_FreshDay> {
  int _turn = DateTime.now().day;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final picks =
        freshPicks(widget.thoughts, widget.buckets, turn: _turn, skip: widget.skip, isSnoozed: widget.isSnoozed);
    if (picks.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        colors: c,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('A fresh day. Take one step?',
              style: appFont(color: c.text, fontSize: 16, fontWeight: FontWeight.w800)),
          for (final t in picks)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text((t['bucket'] ?? '').toString(), style: appFont(color: c.mute, fontSize: 12)),
                    MoreText(fullText(t),
                        lines: 2, style: appFont(color: c.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.3)),
                  ]),
                ),
                TextButton(onPressed: () => widget.onPick(t), child: const Text('Do today')),
              ]),
            ),
          TextButton(onPressed: () => setState(() => _turn++), child: const Text('Show me others')),
        ]),
      ),
    );
  }
}

/// The tasks past today's first few. Folded away until you want to look.
class _DoNextSection extends StatefulWidget {
  final AppColors colors;
  final List<Map<String, dynamic>> active;
  final List<Map<String, dynamic>> focus;
  final List<Map<String, dynamic>> rest;
  final bool openEmpty;
  final bool Function(String? id) isBackAgain;
  final void Function(String id) onStartHere;
  final Widget Function(Map<String, dynamic> t, {required bool highlight, required bool backAgain, VoidCallback? onStartHere}) buildTask;
  const _DoNextSection({
    required this.colors,
    required this.active,
    required this.focus,
    required this.rest,
    required this.openEmpty,
    required this.isBackAgain,
    required this.onStartHere,
    required this.buildTask,
  });
  @override
  State<_DoNextSection> createState() => _DoNextSectionState();
}

class _DoNextSectionState extends State<_DoNextSection> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final filtered = DoNextPicker.apply(widget.active, filter: _filter);
    final focus = filtered.take(todayFocusLimit).toList();
    final rest = filtered.length > focus.length ? filtered.sublist(focus.length) : const <Map<String, dynamic>>[];
    final suggestion = focus.isEmpty ? null : focus.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle('Next up', colors: colors,
          trailing: widget.active.isEmpty ? null : (rest.isEmpty ? '${filtered.length} left' : '${focus.length} of ${filtered.length}')),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final f in const <String?>[null, DoNextPicker.filterQuick, DoNextPicker.filterLowEnergy, DoNextPicker.filterWaiting])
          ChoiceChip(
            label: Text(f ?? 'All'),
            selected: _filter == f,
            onSelected: (_) => setState(() => _filter = f),
            visualDensity: VisualDensity.compact,
          ),
      ]),
      const SizedBox(height: 8),
      if (suggestion != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            DoNextPicker.reason(suggestion, filter: _filter),
            style: appFont(color: colors.mute, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      if (widget.active.isEmpty)
        GameCard(
          colors: colors,
          accent: colors.ok,
          child: Row(children: [
            Icon(Icons.celebration, color: colors.ok, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  widget.openEmpty
                      ? 'Main is clear. Capture a new thought or sort a few to keep the momentum.'
                      : 'The rest is set for later. Nothing needed right now. Capture something or sort a few.',
                  style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ]),
        )
      else if (focus.isEmpty)
        GameCard(
          colors: colors,
          child: Text(
            _filter == DoNextPicker.filterWaiting
                ? 'Nothing is waiting on something else.'
                : 'No tasks match this filter.',
            style: appFont(color: colors.mute, fontSize: 14, fontWeight: FontWeight.w600),
          ),
        )
      else
        for (var i = 0; i < focus.length; i++)
          widget.buildTask(
            focus[i],
            highlight: i == 0,
            backAgain: widget.isBackAgain(focus[i]['id']?.toString()),
            onStartHere: i == 0 ? null : () => widget.onStartHere(focus[i]['id'] as String),
          ),
      if (rest.isNotEmpty)
        _AlsoOnMain(
          colors: colors,
          count: rest.length,
          children: [
            for (final t in rest)
              widget.buildTask(
                t,
                highlight: false,
                backAgain: widget.isBackAgain(t['id']?.toString()),
                onStartHere: () => widget.onStartHere(t['id'] as String),
              ),
          ],
        ),
    ]);
  }
}

class _AlsoOnMain extends StatefulWidget {
  final String label;
  final AppColors colors;
  final int count;
  final List<Widget> children;
  const _AlsoOnMain({required this.colors, required this.count, required this.children, this.label = 'Also on Main'});
  @override
  State<_AlsoOnMain> createState() => _AlsoOnMainState();
}

class _AlsoOnMainState extends State<_AlsoOnMain> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(children: [
            Icon(_open ? Icons.expand_less : Icons.expand_more, color: c.mute, size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _open ? '${widget.label} (${widget.count})' : '${widget.label} (${widget.count}). Tap to see',
                style: appFont(color: c.mute, fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
        ),
      ),
      if (_open) ...widget.children,
    ]);
  }
}
