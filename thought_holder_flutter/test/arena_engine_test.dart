import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/arena/arena_campaign.dart';
import 'package:thought_holder_flutter/games/arena/arena_engine.dart';
import 'package:thought_holder_flutter/games/arena/arena_lang.dart';

void main() {
  ArenaLevel lv(List<String> rows) =>
      ArenaLevel(id: 't', name: 't', lesson: '', group: 'Training', number: 1, rows: rows);

  test('driving, turning and the finish pad', () {
    final l = lv(['>..*']);
    final r = runArena(l, [Act(ActKind.forward, 3)]);
    expect(r.solved, isTrue);
    expect(r.time, 3.0);
    expect(r.blocks, 1);
    expect(r.score, closeTo(3.6, 1e-9));
  });

  test('the robot must END on the finish pad', () {
    final l = lv(['>.*.']);
    final r = runArena(l, [Act(ActKind.forward, 3)]);
    expect(r.solved, isFalse);
    expect(r.missing.single, contains('finish pad'));
  });

  test('a wall stops forward early and costs a bump', () {
    final l = lv(['>.#.']);
    final r = runArena(l, [Act(ActKind.forward, 5)]);
    expect(r.frames.last.bumped, isTrue);
    expect(r.time, 1.5);
  });

  test('turbo drives a cell in 0.7s and adds its cost', () {
    final l = lv(['>..*']);
    final r = runArena(l, [Act(ActKind.forward, 3)], chosen: {Part.turbo});
    expect(r.time, closeTo(2.1, 1e-9));
    expect(r.parts, 2.0);
  });

  test('pick and put down into the matching bin only', () {
    final good = lv(['>rR']);
    expect(runArena(good, [Act(ActKind.pick), Act(ActKind.forward, 1), Act(ActKind.drop)]).solved, isTrue);
    final wrong = lv(['>rBR']);
    final r = runArena(wrong, [Act(ActKind.pick), Act(ActKind.forward, 1), Act(ActKind.drop)]);
    expect(r.solved, isFalse);
  });

  test('gripper is fitted automatically on levels with items', () {
    expect(lv(['>rR']).required, {Part.gripper});
    expect(lv(['>.c.x']).required, {Part.plow});
    expect(lv(['>..*']).required, isEmpty);
  });

  test('crates are pushed onto targets', () {
    final l = lv(['>c.x']);
    final r = runArena(l, [Act(ActKind.forward, 2)]);
    expect(r.solved, isTrue);
    expect(r.time, closeTo(2.6, 1e-9));
  });

  test('build spots need an item', () {
    final l = lv(['>yo']);
    final r = runArena(l, [Act(ActKind.pick), Act(ActKind.drop)]);
    // dropped back where it was picked up: front is the item cell, not the spot.
    expect(r.solved, isFalse);
  });

  test('conditions need the Sensor and loops are limited', () {
    final l = lv(['>...*']);
    final prog = [Until(Cond.onFinish, body: [Act(ActKind.forward, 1)])];
    expect(runArena(l, prog).error, contains('Sensor'));
    final ok = runArena(l, prog, chosen: {Part.sensor});
    expect(ok.solved, isTrue);
    expect(ok.parts, 1.0);
    // 0.1 s per check: 5 checks, 4 cells.
    expect(ok.time, closeTo(4.5, 1e-9));
    final endless = [Until(Cond.onFinish, body: [Act(ActKind.left)])];
    expect(runArena(l, endless, chosen: {Part.sensor}).error, isNotNull);
  });

  test('repeat counts one block plus what is inside', () {
    final p = [Repeat(4, [Act(ActKind.forward, 2), Act(ActKind.right)])];
    expect(countBlocks(p), 3);
    expect(programDepth(p), 1);
  });

  test('rules reject bad programs', () {
    final l = lv(['>..*']);
    expect(runArena(l, []).error, isNotNull);
    expect(runArena(l, [Act(ActKind.forward, 12)]).error, contains('1 to 9'));
    expect(runArena(l, [Repeat(31, [Act(ActKind.left)])]).error, contains('30'));
  });

  test('rank key orders by score, then blocks, then parts', () {
    final a = runArena(lv(['>..*']), [Act(ActKind.forward, 3)]);
    final b = runArena(lv(['>..*']), [Act(ActKind.forward, 1), Act(ActKind.forward, 1), Act(ActKind.forward, 1)]);
    expect(a.rankKey < b.rankKey, isTrue);
  });

  group('text modes', () {
    test('python parses loops, sensors and if/else', () {
      const src = '''
for _ in range(4):
    forward(2)
    turn_right()
while not at_goal():
    if front_clear():
        forward(1)
    else:
        turn_left()
''';
      final p = parseProgram(src, Lang.python);
      expect(p.length, 2);
      expect(p[0], isA<Repeat>());
      final u = p[1] as Until;
      expect(u.cond, Cond.onFinish);
      expect(u.negate, isFalse);
      expect(countBlocks(p), 7);
    });

    test('C parses the same program with the same block count', () {
      const src = '''
void setup() {}
void mission() {
  for (int i = 0; i < 4; i++) { forward(2); turnRight(); }
  while (!atGoal()) {
    if (frontClear()) { forward(1); } else { turnLeft(); }
  }
}
void loop() {}
''';
      expect(countBlocks(parseProgram(src, Lang.c)), 7);
    });

    test('errors name the line and suggest a fix', () {
      try {
        parseProgram('forward(1)\nforwad(2)', Lang.python);
        fail('should throw');
      } on LangError catch (e) {
        expect(e.line, 2);
        expect(e.message, contains('Did you mean forward'));
      }
      try {
        parseProgram('forward(1)', Lang.c);
        fail('should throw');
      } on LangError catch (e) {
        expect(e.message, contains('semicolon'));
      }
      expect(() => parseProgram('x' * 9000, Lang.python), throwsA(isA<LangError>()));
    });

    test('random text never crashes the parsers', () {
      final chars = 'forward(turn_left)pick drop\n    {};!for while if else 0123456789#/*'.split('');
      var seed = 7;
      int next(int n) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        return seed % n;
      }
      for (var i = 0; i < 1500; i++) {
        final s = String.fromCharCodes([for (var k = 0; k < next(80); k++) chars[next(chars.length)].codeUnitAt(0)]);
        for (final lang in Lang.values) {
          try {
            parseProgram(s, lang);
          } on LangError {
            // fine: a clear error
          }
        }
      }
    });

    test('every reference program round-trips through both languages with the same score', () {
      for (final id in arenaLevelIds) {
        final level = arenaLevel(id);
        final par = level.par!;
        final base = runArena(level, par, chosen: {Part.sensor});
        for (final lang in Lang.values) {
          final text = programToText(par, lang);
          final back = parseProgram(text, lang);
          final r = runArena(level, back, chosen: {Part.sensor});
          expect(r.score, closeTo(base.score, 1e-9), reason: '$id ${lang.name}');
          expect(r.solved, isTrue, reason: '$id ${lang.name}');
        }
      }
    });
  });
}
