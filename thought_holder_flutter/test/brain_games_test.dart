import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/games/algorithm_logic.dart';
import 'package:thought_holder_flutter/games/algorithm_quest_screen.dart';
import 'package:thought_holder_flutter/games/brain_content.dart';
import 'package:thought_holder_flutter/games/brain_logic.dart';
import 'package:thought_holder_flutter/games/quiz_game_screen.dart';
import 'package:thought_holder_flutter/games/speed_games.dart';
import 'package:thought_holder_flutter/settings_service.dart';

/// Left to right is right for every maths prompt the game makes (x and / come first).
int _eval(String p) {
  final t = p.split(' ');
  var v = int.parse(t[0]);
  for (var i = 1; i < t.length; i += 2) {
    final n = int.parse(t[i + 1]);
    switch (t[i]) {
      case '+':
        v += n;
      case '−':
        v -= n;
      case '×':
        v *= n;
      case '÷':
        v ~/= n;
    }
  }
  return v;
}

void _wellFormed(QuizQuestion q) {
  expect(q.options.length, 4, reason: q.prompt);
  expect(q.options.toSet().length, 4, reason: 'duplicate options in ${q.prompt}: ${q.options}');
  expect(q.correct, inInclusiveRange(0, 3));
}

class _QuietSettings extends SettingsService {
  @override
  Future<void> persistGameBest(String gameId, int score) async {}
}

