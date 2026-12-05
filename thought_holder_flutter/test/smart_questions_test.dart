import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/music_launcher.dart';
import 'package:thought_holder_flutter/services/smart_questions.dart';

void main() {
  test('"have to revise" asks how, with meaning-of-terms as an answer', () {
    final q = smartQuestionsFor('I have to revise for biology').first;
    expect(q.topic, 'study');
    expect(q.options.any((o) => o.label.toLowerCase().contains('meaning')), isTrue);
  });

  test('recognises other kinds of tasks', () {
    expect(smartQuestionsFor('call the dentist').first.topic, 'contact');
    expect(smartQuestionsFor('buy groceries').first.topic, 'buy');
    expect(smartQuestionsFor('renew my passport').first.topic, 'admin');
    expect(smartQuestionsFor('tidy my desk').first.topic, 'home');
    expect(smartQuestionsFor('write the report').first.topic, 'write');
  });

  test('no match, empty, and cap', () {
    expect(smartQuestionsFor('zebra'), isEmpty);
    expect(smartQuestionsFor('   '), isEmpty);
    expect(smartQuestionsFor('revise, call, buy, write, clean', max: 2).length, 2);
  });

  test('every answer is a usable step and ids are unique', () {
    expect(smartTopicIds().toSet().length, smartTopicIds().length);
    for (final w in ['revise', 'write', 'call', 'buy', 'pay', 'clean', 'gym', 'build', 'plan trip']) {
      for (final q in smartQuestionsFor(w)) {
        for (final o in q.options) {
          expect(o.step.trim().length, greaterThan(5));
        }
      }
    }
  });

  test('playlist links are normalised or rejected', () {
    expect(normalizePlaylistUrl('open.spotify.com/playlist/abc'), 'https://open.spotify.com/playlist/abc');
    expect(normalizePlaylistUrl('https://music.youtube.com/playlist?list=1'), isNotNull);
    expect(normalizePlaylistUrl('spotify:playlist:abc'), 'spotify:playlist:abc');
    expect(normalizePlaylistUrl('my favourite songs'), isNull);
    expect(normalizePlaylistUrl(''), isNull);
    expect(normalizePlaylistUrl('javascript:alert(1)'), isNull);
  });
}
