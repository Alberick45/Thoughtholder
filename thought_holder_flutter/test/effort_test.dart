import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/effort.dart';

void main() {
  test('only chosen times count; the default reads as unknown', () {
    expect([for (final v in ['Quick', 'Twenty', 'Long', 'Medium', null]) Effort.minutes(v)], [5, 20, 60, null, null]);
    expect(Effort.timeLabel('Medium'), "Don't know");
  });

  test('energy is set and cleared without touching other markers', () {
    const raw = 'text-entry,#work';
    final low = Effort.withEnergy(raw, 'low');
    expect(Effort.energyOf(low), 'low');
    expect(Effort.energyOf(Effort.withEnergy(low, 'high')), 'high');
    expect(Effort.withEnergy(low, null), raw);
  });
}
