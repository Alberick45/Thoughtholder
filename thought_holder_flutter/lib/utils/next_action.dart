import 'bucket_kind.dart';

/// "What do I do next?" Pure rules, shared by Today, the widget and reminders.
///
/// Main tasks come first. After them, one step from each active project. Ideas,
/// Reference and Archive are never suggested: they are not things to do now.

bool _open(Map<String, dynamic> t) =>
    (t['done'] as num?)?.toInt() != 1 &&
    t['status'] != 'completed' &&
    (t['trashed'] as num?)?.toInt() != 1 &&
    t['status'] != 'vaulted_trash';

bool _blocked(Map<String, dynamic> t) =>
    t['sort_state'] == 'blocked' || (t['blocked_by_project_id']?.toString().trim().isNotEmpty ?? false);

String _bucket(Map<String, dynamic> t) => (t['bucket'] ?? '').toString().trim().toLowerCase();

/// Names of projects that are still going.
List<Map<String, dynamic>> activeProjects(Iterable<Map<String, dynamic>> buckets) => [
      for (final b in buckets)
        if (BucketKinds.normalize(b['kind']?.toString()) == BucketKinds.project &&
            BucketProjectStatus.normalize(b['status']?.toString()) == BucketProjectStatus.active)
          b,
    ];

/// The buckets that count as goals: all of them until the person has chosen.
List<Map<String, dynamic>> goalBuckets(Iterable<Map<String, dynamic>> buckets, Set<String>? chosen) => [
      for (final b in buckets)
        if (chosen == null || chosen.contains((b['name'] ?? '').toString().trim().toLowerCase())) b,
    ];

/// The open steps of one project, in the order to do them: marked for today
/// first, then oldest first.
List<Map<String, dynamic>> stepsOf(Object? project, Iterable<Map<String, dynamic>> thoughts) {
  final name = (project ?? '').toString().trim().toLowerCase();
  final steps = thoughts.where((t) => _bucket(t) == name && _open(t) && !_blocked(t)).toList();
  int today(Map<String, dynamic> t) => t['when_val'] == 'Today' ? 0 : 1;
  int made(Map<String, dynamic> t) => (t['created_at'] as num?)?.toInt() ?? 0;
  steps.sort((a, b) => today(a) != today(b) ? today(a) - today(b) : made(a).compareTo(made(b)));
  return steps;
}

/// The next step of each active project, at most [limit].
List<Map<String, dynamic>> projectNextSteps(
  Iterable<Map<String, dynamic>> thoughts,
  Iterable<Map<String, dynamic>> buckets, {
  bool Function(String id)? isSnoozed,
  int limit = 3,
}) {
  final out = <Map<String, dynamic>>[];
  for (final project in activeProjects(buckets)) {
    final steps = stepsOf(project['name'], thoughts).where((t) => !(isSnoozed?.call('${t['id']}') ?? false));
    if (steps.isNotEmpty) out.add(steps.first);
    if (out.length == limit) break;
  }
  return out;
}

/// Whether an idea may be suggested at all, going by the kind of its bucket.
bool isSuggestable(Map<String, dynamic> t, Iterable<Map<String, dynamic>> buckets) {
  for (final b in buckets) {
    if ((b['name'] ?? '').toString().trim().toLowerCase() != _bucket(t)) continue;
    final kind = BucketKinds.normalize(b['kind']?.toString());
    return kind == BucketKinds.project || kind == BucketKinds.everyday;
  }
  return true;
}

/// The active project called [name], if there is one.
Map<String, dynamic>? projectNamed(Iterable<Map<String, dynamic>> buckets, String? name) {
  final wanted = (name ?? '').trim().toLowerCase();
  for (final b in activeProjects(buckets)) {
    if ((b['name'] ?? '').toString().trim().toLowerCase() == wanted) return b;
  }
  return null;
}

/// The first goal with nothing to do next. "Unfiled" holding places are not goals.
String? projectNeedingStep(
  Iterable<Map<String, dynamic>> thoughts,
  Iterable<Map<String, dynamic>> buckets, {
  Set<String> skip = const {},
}) {
  for (final b in activeProjects(buckets)) {
    final name = (b['name'] ?? '').toString();
    if (name.isEmpty || name.startsWith('Unfiled ') || skip.contains(name)) continue;
    if (stepsOf(name, thoughts).isEmpty) return name;
  }
  return null;
}

/// What to offer, best first: the chosen task, the rest of Main, then the next
/// step of each goal. Finished and snoozed tasks are left out.
List<Map<String, dynamic>> suggestions(
  Iterable<Map<String, dynamic>> main,
  Iterable<Map<String, dynamic>> thoughts,
  Iterable<Map<String, dynamic>> buckets, {
  bool Function(String id)? isSnoozed,
  String? pinned,
  List<Map<String, dynamic>>? goalSteps,
}) {
  final open = main.where((t) => _open(t) && !(isSnoozed?.call('${t['id']}') ?? false)).toList();
  final out = [
    ...open.where((t) => t['id'] == pinned),
    ...open.where((t) => t['id'] != pinned),
  ];
  final seen = {for (final t in out) t['id']};
  final steps = goalSteps ?? projectNextSteps(thoughts, buckets, isSnoozed: isSnoozed);
  return out..addAll(steps.where((t) => !seen.contains(t['id'])));
}
