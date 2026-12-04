import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/algorithm_logic.dart';
import 'package:thought_holder_flutter/games/brain_logic.dart';
import 'package:thought_holder_flutter/games/process_lab_logic.dart';
import 'package:thought_holder_flutter/games/task_sprint_screen.dart';

void main() {
  test('every algorithm level up to the last can be solved by its own solution', () {
    for (var i = 0; i < algorithmLevelCount; i++) {
      final l = algorithmLevel(i);
      expect(l.number, i + 1);
      expect(runProgram(l, l.solution).reached, isTrue, reason: 'level ${l.number}');
      expect(programBlocks(l.solution) <= l.maxBlocks, isTrue, reason: 'level ${l.number}');
    }
  });

  test('later levels bring new, harder items', () {
    final rng = Random(1);
    final l1 = vocabQuestions(rng, 10).map((q) => q.prompt).toSet();
    final l5 = vocabQuestions(Random(1), 10, level: 5).map((q) => q.prompt).toSet();
    expect(l5.length, 10);
    expect(l5.difference(l1).isNotEmpty, isTrue);
    for (final lv in [1, 4, 9]) {
      expect(seriesQuestions(rng, 10, level: lv).length, 10);
      expect(mathQuestions(rng, 10, level: lv).length, 10);
    }
  });

  test('sprint goal grows with level and stops at 6', () {
    expect(sprintGoal(1), 2);
    expect(sprintGoal(3), 3);
    expect(sprintGoal(99), 6);
  });

  group('process lab', () {
    test('parses clean JSON and JSON wrapped in text', () {
      const j = '{"steps":[{"emoji":"🍞","label":"Slice bread"},{"label":"Add cheese"}]}';
      expect(parseSteps(j).map((s) => s.label), ['Slice bread', 'Add cheese']);
      expect(parseSteps('Sure! $j Hope that helps').length, 2);
      expect(parseSteps('1. Boil water\n2. Add tea').map((s) => s.label), ['Boil water', 'Add tea']);
    });

    test('offline build splits a description', () {
      final s = localSteps('Get bread, spread butter, then add cheese. Close it and cut it in half');
      expect(s.length >= 4, isTrue);
      expect(s.first.label, 'Get bread');
    });

    test('offline edits remove, add and move', () {
      var steps = localSteps('Slice bread\nSpread butter\nAdd cheese\nCut in half');
      steps = localEdit(steps, 'remove the butter').steps;
      expect(steps.any((s) => s.label.contains('butter')), isFalse);
      steps = localEdit(steps, 'add toast it after bread').steps;
      expect(steps[1].label.toLowerCase(), contains('toast'));
      steps = localEdit(steps, 'move cut to the start').steps;
      expect(steps.first.label.toLowerCase(), contains('cut'));
    });
  });
}
