import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/snooze.dart';

void main() {
  group('restToSnooze (day fell apart: keep the first, move the rest)', () {
    test('keeps the first task and returns the others in order', () {
      expect(restToSnooze(['a', 'b', 'c', 'd']), ['b', 'c', 'd']);
    });

    test('one task or none: nothing to move', () {
      expect(restToSnooze(['a']), isEmpty);
      expect(restToSnooze([]), isEmpty);
    });

    test('can keep more than one', () {
      expect(restToSnooze(['a', 'b', 'c', 'd'], keep: 2), ['c', 'd']);
      expect(restToSnooze(['a', 'b'], keep: 5), isEmpty);
    });

    test('a negative keep behaves like zero (everything moves)', () {
      expect(restToSnooze(['a', 'b'], keep: -3), ['a', 'b']);
    });

    test('does not change the list it was given', () {
      final src = ['a', 'b', 'c'];
      restToSnooze(src);
      expect(src, ['a', 'b', 'c']);
    });

    test('they return tomorrow morning, whatever the time now', () {
      final late = DateTime(2026, 12, 5, 23, 30);
      final early = DateTime(2026, 12, 5, 6, 0);
      expect(restReturnTime(late), DateTime(2026, 12, 6, kMorningHour));
      expect(restReturnTime(early), DateTime(2026, 12, 6, kMorningHour));
    });
  });
}
