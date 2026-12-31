import 'bucket_kind.dart';
import 'next_action.dart';
import 'repeat_rule.dart';

/// Which tasks belong to today. Today is cleared each day: a task stays on it
/// only if it was put there today, repeats, or is due. Nothing is moved or
/// deleted; this only remembers the day each task was chosen.
///
/// A mark is `[day, changedAtMs]`. Day 0 means "on my list, not today".
/// changedAt 0 means the app added the mark itself, so any real choice wins.
typedef TodayMarks = Map<String, List<int>>;

/// today: show it. ask: it was for an earlier day. listed: waiting on the list.
enum TodayState { today, ask, listed }

/// A day runs until 4 in the morning, so a late night is not cut off.
int dayNumber(DateTime t) {
  final d = t.subtract(const Duration(hours: 4));
  return d.year * 10000 + d.month * 100 + d.day;
}

String _bucket(Map<String, dynamic> t) => (t['bucket'] ?? '').toString().trim().toLowerCase();

bool _open(Map<String, dynamic> t) =>
    (t['done'] as num?)?.toInt() != 1 &&
    t['status'] != 'completed' &&
    (t['trashed'] as num?)?.toInt() != 1 &&
    t['status'] != 'vaulted_trash';

TodayState todayStateOf(Map<String, dynamic> t, TodayMarks marks, DateTime now) {
  final mark = marks['${t['id']}'];
  // Just arrived on Main and not seen yet: it was added now.
  if (mark == null) return _bucket(t) == 'main' ? TodayState.today : TodayState.listed;
  final today = dayNumber(now);
  if (mark[0] >= today) return TodayState.today;
  if (mark[0] == 0) return TodayState.listed;
  final due = (t['due_at'] as num?)?.toInt();
  if (repeatOf(t['recurrence'] as String?) != Repeat.none ||
      (due != null && dayNumber(DateTime.fromMillisecondsSinceEpoch(due)) <= today)) {
    return TodayState.today;
  }
  return TodayState.ask;
}

/// Open tasks in one state. Only Main tasks and ones you chose count.
List<Map<String, dynamic>> tasksInState(
        Iterable<Map<String, dynamic>> thoughts, TodayMarks marks, TodayState state, DateTime now) =>
    [
      for (final t in thoughts)
        if (_open(t) && (_bucket(t) == 'main' || marks.containsKey('${t['id']}')))
          if (todayStateOf(t, marks, now) == state) t,
    ];

/// Today's tasks, including ones already ticked (for "Done today").
List<Map<String, dynamic>> todayRows(Iterable<Map<String, dynamic>> thoughts, TodayMarks marks, DateTime now) => [
      for (final t in thoughts)
        if ((t['trashed'] as num?)?.toInt() != 1 && t['status'] != 'vaulted_trash')
          if (_bucket(t) == 'main' || marks.containsKey('${t['id']}'))
            if (!_open(t) || todayStateOf(t, marks, now) == TodayState.today) t,
    ];

/// Keeps marks in step with Main. A newly arrived task counts for today. The
/// first time ([seeding]) what is already there counts as earlier, so you are
/// asked instead of facing all of it. Returns null when nothing changes.
TodayMarks? reconcileMarks(Iterable<Map<String, dynamic>> main, TodayMarks marks, DateTime now,
    {required bool seeding}) {
  final day = dayNumber(seeding ? now.subtract(const Duration(days: 1)) : now);
  final ids = {for (final t in main) '${t['id']}'};
  final out = TodayMarks.of(marks);
  var changed = seeding;
  for (final id in ids) {
    if (!out.containsKey(id)) {
      out[id] = [day, 0];
      changed = true;
    }
  }
  // A mark the app made itself goes when the task leaves Main.
  out.removeWhere((id, m) {
    final gone = m[1] == 0 && !ids.contains(id) && ids.isNotEmpty;
    changed = changed || gone;
    return gone;
  });
  return changed ? out : null;
}

/// Both devices' marks: the later choice wins, per task.
TodayMarks mergeMarks(TodayMarks a, TodayMarks b) {
  final out = TodayMarks.of(a);
  b.forEach((id, m) {
    final mine = out[id];
    if (mine == null || m[1] > mine[1] || (m[1] == mine[1] && m[0] < mine[0])) out[id] = m;
  });
  return out;
}

/// Marks from storage or another device; anything malformed is dropped.
TodayMarks readMarks(Object? raw) => {
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value case [final num day, final num at]) '${e.key}': [day.toInt(), at.toInt()],
    };

/// For a day with nothing planned: one goal step, one everyday task and one
/// idea. [turn] moves on to the next ones.
List<Map<String, dynamic>> freshPicks(
  Iterable<Map<String, dynamic>> thoughts,
  Iterable<Map<String, dynamic>> buckets, {
  int turn = 0,
  Set<String> skip = const {},
  bool Function(String id)? isSnoozed,
}) {
  final kinds = {
    for (final b in buckets) (b['name'] ?? '').toString().trim().toLowerCase(): BucketKinds.normalize('${b['kind']}'),
  };
  bool usable(Map<String, dynamic> t) =>
      _open(t) && !skip.contains('${t['id']}') && !(isSnoozed?.call('${t['id']}') ?? false);
  List<Map<String, dynamic>> of(String kind) => [
        for (final t in thoughts)
          if (usable(t) && kinds[_bucket(t)] == kind && !const ['main', 'raw', 'sides'].contains(_bucket(t))) t,
      ];
  final goalSteps = [
    for (final p in activeProjects(buckets))
      for (final s in stepsOf(p['name'], thoughts).where(usable).take(1)) s,
  ];
  return [
    for (final list in [goalSteps, of(BucketKinds.everyday), of(BucketKinds.idea)])
      if (list.isNotEmpty) list[turn % list.length],
  ];
}

/// Which of your tasks to list when choosing: all, not sorted yet, or a kind.
const pickFilters = ['All', 'Unsorted', 'Sorted', 'Project', 'Everyday', 'Idea'];

bool matchesPickFilter(Map<String, dynamic> t, Iterable<Map<String, dynamic>> buckets, String filter) {
  final name = _bucket(t);
  final unsorted = name.isEmpty || name == 'raw' || name == 'inbox';
  if (filter == 'Unsorted') return unsorted;
  if (filter == 'Sorted') return !unsorted;
  if (filter == 'All') return true;
  for (final b in buckets) {
    if ((b['name'] ?? '').toString().trim().toLowerCase() == name) {
      return BucketKinds.normalize('${b['kind']}') == filter.toLowerCase();
    }
  }
  return false;
}

/// Unsorted ideas move to Main when chosen; sorted ones keep their category.
bool movesToMain(Map<String, dynamic> t) {
  final name = _bucket(t);
  return name.isEmpty || name == 'raw' || name == 'inbox';
}
