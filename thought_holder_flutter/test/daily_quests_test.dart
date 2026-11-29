import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/daily_quests.dart';

void main() {
  group('DailyQuests.build', () {
    test('starts with nothing done', () {
      final q = DailyQuests.build(sorted: 0, sortTarget: 5, tasksDone: 0, triviaLevels: 0);
      expect(q.length, 3);
      expect(q.every((x) => !x.done), isTrue);
      expect(DailyQuests.allDone(q), isFalse);
    });

    test('partial sorting shows progress but is not done', () {
      final q = DailyQuests.build(sorted: 3, sortTarget: 5, tasksDone: 0, triviaLevels: 0);
      final sort = q.firstWhere((x) => x.id == 'sort');
      expect(sort.progress, 3);
      expect(sort.target, 5);
      expect(sort.done, isFalse);
    });

    test('progress is capped at the target (no 12/5)', () {
      final q = DailyQuests.build(sorted: 12, sortTarget: 5, tasksDone: 9, triviaLevels: 4);
      expect(q.firstWhere((x) => x.id == 'sort').progress, 5);
      expect(q.firstWhere((x) => x.id == 'task').progress, 1);
      expect(q.firstWhere((x) => x.id == 'trivia').progress, 1);
    });

    test('all done only when every quest is done', () {
      expect(DailyQuests.allDone(DailyQuests.build(sorted: 5, sortTarget: 5, tasksDone: 1, triviaLevels: 1)), isTrue);
      expect(DailyQuests.allDone(DailyQuests.build(sorted: 5, sortTarget: 5, tasksDone: 0, triviaLevels: 1)), isFalse);
      expect(DailyQuests.allDone(const []), isFalse);
    });
  });

  group('day keys', () {
    test('are per-day and zero padded, so counters reset at midnight', () {
      final a = DateTime(2026, 1, 5, 23, 59);
      final b = DateTime(2026, 1, 6, 0, 1);
      expect(DailyQuests.dayKey(a), '2026-01-05');
      expect(DailyQuests.sortedKey(a), isNot(DailyQuests.sortedKey(b)));
      expect(DailyQuests.claimedKey(a), 'quest_bonus:2026-01-05');
      expect(DailyQuests.triviaKey(b), 'trivia_day:2026-01-06');
    });
  });
}
