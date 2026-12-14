import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/daily_game.dart';

void main() {
  afterLossTests();
  final start = DateTime(2026, 1, 1);
  DateTime day(int i) => DateTime(start.year, start.month, start.day + i);

  test('the same date always gives the same game, whatever the time', () {
    final a = dailyGameFor(DateTime(2026, 12, 14, 0, 0, 1));
    final b = dailyGameFor(DateTime(2026, 12, 14, 23, 59, 59));
    expect(a, b);
    expect(dailyGameFor(DateTime(2026, 12, 14)), a);
  });

  test('a game never plays two days in a row (two years)', () {
    for (var i = 0; i < 730; i++) {
      expect(dailyGameFor(day(i)), isNot(dailyGameFor(day(i + 1))), reason: 'day $i');
    }
  });

  test('every game gets a turn before any gets a second one', () {
    final n = DailyGame.values.length;
    // Find where a round starts, then check one full round of days.
    for (var round = 0; round < 40; round++) {
      final seen = <DailyGame>{};
      // Rounds are aligned to a fixed date, so walk a whole stretch of n days that starts a round.
      final startDay = DateTime.utc(start.year, start.month, start.day).difference(DateTime.utc(2024, 1, 1)).inDays;
      final first = (n - startDay % n) % n + round * n; // a day where a round begins
      for (var k = 0; k < n; k++) {
        seen.add(dailyGameFor(day(first + k)));
      }
      expect(seen.length, n, reason: 'round $round');
    }
  });

  test('over a long time each game is played about equally', () {
    final count = <DailyGame, int>{};
    for (var i = 0; i < 9 * 100; i++) {
      count.update(dailyGameFor(day(i)), (v) => v + 1, ifAbsent: () => 1);
    }
    for (final g in DailyGame.values) {
      expect(count[g], inInclusiveRange(98, 102), reason: '$g');
    }
  });

  test('the order is not the same every round', () {
    final n = DailyGame.values.length;
    final a = [for (var i = 0; i < n; i++) dailyGameFor(day(i))];
    final b = [for (var i = 0; i < n; i++) dailyGameFor(day(i + 7 * n))];
    expect(a, isNot(b));
  });

  test('clock changes do not skip or repeat a day', () {
    // Across a daylight-saving switch the calendar date still moves one day at a time.
    final before = dailyGameFor(DateTime(2026, 3, 28));
    final after = dailyGameFor(DateTime(2026, 3, 30));
    final middle = dailyGameFor(DateTime(2026, 3, 29));
    expect(middle, isNot(before));
    expect(middle, isNot(after));
  });

  test('revives: first costs the base, second doubles, then none left', () {
    expect(ReviveRules.costFor(0), 30);
    expect(ReviveRules.costFor(1), 60);
    expect(ReviveRules.costFor(2), isNull);
    expect(ReviveRules.costFor(5), isNull);
    expect(ReviveRules.perDay, 2);
  });
}

void afterLossTests() {
  test('after a loss: hearts left means play again', () {
    expect(afterLoss(heartsLeft: 3, revivesUsedToday: 0), AfterLoss.playAgain);
    expect(afterLoss(heartsLeft: 1, revivesUsedToday: 2), AfterLoss.playAgain);
  });

  test('after a loss: no hearts offers a revive until two are used, then done', () {
    expect(afterLoss(heartsLeft: 0, revivesUsedToday: 0), AfterLoss.revive);
    expect(afterLoss(heartsLeft: 0, revivesUsedToday: 1), AfterLoss.revive);
    expect(afterLoss(heartsLeft: 0, revivesUsedToday: 2), AfterLoss.doneForToday);
  });
}
