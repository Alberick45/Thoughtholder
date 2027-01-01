/// Up to three goals, one next step each, and which ideas look like they belong.
library;

import '../services/bucket_suggester.dart';
import 'next_action.dart';

/// Goals shown with a step each day.
const goalsPerDay = 3;

/// Ways in for someone who does not know the steps yet. The person finishes the line.
const stepStarters = ['Find out how to ', 'Ask someone who has done it about ', 'List what I need for ', 'Spend 10 minutes on '];

String _key(Object? v) => (v ?? '').toString().trim().toLowerCase();

bool _open(Map<String, dynamic> t) =>
    (t['done'] as num?)?.toInt() != 1 &&
    t['status'] != 'completed' &&
    (t['trashed'] as num?)?.toInt() != 1 &&
    t['status'] != 'vaulted_trash';

/// In the goal's own bucket, or linked to it while staying where it was.
bool belongsTo(Map<String, dynamic> t, String goal) =>
    _key(t['bucket']) == _key(goal) || _key(t['project_id']) == _key(goal);

/// The chosen goals that are still going, in the order the person picked them.
List<String> goalsInOrder(Iterable<Map<String, dynamic>> buckets, Set<String>? chosen) {
  final active = {for (final b in activeProjects(buckets)) _key(b['name']): (b['name'] ?? '').toString()};
  return [
    for (final name in chosen ?? const <String>{})
      if (active[name] != null) active[name]!,
  ].take(goalsPerDay).toList();
}

/// The step to show: the goal's own steps first, then ideas linked to it.
Map<String, dynamic>? nextGoalStep(String goal, Iterable<Map<String, dynamic>> thoughts, bool Function(String id) skip) {
  bool usable(Map<String, dynamic> t) => !skip('${t['id']}');
  final own = stepsOf(goal, thoughts).where(usable).firstOrNull;
  if (own != null) return own;
  int made(Map<String, dynamic> t) => (t['created_at'] as num?)?.toInt() ?? 0;
  final linked = thoughts.where((t) => _key(t['project_id']) == _key(goal) && _open(t) && usable(t)).toList()
    ..sort((a, b) => made(a).compareTo(made(b)));
  return linked.firstOrNull;
}

/// Whether a step for this goal was finished since [dayStart] (milliseconds).
bool movedToday(String goal, Iterable<Map<String, dynamic>> thoughts, int dayStart) =>
    thoughts.any((t) => belongsTo(t, goal) && !_open(t) && ((t['done_at'] as num?)?.toInt() ?? 0) >= dayStart);

/// Open ideas that share words with a goal, for the first goal that has any.
/// On this device only. [skip] holds ideas the person already said no to.
({String goal, List<Map<String, dynamic>> ideas})? looksLikeGoal(
  List<String> goals,
  List<Map<String, dynamic>> thoughts, {
  Set<String> skip = const {},
  int max = 5,
}) {
  Set<String> words(Object? text) => BucketSuggester.tokens('${text ?? ''}').toSet();
  final all = {for (final g in goals) _key(g)};
  for (final goal in goals) {
    final name = words(goal);
    final steps = <String>{
      for (final t in thoughts)
        if (belongsTo(t, goal)) ...words(t['content']),
    };
    final scored = <({Map<String, dynamic> idea, int score})>[];
    for (final t in thoughts) {
      if (!_open(t) || skip.contains('${t['id']}')) continue;
      if (all.contains(_key(t['bucket'])) || _key(t['project_id']).isNotEmpty) continue;
      final mine = words('${t['title'] ?? ''} ${t['content'] ?? ''}');
      // A word from the goal's name counts double; one shared step word is not enough.
      final score = 2 * mine.intersection(name).length + mine.intersection(steps.difference(name)).length;
      if (score >= 2) scored.add((idea: t, score: score));
    }
    if (scored.isEmpty) continue;
    scored.sort((a, b) => b.score.compareTo(a.score));
    return (goal: goal, ideas: [for (final s in scored.take(max)) s.idea]);
  }
  return null;
}
