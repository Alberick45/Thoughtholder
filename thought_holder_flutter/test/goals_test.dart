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

  test('a project said to help a goal counts as that goal; each other one is asked about once', () {
    final thoughts = [_t('shop', 'buy shoes', bucket: 'Garden', made: 1), _t('x', 'call bank', bucket: 'Business')];
    const under = {'garden': 'fitness', 'business': ''};
    expect(nextGoalStep('Fitness', thoughts, (_) => false), isNull);
    expect(nextGoalStep('Fitness', thoughts, (_) => false, under: under)!['id'], 'shop');
    expect([for (final t in goalNextSteps(['Fitness'], thoughts, under, (_) => false)) t['id']], ['shop']);
    expect([for (final t in helpful(thoughts, ['Fitness'], under)) t['id']], ['shop']);
    expect(projectToAsk(buckets, ['Fitness'], under), 'Thesis');
    expect(projectToAsk(buckets, ['Fitness'], {...under, 'thesis': ''}), isNull);
    // The goal it pointed at was dropped, so it is asked again.
    expect(projectToAsk(buckets, ['Thesis'], {'garden': 'fitness'}), 'Fitness');
    expect(projectToAsk(buckets, const [], const {}), isNull);
  });
}
