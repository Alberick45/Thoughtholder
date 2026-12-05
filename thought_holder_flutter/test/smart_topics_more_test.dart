import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/smart_questions.dart';

void main() {
  String top(String t) => smartQuestionsFor(t).first.topic;

  test('new everyday topics are recognised', () {
    expect(top('pack for the trip'), 'pack');
    expect(top('cook jollof for dinner'), 'cook');
    expect(top('do the laundry'), 'wash');
    expect(smartQuestionsFor('buy a phone').any((q) => q.lead == 'Before you pay.'), isTrue);
  });

  test('project work picks the right checklist', () {
    expect(top('ship the website this week'), 'software');
    expect(top('wire the esp32 sensor and servo'), 'hardware');
    expect(top('build a robot with an emergency stop'), 'robotics');
    expect(top('churn analysis notebook'), 'data');
  });

  test('software shows stage, attacker hat and ship day', () {
    final q = smartQuestionsFor('deploy the app');
    expect(q.length, 3);
    expect(q[1].lead, contains('Attacker'));
    expect(q[2].lead, contains('Ship'));
  });

  test('every option in every question is a real step', () {
    for (final w in ['pack bag', 'cook dinner', 'wash clothes', 'buy shoes', 'website', 'esp32', 'robot', 'dataset']) {
      for (final q in smartQuestionsFor(w, max: 10)) {
        expect(q.options, isNotEmpty);
        for (final o in q.options) {
          expect(o.step.trim().length, greaterThan(5), reason: o.label);
        }
      }
    }
  });
}