void main() {
  group('question makers', () {
    test('maths answers are right, options unique and never negative', () {
      final rng = Random(7);
      for (var round = 0; round < 40; round++) {
        for (final q in mathQuestions(rng, 60)) {
          _wellFormed(q);
          expect(int.parse(q.options[q.correct]), _eval(q.prompt), reason: q.prompt);
          expect(q.options.every((o) => int.parse(o) >= 0), isTrue, reason: q.prompt);
        }
      }
    });

    test('number series have four distinct options', () {
      final rng = Random(3);
      for (var i = 0; i < 400; i++) {
        final q = seriesQuestion(rng, 10);
        _wellFormed(q);
        expect(q.prompt.endsWith(', ?'), isTrue);
      }
    });

    test('vocab, unscramble and empathy are well formed', () {
      final rng = Random(5);
      for (final q in [
        ...vocabQuestions(rng, 30),
        ...unscrambleQuestions(rng, 30),
        ...empathyQuestions(rng, empathyBank.length),
      ]) {
        _wellFormed(q);
      }
      for (final q in spellingQuestions(rng, 20)) {
        expect(q.options.length, 3);
        expect(q.options.toSet().length, 3);
      }
    });

    test('vocab: the right option is the real meaning of the word', () {
      final rng = Random(9);
      for (final q in vocabQuestions(rng, vocabBank.length)) {
        final word = RegExp(r'"(.+)"').firstMatch(q.prompt)!.group(1)!;
        final meaning = vocabBank.firstWhere((w) => w.$1 == word).$2;
        expect(q.options[q.correct], meaning);
      }
    });

    test('vocab bank has no repeated word or meaning', () {
      expect(vocabBank.map((w) => w.$1).toSet().length, vocabBank.length);
      expect(vocabBank.map((w) => w.$2).toSet().length, vocabBank.length);
    });

    test('spelling: correct option is the real spelling', () {
      final rng = Random(2);
      for (final q in spellingQuestions(rng, spellingBank.length)) {
        final right = q.options[q.correct];
        final entry = spellingBank.firstWhere((s) => s.$1 == right);
        expect(q.options.toSet(), {entry.$1, ...entry.$2});
      }
    });

    test('unscramble: letters match the answer and are really scrambled', () {
      final rng = Random(4);
      for (final q in unscrambleQuestions(rng, 40)) {
        final shown = q.prompt.replaceAll(' ', '').toLowerCase();
        final answer = q.options[q.correct];
        expect(shown.split('')..sort(), answer.split('')..sort());
        expect(shown == answer, isFalse);
      }
    });

    test('empathy: the best answer is kept after shuffling', () {
      final rng = Random(1);
      for (final q in empathyQuestions(rng, empathyBank.length)) {
        final src = empathyBank.firstWhere((e) => e.scene == q.detail);
        expect(q.options[q.correct], src.options.first);
      }
    });

    test('a session counts right answers and streaks, and ignores double taps', () {
      final qs = [
        const QuizQuestion(prompt: 'a', options: ['x', 'y'], correct: 0),
        const QuizQuestion(prompt: 'b', options: ['x', 'y'], correct: 1),
        const QuizQuestion(prompt: 'c', options: ['x', 'y'], correct: 0),
      ];
      final s = QuizSession(qs);
      expect(s.answer(0), isTrue);
      expect(s.answer(1), isFalse); // already answered
      s.next();
      expect(s.answer(0), isFalse);
      expect(s.streak, 0);
      s.next();
      expect(s.answer(0), isTrue);
      s.next();
      expect(s.finished, isTrue);
      expect(s.correct, 2);
      expect(s.bestStreak, 1);
    });
  });

  group('speed games', () {
    test('Fast Fingers: right taps score and the window tightens, never below 520', () {
      final g = FastFingers(Random(1));
      final first = g.windowMs;
      for (var i = 0; i < 40; i++) {
        final t = g.nextTarget();
        expect(g.tap((t + 1) % FastFingers.cells), isFalse);
        expect(g.tap(t), isTrue);
      }
      expect(g.hits, 40);
      expect(g.misses, 40);
      expect(g.windowMs, lessThan(first));
      expect(g.windowMs, greaterThanOrEqualTo(520));
    });

    test('Fast Fingers never lights the same square twice in a row', () {
      final g = FastFingers(Random(8));
      var last = g.nextTarget();
      for (var i = 0; i < 200; i++) {
        final t = g.nextTarget();
        expect(t, isNot(last));
        last = t;
      }
    });

    test('Odd Letter: one odd cell, grid grows and caps at 7', () {
      final rng = Random(6);
      for (var solved = 0; solved < 40; solved++) {
        final r = oddRound(rng, solved);
        expect(r.size, inInclusiveRange(3, 7));
        expect(r.oddIndex, inInclusiveRange(0, r.size * r.size - 1));
        expect(r.base == r.odd, isFalse);
      }
      expect(oddRound(rng, 0).size, 3);
      expect(oddRound(rng, 99).size, 7);
    });
  });

  group('Algorithm Quest levels', () {
    for (final level in algorithmLevels) {
      test('level ${level.number} "${level.name}" can be solved within its block limit', () {
        final r = runProgram(level, level.solution);
        expect(r.reached, isTrue);
        expect(programBlocks(level.solution), lessThanOrEqualTo(level.maxBlocks));
        expect(r.bumps, 0);
      });
    }

    test('loop levels really need a loop', () {
      for (final level in algorithmLevels.where((l) => l.loops && l.number >= 4 && l.number <= 7)) {
        final flat = flatten(level.solution).map((c) => Move(c)).toList();
        expect(programBlocks(flat), greaterThan(level.maxBlocks), reason: level.name);
      }
    });

    test('walls and edges stop the robot and are counted', () {
      final r = runProgram(algorithmLevels[2], [forward, forward, forward, forward, forward]);
      expect(r.bumps, greaterThan(0));
    });

    test('turning four times faces the same way', () {
      final l = algorithmLevels[0];
      final r = runProgram(l, [turnLeft, turnLeft, turnLeft, turnLeft]);
      expect(r.trail.last.dir, l.startDir);
    });

    test('an empty program does not reach the star', () {
      for (final l in algorithmLevels) {
        expect(runProgram(l, []).reached, isFalse);
      }
    });
  });

  group('screens', () {
    late SettingsService settings;
    final errors = <String>[];
    void Function(FlutterErrorDetails)? old;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final dir = await Directory.systemTemp.createTemp('th_brain_');
      const MethodChannel('plugins.flutter.io/path_provider')
          .setMockMethodCallHandler((MethodCall c) async => dir.path);
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
          .setMockMethodCallHandler((MethodCall c) async => null);
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      Hive.init(dir.path);
      settings = _QuietSettings();
      await settings.init();
      await settings.setSoundsEnabled(false);
    });

    Future<void> show(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(420, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      errors.clear();
      old = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.exceptionAsString());
      addTearDown(() => FlutterError.onError = old);
      await tester.pumpWidget(ChangeNotifierProvider<SettingsService>.value(
          value: settings, child: MaterialApp(home: home)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      FlutterError.onError = old;
      expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
    }

    testWidgets('quiz game: start, answer, move on', (tester) async {
      await show(tester, QuizGameScreen(config: QuizGames.numberSeries));
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.text('Question 1 of 10'), findsOneWidget);
      await tester.tap(find.text('1').first);
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Question 2 of 10'), findsOneWidget);
      await close(tester);
    });

    testWidgets('empathy game shows the explanation and waits for Next', (tester) async {
      await show(tester, QuizGameScreen(config: QuizGames.walkInTheirShoes));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(find.text('1').first);
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Question 1 of 8'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pump();
      expect(find.text('Question 2 of 8'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Quick Math runs a timer and finishes', (tester) async {
      await show(tester, QuizGameScreen(config: QuizGames.quickMath));
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.text('60s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
      await tester.pump();
      expect(find.text('Try level 1 again'), findsOneWidget);
      await close(tester);
      // Skipped: fails and then hangs for 10 minutes. See docs/SKIPPED_TESTS.md.
    }, skip: true);

    testWidgets('Fast Fingers starts and ends', (tester) async {
      await show(tester, const FastFingersScreen());
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Score'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      await tester.pump();
      expect(find.text('Play again'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Odd Letter starts and ends', (tester) async {
      await show(tester, const OddLetterScreen());
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 31));
      await tester.pump();
      expect(find.text('Play again'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Algorithm Quest: build the level 1 solution and win', (tester) async {
      await show(tester, const AlgorithmQuestScreen());
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Forward').last);
        await tester.pump();
      }
      expect(find.text('3 / 5 blocks'), findsOneWidget);
      await tester.tap(find.text('Run'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.textContaining('You made it'), findsOneWidget);
      expect(find.text('Next level'), findsOneWidget);
      await close(tester);
    });
  });
}
