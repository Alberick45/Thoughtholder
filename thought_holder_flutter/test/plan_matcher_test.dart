import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/plan_matcher.dart';

Map<String, dynamic> idea(String id, String title, {String content = '', Map<String, dynamic>? extra}) =>
    {'id': id, 'title': title, 'content': content, ...?extra};

void main() {
  final ideas = [
    idea('visa', 'Call mum about the visa form'),
    idea('gym', 'Go to the gym on Thursday'),
    idea('site', 'Fix the website footer link'),
    idea('book', 'Read two chapters of the novel', content: 'finish the novel before the weekend'),
    idea('done', 'Buy milk', extra: {'done': 1}),
    idea('bin', 'Buy milk and eggs', extra: {'trashed': 1}),
  ];

  test('splits lines and removes bullets and numbers', () {
    expect(splitPlanLines('- call mum\n2) gym\r\n\n  * fix site  \n3. read'), ['call mum', 'gym', 'fix site', 'read']);
    expect(splitPlanLines('   \n\n'), isEmpty);
  });

  test('the same task in other words is found', () {
    final r = matchPlan(['ring mum about visa form'], ideas);
    expect(r.single.best!.idea['id'], 'visa');
    expect(r.single.kind, isNot(MatchKind.none));
  });

  test('an almost identical line counts as the same', () {
    final r = matchPlan(['Go to the gym on Thursday'], ideas);
    expect(r.single.kind, MatchKind.same);
    expect(r.single.best!.idea['id'], 'gym');
  });

  test('a loosely related line is related, not same', () {
    final r = matchPlan(['website footer'], ideas);
    expect(r.single.best!.idea['id'], 'site');
    expect(r.single.kind, MatchKind.related);
  });

  test('a line that is inside the longer text of an idea is related', () {
    final r = matchPlan(['finish the novel'], ideas);
    expect(r.single.best!.idea['id'], 'book');
  });

  test('nothing close means none and no match', () {
    final r = matchPlan(['renew car insurance'], ideas);
    expect(r.single.kind, MatchKind.none);
    expect(r.single.best, isNull);
  });

  test('done and trashed ideas are never offered', () {
    final r = matchPlan(['buy milk and eggs'], ideas);
    expect(r.single.best, isNull);
  });

  test('one idea is not given to two lines: the closer line keeps it', () {
    final r = matchPlan(['gym on thursday', 'gym'], ideas);
    expect(r[0].best!.idea['id'], 'gym');
    expect(r[1].best?.idea['id'], isNot('gym'));
  });

  test('empty lines or empty ideas do not crash', () {
    expect(matchPlan([], ideas), isEmpty);
    expect(matchPlan(['gym'], []).single.kind, MatchKind.none);
    expect(matchPlan(['the and'], ideas).single.kind, MatchKind.none);
  });

  test('at most perLine candidates', () {
    final many = [for (var i = 0; i < 9; i++) idea('t$i', 'write report draft $i')];
    expect(matchPlan(['write report draft'], many, perLine: 3).single.matches.length, lessThanOrEqualTo(3));
  });
}
