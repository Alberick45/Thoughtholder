import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/achievement_config.dart';
import 'package:thought_holder_flutter/services/economy_config.dart';
import 'package:thought_holder_flutter/services/trivia_progress_service.dart';

void main() {
  group('trivia reward table', () {
    test('has an entry per difficulty 0..5 and never decreases', () {
      expect(EconomyConfig.triviaXpByDifficulty.length, 6);
      expect(EconomyConfig.triviaCoinsByDifficulty.length, 6);
      for (var i = 1; i < 6; i++) {
        expect(EconomyConfig.triviaXpByDifficulty[i],
            greaterThanOrEqualTo(EconomyConfig.triviaXpByDifficulty[i - 1]));
        expect(EconomyConfig.triviaCoinsByDifficulty[i],
            greaterThanOrEqualTo(EconomyConfig.triviaCoinsByDifficulty[i - 1]));
      }
    });

    test('matches the agreed table', () {
      expect(EconomyConfig.triviaXpByDifficulty, [0, 1, 2, 3, 5, 8]);
      expect(EconomyConfig.triviaCoinsByDifficulty, [0, 0, 0, 1, 2, 4]);
    });

    test('daily caps are positive and a full day of hard answers is capped', () {
      expect(EconomyConfig.triviaDailyCoinCap, greaterThan(0));
      expect(EconomyConfig.triviaDailyXpCap, greaterThan(0));
      // 20 hard answers would be 80 coins uncapped; the cap must bind.
      final uncapped = 20 * EconomyConfig.triviaCoinsByDifficulty[5];
      expect(uncapped, greaterThan(EconomyConfig.triviaDailyCoinCap));
    });

    test('level bonuses: perfect pays at least as much as completion', () {
      expect(EconomyConfig.triviaPerfectLevelBonusCoins,
          greaterThanOrEqualTo(EconomyConfig.triviaLevelCompletionBonusCoins));
    });
  });

  group('trivia rank tiers', () {
    final t = TriviaProgressService.instance;
    test('tier changes every triviaLevelsPerTier levels', () {
      final per = EconomyConfig.triviaLevelsPerTier;
      expect(t.tierTitleForLevel(1), t.tierTitleForLevel(per));
      expect(t.tierTitleForLevel(per), isNot(t.tierTitleForLevel(per + 1)));
    });
    test('very high levels clamp to the last title instead of throwing', () {
      expect(t.tierTitleForLevel(100000), isNotEmpty);
      expect(t.tierTitleForLevel(1), 'Novice');
    });
  });

  group('achievement definitions', () {
    test('ids are unique and targets positive', () {
      final ids = AchievementConfig.all.map((a) => a.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final a in AchievementConfig.all) {
        expect(a.target, greaterThan(0), reason: a.id);
        expect(a.coinReward, greaterThan(0), reason: a.id);
        expect(['easy', 'medium', 'hard', 'extreme'], contains(a.tier), reason: a.id);
      }
    });
    test('has easy ones and hidden extreme ones, and rewards grow with tier', () {
      final by = (String tier) => AchievementConfig.all.where((a) => a.tier == tier).toList();
      expect(by('easy'), isNotEmpty);
      expect(by('extreme'), isNotEmpty);
      expect(by('extreme').every((a) => a.hidden), isTrue);
      final avg = (List<AchievementDef> l) => l.map((a) => a.coinReward).reduce((a, b) => a + b) / l.length;
      expect(avg(by('extreme')), greaterThan(avg(by('easy'))));
    });
    test('every achievement id used by refresh() exists in the config', () {
      const used = [
        'first_sort', 'sort_10', 'sort_50', 'sort_1000', 'trivia_first_correct',
        'trivia_100_correct', 'trivia_500_correct', 'trivia_50_streak', 'trivia_10_perfect',
        'trivia_level_2', 'trivia_level_10', 'trivia_level_50', 'streak_3', 'streak_7',
        'streak_30', 'main_first', 'main_30_days', 'expert_50_correct',
      ];
      for (final id in used) {
        expect(AchievementConfig.byId(id), isNotNull, reason: id);
      }
      expect(AchievementConfig.all.length, used.length,
          reason: 'an achievement is defined but never given progress');
    });
  });

  group('question pack', () {
    late List<Map<String, dynamic>> qs;
    setUpAll(() {
      final raw = File('assets/trivia_questions.json').readAsStringSync();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      qs = [
        for (final p in data['packs'] as List)
          for (final q in (p as Map)['questions'] as List) Map<String, dynamic>.from(q as Map)
      ];
    });

    test('is large and every question is well formed', () {
      expect(qs.length, greaterThan(4000));
      for (final q in qs) {
        final opts = (q['options'] as List).map((e) => e.toString().toLowerCase().trim()).toList();
        expect(opts.length, 4, reason: q['id'].toString());
        expect(opts.toSet().length, 4, reason: 'duplicate options in ${q['id']}');
        final idx = q['correctIndex'] as int;
        expect(idx >= 0 && idx < 4, isTrue, reason: q['id'].toString());
        expect((q['question'] as String).trim().length, greaterThanOrEqualTo(15), reason: q['id'].toString());
      }
    });

    test('ids and question texts are unique', () {
      expect(qs.map((q) => q['id']).toSet().length, qs.length);
      expect(qs.map((q) => (q['question'] as String).toLowerCase().trim()).toSet().length, qs.length);
    });

    test('rank bands all have enough questions', () {
      int n(String d) => qs.where((q) => q['difficulty'] == d).length;
      expect(n('easy'), greaterThan(300));
      expect(n('medium'), greaterThan(300));
      expect(n('hard'), greaterThan(300));
    });

    test('every Open Trivia DB question carries CC BY-SA attribution', () {
      final otdb = qs.where((q) => q['source'] == 'Open Trivia Database');
      expect(otdb, isNotEmpty);
      for (final q in otdb) {
        expect(q['license'], 'CC BY-SA 4.0', reason: q['id'].toString());
        expect(q['sourceUrl'], 'https://opentdb.com/', reason: q['id'].toString());
      }
    });

    test('no known awkward phrasing', () {
      final bad = qs.where((q) => RegExp(r'film \d{4} (movie|film)', caseSensitive: false).hasMatch(q['question'] as String));
      expect(bad, isEmpty);
    });
  });
}
