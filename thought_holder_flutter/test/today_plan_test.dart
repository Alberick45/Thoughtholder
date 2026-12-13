import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/today_plan.dart';

void main() {
  test('five or fewer tasks: all are in focus, nothing waits', () {
    final p = planToday([1, 2, 3]);
    expect(p.focus, [1, 2, 3]);
    expect(p.rest, isEmpty);
    expect(planToday([1, 2, 3, 4, 5]).rest, isEmpty);
  });

  test('more than five: the first five are in focus, the rest wait, order kept', () {
    final p = planToday([1, 2, 3, 4, 5, 6, 7]);
    expect(p.focus, [1, 2, 3, 4, 5]);
    expect(p.rest, [6, 7]);
  });

  test('nothing is lost or repeated', () {
    final all = List.generate(23, (i) => i);
    final p = planToday(all);
    expect([...p.focus, ...p.rest], all);
  });

  test('the limit can be changed, and a silly one counts as 1', () {
    expect(planToday([1, 2, 3, 4], limit: 2).focus, [1, 2]);
    expect(planToday([1, 2, 3], limit: 0).focus, [1]);
    expect(planToday([1, 2, 3], limit: -4).rest, [2, 3]);
  });

  test('empty list is fine and the input is not changed', () {
    expect(planToday(<int>[]).focus, isEmpty);
    final src = [1, 2, 3, 4, 5, 6];
    planToday(src);
    expect(src, [1, 2, 3, 4, 5, 6]);
  });
}
