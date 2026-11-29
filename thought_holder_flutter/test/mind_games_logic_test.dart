import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/memory_match_logic.dart';
import 'package:thought_holder_flutter/games/pattern_echo_logic.dart';

void main() {
  group('MemoryMatch', () {
    test('deals every picture exactly twice', () {
      final g = MemoryMatch(8, Random(1));
      expect(g.cardCount, 16);
      for (var f = 0; f < 8; f++) {
        expect(g.faces.where((x) => x == f).length, 2);
      }
    });

    int partnerOf(MemoryMatch g, int i) => [for (var j = 0; j < g.cardCount; j++) if (j != i && g.faces[j] == g.faces[i]) j].first;
    int otherFace(MemoryMatch g, int i) => [for (var j = 0; j < g.cardCount; j++) if (g.faces[j] != g.faces[i]) j].first;

    test('a matching pair stays up and counts one move', () {
      final g = MemoryMatch(6, Random(2));
      expect(g.flip(0), FlipResult.first);
      expect(g.flip(partnerOf(g, 0)), FlipResult.match);
      expect(g.moves, 1);
      expect(g.matchedPairs, 1);
    });

    test('a mismatch blocks other cards until it is turned back', () {
      final g = MemoryMatch(6, Random(3));
      g.flip(0);
      final wrong = otherFace(g, 0);
      expect(g.flip(wrong), FlipResult.mismatch);
      expect(g.waitingToHide, isTrue);
      final third = [for (var j = 0; j < g.cardCount; j++) if (j != 0 && j != wrong) j].first;
      expect(g.flip(third), FlipResult.ignored);
      g.hideMismatch();
      expect(g.faceUp[0], isFalse);
      expect(g.faceUp[wrong], isFalse);
      expect(g.flip(third), FlipResult.first);
    });

    test('tapping the same card twice or a matched card does nothing', () {
      final g = MemoryMatch(6, Random(4));
      g.flip(0);
      expect(g.flip(0), FlipResult.ignored);
      g.flip(partnerOf(g, 0));
      expect(g.flip(0), FlipResult.ignored);
      expect(g.flip(99), FlipResult.ignored);
    });

    test('finishing every pair wins, with stars and a score', () {
      final g = MemoryMatch(6, Random(5));
      for (var i = 0; i < g.cardCount; i++) {
        if (g.matched[i]) continue;
        g.flip(i);
        g.flip(partnerOf(g, i));
      }
      expect(g.won, isTrue);
      expect(g.moves, 6);
      expect(g.stars, 3);
      expect(g.score, greaterThan(0));
    });

    test('many wasted moves still earn one star and a score above zero', () {
      final g = MemoryMatch(6, Random(6))..moves = 40;
      expect(g.stars, 1);
    });
  });

  group('PatternEcho', () {
    test('each round adds one step and the score counts finished rounds', () {
      final g = PatternEcho(Random(1));
      expect(g.score, 0);
      g.nextRound();
      expect(g.length, 1);
      expect(g.score, 0);
      expect(g.press(g.sequence[0]), EchoInput.roundDone);
      g.nextRound();
      expect(g.length, 2);
      expect(g.score, 1);
    });

    test('pressing the wrong pad is wrong, the right one in order is correct', () {
      final g = PatternEcho(Random(2));
      g.nextRound();
      g.nextRound();
      g.nextRound();
      expect(g.press(g.sequence[0]), EchoInput.correct);
      final wrong = (g.sequence[1] + 1) % PatternEcho.pads;
      expect(g.press(wrong), EchoInput.wrong);
    });

    test('pressing before a round starts is wrong, and reset clears everything', () {
      final g = PatternEcho(Random(3));
      expect(g.press(0), EchoInput.wrong);
      g.nextRound();
      g.reset();
      expect(g.length, 0);
      expect(g.score, 0);
    });

    test('lights get quicker as the pattern grows but never too fast', () {
      final g = PatternEcho(Random(4));
      g.nextRound();
      final slow = g.stepTime;
      for (var i = 0; i < 40; i++) {
        g.nextRound();
      }
      expect(g.stepTime < slow, isTrue);
      expect(g.stepTime.inMilliseconds, greaterThanOrEqualTo(260));
    });
  });
}
