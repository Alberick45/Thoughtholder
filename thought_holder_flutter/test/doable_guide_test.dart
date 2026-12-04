import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/doable_guide.dart';

void main() {
  test('measures read like plain sentences', () {
    expect(composeMeasure(MeasureKind.percent, percent: 30), 'Done when I finish 30% of it.');
    expect(composeMeasure(MeasureKind.count, count: 50, unit: 'old emails deleted'),
        'Done when I reach 50 old emails deleted.');
    expect(composeMeasure(MeasureKind.state, state: 'my Gmail is not full.'), 'Done when my Gmail is not full.');
    expect(composeMeasure(MeasureKind.time, minutes: 45), 'Done after I spend 45 minutes on it.');
    expect(composeMeasure(MeasureKind.finish), isNotEmpty);
  });

  test('missing information gives an empty measure instead of nonsense', () {
    expect(composeMeasure(MeasureKind.count), '');
    expect(composeMeasure(MeasureKind.state, state: '  '), '');
  });

  test('a saved measure maps back to its kind', () {
    for (final k in MeasureKind.values) {
      final s = composeMeasure(k, count: 5, unit: 'pages', percent: 30, state: 'it works', minutes: 20);
      expect(kindOfMeasure(s), k, reason: s);
    }
    expect(kindOfMeasure(''), isNull);
  });

  test('examples fit the topic and hints never block', () {
    expect(measureExamples('task', 'clear my gmail inbox').first, contains('emails'));
    expect(actionHint(''), isNotNull);
    expect(actionHint('gmail'), isNotNull);
    expect(actionHint('Delete 50 old emails'), isNull);
  });

  test('when label comes from the due date', () {
    final now = DateTime(2026, 12, 4, 10);
    expect(whenLabelFor(null, now), 'Soon');
    expect(whenLabelFor(DateTime(2026, 12, 4, 18), now), 'Today');
    expect(whenLabelFor(DateTime(2026, 12, 9), now), 'Soon');
    expect(whenLabelFor(DateTime(2027, 1, 20), now), 'Later');
  });
}
