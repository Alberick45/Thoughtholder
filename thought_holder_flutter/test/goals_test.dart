import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/goals.dart';

Map<String, dynamic> _t(String id, String content, {String? bucket, String? link, int done = 0, int? doneAt, int made = 0}) => {
      'id': id, 'content': content, 'title': '', 'bucket': bucket, 'project_id': link,
      'done': done, 'done_at': doneAt, 'status': done == 1 ? 'completed' : 'active', 'created_at': made,
    };

void main() {
  final buckets = [
    for (final n in ['Fitness', 'Thesis', 'Business', 'Garden']) {'name': n, 'kind': 'project'},
  ];

  test('at most three goals, in the order picked', () {
    expect(goalsInOrder(buckets, {'thesis', 'fitness', 'garden', 'business'}), ['Thesis', 'Fitness', 'Garden']);
    expect(goalsInOrder(buckets, null), isEmpty);
  });

  test('a goal shows its own steps before linked ideas', () {
    final thoughts = [
      _t('linked', 'buy shoes', link: 'Fitness', made: 1),
      _t('own', 'walk', bucket: 'Fitness', made: 2),
    ];
    expect(nextGoalStep('Fitness', thoughts, (_) => false)!['id'], 'own');
    expect(nextGoalStep('Fitness', thoughts, (id) => id == 'own')!['id'], 'linked');
  });

  test('a finished step counts for today only', () {
    final thoughts = [_t('a', 'walk', link: 'Fitness', done: 1, doneAt: 500)];
    expect(movedToday('Fitness', thoughts, 400), isTrue);
    expect(movedToday('Fitness', thoughts, 600), isFalse);
  });

  test('ideas sharing words with a goal are offered, unless linked, filed there or refused', () {
    final thoughts = [
      _t('a', 'find a thesis supervisor'),
      _t('b', 'thesis outline', bucket: 'Thesis'),
      _t('c', 'print thesis', link: 'Thesis'),
      _t('d', 'buy milk'),
    ];
    final found = looksLikeGoal(['Thesis'], thoughts)!;
    expect(found.goal, 'Thesis');
    expect([for (final t in found.ideas) t['id']], ['a']);
    expect(looksLikeGoal(['Thesis'], thoughts, skip: {'a'}), isNull);
  });
}
