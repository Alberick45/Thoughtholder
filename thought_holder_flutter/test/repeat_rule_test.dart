import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/repeat_rule.dart';

void main() {
  test('nothing stored means no repeat (the old surprise)', () {
    expect(repeatOf(null), Repeat.none);
    expect(repeatOf(''), Repeat.none);
    expect(repeatOf('none'), Repeat.none);
    expect(repeatOf('yearly'), Repeat.none);
  });

  test('daily and weekly are read in any case', () {
    expect(repeatOf('daily'), Repeat.daily);
    expect(repeatOf(' Weekly '), Repeat.weekly);
  });

  test('stored text round-trips', () {
    for (final r in Repeat.values) {
      expect(repeatOf(repeatToStored(r)), r);
    }
  });

  test('daily resets only on a new day', () {
    final now = DateTime(2026, 12, 12, 9);
    final yesterday = DateTime(2026, 12, 11, 23, 59).millisecondsSinceEpoch;
    final earlierToday = DateTime(2026, 12, 12, 0, 1).millisecondsSinceEpoch;
    expect(shouldResetRepeat(Repeat.daily, yesterday, now), isTrue);
    expect(shouldResetRepeat(Repeat.daily, earlierToday, now), isFalse);
  });

  test('weekly resets only after Monday starts', () {
    final saturday = DateTime(2026, 12, 12, 9); // a Saturday
    final lastSunday = DateTime(2026, 12, 6, 20).millisecondsSinceEpoch;
    final thisTuesday = DateTime(2026, 12, 8, 8).millisecondsSinceEpoch;
    expect(shouldResetRepeat(Repeat.weekly, lastSunday, saturday), isTrue);
    expect(shouldResetRepeat(Repeat.weekly, thisTuesday, saturday), isFalse);
  });

  test('a one-off task never resets', () {
    expect(shouldResetRepeat(Repeat.none, 0, DateTime(2026, 12, 12)), isFalse);
  });

  test('only repeating tasks get a label', () {
    expect(repeatLabel(Repeat.none), isNull);
    expect(repeatLabel(Repeat.daily), 'Daily');
    expect(repeatLabel(Repeat.weekly), 'Weekly');
  });
}
