import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/thought_bonus.dart';

void main() {
  group('countsAsRealThought', () {
    test('rejects placeholders, taps and one-word entries', () {
      expect(countsAsRealThought(''), isFalse);
      expect(countsAsRealThought('   '), isFalse);
      expect(countsAsRealThought('Quick Note'), isFalse);
      expect(countsAsRealThought('hi'), isFalse);
      expect(countsAsRealThought('...... ?? !!'), isFalse);
      expect(countsAsRealThought('aaaaaaaaaaaa'), isFalse); // one word
      expect(countsAsRealThought('a b c'), isFalse); // too few letters
    });
    test('accepts a short real sentence', () {
      expect(countsAsRealThought('Call the dentist tomorrow'), isTrue);
      expect(countsAsRealThought('Buy more milk'), isTrue);
    });
  });

  group('planThoughtBonus', () {
    final day1 = DateTime(2026, 12, 6, 9);
    test('first ever thought: 5 coins and half a heart, streak 1', () {
      final b = planThoughtBonus(lastDay: '', streak: 0, now: day1)!;
      expect(b.coins, 5);
      expect(b.halfHearts, 1);
      expect(b.fullHearts, 0);
      expect(b.streak, 1);
    });
    test('only once a day', () {
      expect(planThoughtBonus(lastDay: '2026-12-06', streak: 1, now: day1), isNull);
      expect(planThoughtBonus(lastDay: '2026-12-06', streak: 1, now: DateTime(2026, 12, 6, 23, 59)), isNull);
    });
    test('the next day continues the streak', () {
      final b = planThoughtBonus(lastDay: '2026-12-05', streak: 3, now: day1)!;
      expect(b.streak, 4);
    });
    test('a missed day starts again at 1', () {
      final b = planThoughtBonus(lastDay: '2026-12-03', streak: 6, now: day1)!;
      expect(b.streak, 1);
      expect(b.fullHearts, 0);
    });
    test('streaks across a month and year end', () {
      expect(planThoughtBonus(lastDay: '2026-12-31', streak: 2, now: DateTime(2027, 1, 1, 8))!.streak, 3);
      expect(planThoughtBonus(lastDay: '2026-02-28', streak: 2, now: DateTime(2026, 3, 1, 8))!.streak, 3);
    });
    test('every 7th day in a row adds a whole heart and 20 coins', () {
      final b = planThoughtBonus(lastDay: '2026-12-05', streak: 6, now: day1)!;
      expect(b.streak, 7);
      expect(b.coins, 25);
      expect(b.fullHearts, 1);
      expect(b.halfHearts, 1);
      expect(b.totalHalves, 3);
      expect(b.isStreakPrize, isTrue);
    });
  });

  group('combineHalves', () {
    test('two halves make a whole heart', () {
      expect(combineHalves(hadHalf: false, halves: 1), (hearts: 0, half: true));
      expect(combineHalves(hadHalf: true, halves: 1), (hearts: 1, half: false));
    });
    test('a streak prize of three halves', () {
      expect(combineHalves(hadHalf: false, halves: 3), (hearts: 1, half: true));
      expect(combineHalves(hadHalf: true, halves: 3), (hearts: 2, half: false));
    });
  });
}
