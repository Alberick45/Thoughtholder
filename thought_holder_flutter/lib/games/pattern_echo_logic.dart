import 'dart:math';

enum EchoInput { wrong, correct, roundDone }

/// Rules for the "repeat the pattern" memory game. Pure Dart, easy to test.
class PatternEcho {
  static const int pads = 4;
  final Random _rng;
  final List<int> sequence = [];
  int _pos = 0;

  PatternEcho([Random? rng]) : _rng = rng ?? Random();

  /// How many rounds were finished. This is the score.
  int get score => sequence.isEmpty ? 0 : sequence.length - 1;
  int get length => sequence.length;
  int get position => _pos;

  /// Adds one more step and rewinds the player's place.
  void nextRound() {
    sequence.add(_rng.nextInt(pads));
    _pos = 0;
  }

  void reset() {
    sequence.clear();
    _pos = 0;
  }

  /// The player pressed a pad.
  EchoInput press(int pad) {
    if (sequence.isEmpty || _pos >= sequence.length) return EchoInput.wrong;
    if (sequence[_pos] != pad) return EchoInput.wrong;
    _pos++;
    return _pos == sequence.length ? EchoInput.roundDone : EchoInput.correct;
  }

  /// How long each light stays on; gets quicker as the pattern grows.
  Duration get stepTime {
    final ms = (620 - length * 22).clamp(260, 620);
    return Duration(milliseconds: ms);
  }
}
