import 'dart:math' as math;

/// One tap-to-file option shown to the user.
class BucketSuggestion {
  final String name;
  final bool isNew; // would create a new bucket
  final String reason; // short, plain-language "why"
  final double score;
  const BucketSuggestion(this.name, {this.isNew = false, required this.reason, this.score = 0});
}

/// Picks a few likely buckets so the user chooses from 2-3 obvious options
/// instead of scanning a long list. It learns from what is already filed:
/// words that are rare across buckets point to the more SPECIFIC bucket.
class BucketSuggester {
  static const Set<String> _stop = {
    'the', 'and', 'for', 'with', 'that', 'this', 'from', 'have', 'has', 'was', 'were', 'are',
    'you', 'your', 'our', 'but', 'not', 'can', 'will', 'just', 'get', 'got', 'need', 'want',
    'about', 'into', 'then', 'them', 'they', 'what', 'when', 'where', 'who', 'how', 'also',
    'some', 'more', 'too', 'very', 'all', 'any', 'out', 'off', 'its', 'one', 'now', 'should',
    'would', 'could', 'thing', 'things', 'todo', 'note', 'quick',
  };

  static List<String> tokens(String text) {
    final out = <String>[];
    for (final m in RegExp(r"[a-zA-Z0-9][a-zA-Z0-9'\-]*").allMatches(text.toLowerCase())) {
      var w = m.group(0)!.replaceAll("'", '');
      if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) w = w.substring(0, w.length - 1);
      if (w.length < 3 || _stop.contains(w)) continue;
      out.add(w);
    }
    return out;
  }

  /// Builds the "what is already in each bucket" samples from raw thought rows.
  static Map<String, List<String>> samplesFrom(Iterable<Map<String, dynamic>> thoughts, {int perBucket = 40}) {
    final out = <String, List<String>>{};
    for (final t in thoughts) {
      final b = (t['bucket'] ?? '').toString().trim();
      if (b.isEmpty || (t['trashed'] as num?)?.toInt() == 1) continue;
      final list = out.putIfAbsent(b, () => <String>[]);
      if (list.length < perBucket) list.add('${t['title'] ?? ''} ${t['content'] ?? ''}');
    }
    return out;
  }

  /// [samples]: bucket name -> texts of thoughts already filed there.
  /// [recent]: most recently used bucket names, newest first.
  /// [classifierGuess]: the keyword classifier's idea, used as a gentle hint
  /// and as the name of a NEW bucket when nothing existing fits.
  static List<BucketSuggestion> suggest({
    required String text,
    required List<String> buckets,
    Map<String, List<String>> samples = const {},
    List<String> recent = const [],
    String? classifierGuess,
    int max = 3,
  }) {
    final thoughtTokens = tokens(text).toSet();
    final usable = buckets.where((b) {
      final l = b.trim().toLowerCase();
      return l.isNotEmpty && l != 'raw' && l != 'unsorted';
    }).toList();

    // Vocabulary per bucket and how many buckets each word appears in.
    final vocab = <String, Map<String, int>>{};
    final df = <String, int>{};
    for (final b in usable) {
      final v = <String, int>{};
      for (final s in samples[b] ?? const <String>[]) {
        for (final t in tokens(s).toSet()) {
          v[t] = (v[t] ?? 0) + 1;
        }
      }
      for (final t in tokens(b)) {
        v[t] = (v[t] ?? 0) + 2; // the bucket's own name is strong evidence
      }
      vocab[b] = v;
      for (final t in v.keys) {
        df[t] = (df[t] ?? 0) + 1;
      }
    }

    final guess = classifierGuess?.trim();
    final scored = <BucketSuggestion>[];
    for (final b in usable) {
      var score = 0.0;
      String? nameHit;
      final nameTokens = tokens(b).toSet();
      for (final t in thoughtTokens) {
        if (nameTokens.contains(t)) {
          score += 3;
          nameHit ??= t;
        }
        final c = vocab[b]![t];
        if (c != null) {
          // rarer across buckets => stronger; repeated use helps a little
          score += (1 / (df[t] ?? 1)) * (1 + 0.2 * math.min(c, 4));
        }
      }
      var why = nameHit != null ? 'Matches "$nameHit"' : 'Similar to what is in it';
      if (guess != null && guess.toLowerCase() == b.toLowerCase()) {
        score += 1.5;
        if (nameHit == null) why = 'Looks like $b';
      }
      final ri = recent.indexWhere((r) => r.toLowerCase() == b.toLowerCase());
      if (ri >= 0 && score > 0) score += ri == 0 ? 0.6 : 0.3;
      if (score >= 1.0) {
        // tie-break toward the smaller (more specific) bucket
        final size = (samples[b] ?? const <String>[]).length;
        scored.add(BucketSuggestion(b, reason: why, score: score - size * 0.001));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    final out = scored.take(max).toList();

    // Nothing convincing? offer the classifier's idea as a NEW bucket.
    final strongest = out.isEmpty ? 0.0 : out.first.score;
    if (guess != null &&
        guess.isNotEmpty &&
        guess.toLowerCase() != 'general' &&
        strongest < 3 &&
        !usable.any((b) => b.toLowerCase() == guess.toLowerCase())) {
      if (out.length >= max) out.removeLast();
      out.add(BucketSuggestion(guess, isNew: true, reason: 'New bucket', score: 0.5));
    }

    // Always give the user something to tap: fill with recently used buckets.
    for (final r in recent) {
      if (out.length >= max) break;
      final match = usable.where((b) => b.toLowerCase() == r.toLowerCase());
      if (match.isEmpty) continue;
      final name = match.first;
      if (out.any((s) => s.name.toLowerCase() == name.toLowerCase())) continue;
      out.add(BucketSuggestion(name, reason: 'Used recently', score: 0.1));
    }
    return out;
  }
}
