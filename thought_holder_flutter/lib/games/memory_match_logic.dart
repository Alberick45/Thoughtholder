import 'dart:math';

enum FlipResult { ignored, first, match, mismatch }

/// Rules for the card-matching memory game. No Flutter in here so it is easy to test.
class MemoryMatch {
  final int pairs;
  final List<int> faces; // which picture each card hides
  final List<bool> matched;
  final List<bool> faceUp;
  int moves = 0;
  int? _first;
  List<int>? _pendingMismatch;

  MemoryMatch(this.pairs, [Random? rng])
      : faces = _deal(pairs, rng ?? Random()),
        matched = List<bool>.filled(pairs * 2, false),
        faceUp = List<bool>.filled(pairs * 2, false);

  static List<int> _deal(int pairs, Random rng) {
    final list = [for (var i = 0; i < pairs; i++) ...[i, i]];
    list.shuffle(rng);
    return list;
  }

  int get cardCount => pairs * 2;
  bool get won => matched.every((m) => m);
  int get matchedPairs => matched.where((m) => m).length ~/ 2;

  /// True while two different cards are showing and waiting to be turned back.
  bool get waitingToHide => _pendingMismatch != null;

  /// Turns a card. Returns what happened so the screen can react.
  FlipResult flip(int index) {
    if (index < 0 || index >= cardCount) return FlipResult.ignored;
    if (_pendingMismatch != null || matched[index] || faceUp[index]) return FlipResult.ignored;
    faceUp[index] = true;
    final first = _first;
    if (first == null) {
      _first = index;
      return FlipResult.first;
    }
    moves++;
    _first = null;
    if (faces[first] == faces[index]) {
      matched[first] = true;
      matched[index] = true;
      return FlipResult.match;
    }
    _pendingMismatch = [first, index];
    return FlipResult.mismatch;
  }

  /// Turns the two non-matching cards back over.
  void hideMismatch() {
    final p = _pendingMismatch;
    if (p == null) return;
    for (final i in p) {
      faceUp[i] = false;
    }
    _pendingMismatch = null;
  }

  /// 3 stars for a sharp memory, 1 for just finishing.
  int get stars {
    if (moves <= pairs + pairs ~/ 2) return 3;
    if (moves <= pairs * 2 + 1) return 2;
    return 1;
  }

  /// Higher is better; used for the saved best.
  int get score => won ? max(10, pairs * 100 - moves * 10) : 0;
}
