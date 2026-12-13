import 'bucket_suggester.dart';

/// How a line you wrote this morning relates to an idea you already have.
enum MatchKind { same, related, none }

/// One idea that could be what the line means.
class IdeaMatch {
  final Map<String, dynamic> idea;
  final MatchKind kind;
  final double score;
  const IdeaMatch(this.idea, this.kind, this.score);
}

/// One line of the morning plan and the ideas it may correspond to, best first.
class PlanLine {
  final String text;
  final List<IdeaMatch> matches;
  const PlanLine(this.text, this.matches);

  /// The best match, or null when nothing is close.
  IdeaMatch? get best => matches.isEmpty ? null : matches.first;
  MatchKind get kind => best?.kind ?? MatchKind.none;
}

/// At or above this, the line and the idea say the same thing.
const double sameScore = 0.75;

/// At or above this (with a shared word), they are about the same thing.
const double relatedScore = 0.34;

bool _skip(Map<String, dynamic> t) =>
    (t['trashed'] as num?)?.toInt() == 1 ||
    t['status'] == 'vaulted_trash' ||
    (t['done'] as num?)?.toInt() == 1 ||
    t['status'] == 'completed';

/// Scores [line] against one idea. Words are compared after dropping filler words and
/// plural endings, so "call mum about visa" finds "ring mum re: visa". Pure and local: no AI.
double scoreLine(String line, Map<String, dynamic> idea) {
  final a = BucketSuggester.tokens(line).toSet();
  if (a.isEmpty) return 0;
  final title = BucketSuggester.tokens('${idea['title'] ?? ''}').toSet();
  final body = BucketSuggester.tokens('${idea['content'] ?? ''}').toSet();
  final b = title.isNotEmpty ? title : body;
  if (b.isEmpty) return 0;

  final shared = a.intersection(b).length;
  var score = 0.0;
  if (shared > 0) {
    final p = shared / a.length; // how much of the line the idea covers
    final r = shared / b.length; // how much of the idea the line covers
    score = 2 * p * r / (p + r);
  }
  // The line may be fully inside the longer text of the idea even when the title is short.
  final all = {...title, ...body};
  final covered = a.intersection(all).length / a.length;
  if (covered >= 0.8 && a.length >= 2 && score < relatedScore) score = relatedScore;
  return score;
}

MatchKind _kindOf(double s) => s >= sameScore ? MatchKind.same : (s >= relatedScore ? MatchKind.related : MatchKind.none);

/// Lines from a block of text: one per line, bullets and numbers removed, blanks dropped.
List<String> splitPlanLines(String raw) {
  final out = <String>[];
  for (final l in raw.split(RegExp(r'[\r\n]+'))) {
    final t = l.replaceFirst(RegExp(r'^\s*(?:[-*•]+|\d+[.)])\s*'), '').trim();
    if (t.isNotEmpty) out.add(t);
  }
  return out;
}

/// Matches every line of the plan with your open ideas. At most [perLine] candidates each.
/// Two lines never get the same best idea: the closer line keeps it and the other falls
/// back to its next candidate, so one idea is not pinned twice.
List<PlanLine> matchPlan(List<String> lines, List<Map<String, dynamic>> ideas, {int perLine = 3}) {
  final open = ideas.where((t) => !_skip(t)).toList();
  final ranked = <List<IdeaMatch>>[];
  for (final line in lines) {
    final ms = <IdeaMatch>[];
    for (final idea in open) {
      final s = scoreLine(line, idea);
      if (s >= relatedScore) ms.add(IdeaMatch(idea, _kindOf(s), s));
    }
    ms.sort((x, y) => y.score.compareTo(x.score));
    ranked.add(ms);
  }

  // Give each idea to the line that matches it best.
  final owner = <Object?, int>{}; // idea id -> line index
  final order = List<int>.generate(lines.length, (i) => i)
    ..sort((x, y) => (ranked[y].isEmpty ? 0 : ranked[y].first.score).compareTo(ranked[x].isEmpty ? 0 : ranked[x].first.score));
  final result = List<List<IdeaMatch>>.generate(lines.length, (_) => []);
  for (final i in order) {
    for (final m in ranked[i]) {
      final id = m.idea['id'];
      if (!owner.containsKey(id)) {
        owner[id] = i;
        result[i].add(m);
        break;
      }
    }
  }
  // Fill the rest of each line's candidates (alternatives may overlap; only the first is the pick).
  for (var i = 0; i < lines.length; i++) {
    if (result[i].isEmpty) continue; // its only matches belong to closer lines
    for (final m in ranked[i]) {
      if (result[i].length >= perLine) break;
      if (!result[i].any((x) => x.idea['id'] == m.idea['id'])) result[i].add(m);
    }
  }
  return [for (var i = 0; i < lines.length; i++) PlanLine(lines[i], result[i])];
}
