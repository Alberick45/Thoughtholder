import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/nudge_messages.dart';
import 'package:thought_holder_flutter/utils/board_fill.dart';
import 'package:thought_holder_flutter/utils/today_list.dart';

Map<String, dynamic> _t(String id, {String? bucket = 'Main', int? due, String? repeat}) =>
    {'id': id, 'content': id, 'bucket': bucket, 'due_at': due, 'recurrence': repeat, 'done': 0, 'trashed': 0};

void main() {
  final now = DateTime(2026, 6, 10, 9);
  final day = dayNumber(now);

  test('a late night still belongs to the day before', () {
    expect(dayNumber(DateTime(2026, 6, 10, 2)), dayNumber(DateTime(2026, 6, 9, 15)));
  });

  test('a task is asked about the next day unless it repeats or is due', () {
    final marks = {'a': [day - 1, 5], 'b': [day - 1, 5], 'c': [day - 1, 5], 'd': [0, 5], 'e': [day, 5]};
    TodayState of(Map<String, dynamic> t) => todayStateOf(t, marks, now);
    expect(of(_t('a')), TodayState.ask);
    expect(of(_t('b', repeat: 'daily')), TodayState.today);
    expect(of(_t('c', due: now.millisecondsSinceEpoch)), TodayState.today);
    expect(of(_t('d')), TodayState.listed);
    expect(of(_t('e', bucket: 'Fitness')), TodayState.today);
    expect(of(_t('new')), TodayState.today);
  });

  test('first run asks about what was there; later arrivals are for today', () {
    final first = reconcileMarks([_t('old')], {}, now, seeding: true)!;
    expect(todayStateOf(_t('old'), first, now), TodayState.ask);
    final next = reconcileMarks([_t('old'), _t('new')], first, now, seeding: false)!;
    expect(todayStateOf(_t('new'), next, now), TodayState.today);
    expect(reconcileMarks([_t('old'), _t('new')], next, now, seeding: false), isNull);
  });

  test('between devices the later choice wins', () {
    final merged = mergeMarks({'a': [day, 0], 'b': [0, 9]}, {'a': [day - 1, 0], 'b': [day, 3]});
    expect(merged['a'], [day - 1, 0]);
    expect(merged['b'], [0, 9]);
    expect(readMarks({'a': [1, 2], 'x': 'bad'}), {'a': [1, 2]});
  });

  test('a fresh day offers a goal step, an everyday task and an idea', () {
    final buckets = [
      {'name': 'Fit', 'kind': 'project', 'status': 'active'},
      {'name': 'Home', 'kind': 'everyday'},
      {'name': 'Sparks', 'kind': 'idea'},
    ];
    final picks = freshPicks(
        [_t('run', bucket: 'Fit'), _t('bins', bucket: 'Home'), _t('app', bucket: 'Sparks')], buckets);
    expect(picks.map((t) => t['id']), ['run', 'bins', 'app']);
    expect(matchesPickFilter(_t('run', bucket: 'Fit'), buckets, 'Project'), isTrue);
    expect(matchesPickFilter(_t('x', bucket: null), buckets, 'Unsorted'), isTrue);
  });

  test('with nothing today, the reminder asks about the leftover, then to plan', () {
    expect(composeStartHere(const NudgeContext(leftover: 'Ring the bank', allowGames: false)).body,
        'You said you would: Ring the bank');
    expect(composeStartHere(const NudgeContext(unplanned: true, allowGames: false)).title, 'Plan your day');
  });

  test('put-off tasks and goal steps go to the Board once, while there is room', () {
    List<String> add({Set<String> offered = const {}, int room = 7}) => boardAdditions(
        goalSteps: [_t('step'), _t('planned')],
        putOff: [_t('late')],
        todayIds: {'planned'},
        pinnedIds: const {},
        offered: offered,
        room: room);
    expect(add(), ['late', 'step']);
    expect(add(room: 1), ['late']);
    expect(add(offered: {'late'}), ['step']); // removed by hand stays removed
  });
}
