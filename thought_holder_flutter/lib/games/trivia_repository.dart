import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/trivia_question.dart';
import '../services/economy_config.dart';

class TriviaRepository {
  static List<TriviaPack>? _packs;

  static Future<List<TriviaPack>> loadPacks() async {
    if (_packs != null) return _packs!;
    final raw = await rootBundle.loadString('assets/trivia_questions.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final packs = <TriviaPack>[];
    final seenIds = <String>{};
    final seenQuestions = <String>{};
    for (final p in (data['packs'] as List? ?? [])) {
      final m = Map<String, dynamic>.from(p as Map);
      final qs = <TriviaQuestion>[];
      for (final q in (m['questions'] as List? ?? [])) {
        final tq = TriviaQuestion.fromJson(Map<String, dynamic>.from(q as Map));
        if (tq.question.trim().isEmpty || tq.options.length != 4) continue;
        if (tq.correctIndex < 0 || tq.correctIndex > 3) continue;
        final qKey = tq.question.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
        if (!seenIds.add(tq.id) || !seenQuestions.add(qKey)) continue;
        qs.add(tq);
      }
      if (qs.isNotEmpty) {
        packs.add(TriviaPack(
          id: m['id'].toString(),
          name: m['name'].toString(),
          unlockCost: (m['unlockCost'] as num? ?? 0).toInt(),
          questions: qs,
        ));
      }
    }
    _packs = packs;
    return packs;
  }

  static Future<List<TriviaQuestion>> questionsForLevel(int level, {Set<String> ownedPacks = const {'starter','opentdb'}}) async {
    final packs = await loadPacks();
    final owned = packs.where((p) => ownedPacks.contains(p.id)).expand((p) => p.questions).toList();
    final source = owned.isNotEmpty ? owned : packs.expand((p) => p.questions).toList();
    final bucket = (level <= 10) ? ['easy', 'medium'] : (level <= 25 ? ['easy', 'medium', 'hard'] : ['medium', 'hard']);
    var pool = source.where((q) => bucket.contains(q.difficulty.toLowerCase())).toList();
    if (pool.length < EconomyConfig.triviaQuestionsPerRankLevel) pool = source;
    pool.shuffle();
    return pool.take(EconomyConfig.triviaQuestionsPerRankLevel).toList();
  }
}
