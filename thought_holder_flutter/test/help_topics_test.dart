import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/help_topics.dart';

void main() {
  test('every topic has a title, summary and unique id', () {
    final ids = <String>{};
    for (final t in helpTopics) {
      expect(t.title, isNotEmpty);
      expect(t.summary, isNotEmpty);
      expect(ids.add(t.id), isTrue, reason: 'duplicate ${t.id}');
    }
  });

  test('context maps every place to a real topic', () {
    for (var tab = 0; tab < 4; tab++) {
      for (final sub in ['board', 'sorted', 'unsorted']) {
        for (final trash in [false, true]) {
          for (final bucket in [false, true]) {
            final id = helpContextFor(tab: tab, subTab: sub, trashOpen: trash, bucketOpen: bucket);
            expect(helpTopics.any((t) => t.id == id), isTrue, reason: id);
          }
        }
      }
    }
    expect(helpContextFor(tab: 2, subTab: 'unsorted', trashOpen: false, bucketOpen: false), 'unsorted');
  });

  test('search finds plain words people use', () {
    expect(searchHelp('delete').first.id, 'trash');
    expect(searchHelp('undo').any((t) => t.id == 'trash'), isTrue);
    expect(searchHelp('pin').any((t) => t.id == 'pinned'), isTrue);
    expect(searchHelp('hearts').first.id, 'games');
    expect(searchHelp(''), isEmpty);
    expect(searchHelp('zzzzqq'), isEmpty);
  });

  test('step hints flag big steps and stay quiet on good ones', () {
    expect(stepHint('Open the form'), isNull);
    expect(stepHint('Find the form and fill it in'), isNotNull);
    expect(stepHint(''), isNull);
    expect(stepHint('stuff'), isNotNull);
    expect(stepHint('Call'), isNull);
  });

  test('step questions guide first, middle, last', () {
    expect(stepQuestion(0, 3), contains('first'));
    expect(stepQuestion(1, 3), contains('after'));
    expect(stepQuestion(2, 3), contains('last'));
  });

  test('every stuck option has an advice and a known action', () {
    for (final o in stuckOptions) {
      expect(['break', 'timer', 'later', 'addStep'], contains(o.action));
      expect(o.advice, isNotEmpty);
    }
  });
}
