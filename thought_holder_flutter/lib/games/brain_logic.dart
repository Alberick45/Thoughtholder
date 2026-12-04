import 'dart:math';
import 'brain_content.dart';

/// One multiple-choice question.
class QuizQuestion {
  final String? detail; // a scene or extra line shown above the prompt
  final String prompt;
  final List<String> options;
  final int correct;
  final String? explain;
  const QuizQuestion({
    this.detail,
    required this.prompt,
    required this.options,
    required this.correct,
    this.explain,
  });

  /// Same question with the options in a random order.
  QuizQuestion shuffled(Random rng) {
    final order = List<int>.generate(options.length, (i) => i)..shuffle(rng);
    return QuizQuestion(
      detail: detail,
      prompt: prompt,
      options: [for (final i in order) options[i]],
      correct: order.indexOf(correct),
      explain: explain,
    );
  }
}

/// Keeps score through a list of questions.
class QuizSession {
  final List<QuizQuestion> questions;
  int index = 0;
  int correct = 0;
  int streak = 0;
  int bestStreak = 0;
  int? picked; // choice made on the current question, null until answered

  QuizSession(this.questions);

  bool get finished => index >= questions.length;
  QuizQuestion get current => questions[index];
  bool get answered => picked != null;

  /// Returns true if the choice was right. Ignored once answered.
  bool answer(int choice) {
    if (finished || answered) return false;
    picked = choice;
    final ok = choice == current.correct;
    if (ok) {
      correct++;
      streak++;
      if (streak > bestStreak) bestStreak = streak;
    } else {
      streak = 0;
    }
    return ok;
  }

  void next() {
    if (!answered) return;
    picked = null;
    index++;
  }
}

// ---------------------------------------------------------------- questions

List<int> _wrongNumbers(Random rng, int answer) {
  final pool = <int>{
    answer + 1, answer - 1, answer + 2, answer - 2, answer + 10, answer - 10,
    answer + 3 + rng.nextInt(6), answer - 3 - rng.nextInt(4),
  }..removeWhere((n) => n == answer || n < 0);
  final list = pool.toList()..shuffle(rng);
  var extra = answer + 11;
  while (list.length < 3) {
    if (!list.contains(extra) && extra != answer) list.add(extra);
    extra++;
  }
  return list.take(3).toList();
}

QuizQuestion _numeric(Random rng, String prompt, int answer, {String? detail}) {
  final wrong = _wrongNumbers(rng, answer);
  return QuizQuestion(
    detail: detail,
    prompt: prompt,
    options: ['$answer', ...wrong.map((n) => '$n')],
    correct: 0,
  ).shuffled(rng);
}

/// Mental maths that gets harder as [i] grows.
QuizQuestion mathQuestion(Random rng, int i) {
  int a, b;
  if (i < 4) {
    if (rng.nextBool()) {
      a = 2 + rng.nextInt(12);
      b = 2 + rng.nextInt(12);
      return _numeric(rng, '$a + $b', a + b);
    }
    a = 8 + rng.nextInt(12);
    b = 1 + rng.nextInt(a - 1);
    return _numeric(rng, '$a − $b', a - b);
  }
  if (i < 9) {
    switch (rng.nextInt(3)) {
      case 0:
        a = 20 + rng.nextInt(60);
        b = 10 + rng.nextInt(40);
        return _numeric(rng, '$a + $b', a + b);
      case 1:
        a = 40 + rng.nextInt(60);
        b = 5 + rng.nextInt(a - 10);
        return _numeric(rng, '$a − $b', a - b);
      default:
        a = 2 + rng.nextInt(8);
        b = 2 + rng.nextInt(8);
        return _numeric(rng, '$a × $b', a * b);
    }
  }
  if (i < 16) {
    switch (rng.nextInt(3)) {
      case 0:
        a = 3 + rng.nextInt(10);
        b = 3 + rng.nextInt(10);
        return _numeric(rng, '$a × $b', a * b);
      case 1:
        a = 100 + rng.nextInt(100);
        b = 20 + rng.nextInt(80);
        return _numeric(rng, '$a − $b', a - b);
      default:
        a = 100 + rng.nextInt(400);
        b = 30 + rng.nextInt(200);
        return _numeric(rng, '$a + $b', a + b);
    }
  }
  switch (rng.nextInt(3)) {
    case 0:
      b = 2 + rng.nextInt(11);
      final q = 2 + rng.nextInt(11);
      return _numeric(rng, '${b * q} ÷ $b', q);
    case 1:
      a = 3 + rng.nextInt(10);
      b = 3 + rng.nextInt(10);
      final c = 2 + rng.nextInt(20);
      return _numeric(rng, '$a × $b + $c', a * b + c);
    default:
      a = 3 + rng.nextInt(10);
      b = 3 + rng.nextInt(10);
      final c = 1 + rng.nextInt(a * b - 1);
      return _numeric(rng, '$a × $b − $c', a * b - c);
  }
}

/// Level 1 starts easy; every level starts the ramp a few steps further on.
List<QuizQuestion> mathQuestions(Random rng, int count, {int level = 1}) =>
    [for (var i = 0; i < count; i++) mathQuestion(rng, i + (level - 1) * 4)];

/// "What comes next?" number patterns.
QuizQuestion seriesQuestion(Random rng, int i, {int level = 1}) {
  final kinds = level >= 3 ? 8 : (i < 3 ? 2 : 6);
  final kind = rng.nextInt(kinds);
  final List<int> terms;
  switch (kind) {
    case 0: // add the same amount
      final s = 1 + rng.nextInt(20), d = 2 + rng.nextInt(8);
      terms = [for (var k = 0; k < 5; k++) s + d * k];
    case 1: // times the same amount
      final s = 1 + rng.nextInt(4), r = 2 + rng.nextInt(2);
      terms = [for (var k = 0; k < 5; k++) s * pow(r, k).toInt()];
    case 2: // the step grows by one each time
      final s = rng.nextInt(10);
      terms = [s];
      for (var k = 1; k < 5; k++) {
        terms.add(terms.last + k);
      }
    case 3: // squares
      final s = 1 + rng.nextInt(5);
      terms = [for (var k = 0; k < 5; k++) (s + k) * (s + k)];
    case 4: // up a, down b, repeat
      final a = 3 + rng.nextInt(7), b = 1 + rng.nextInt(a - 2);
      terms = [10 + rng.nextInt(10)];
      for (var k = 1; k < 5; k++) {
        terms.add(terms.last + (k.isOdd ? a : -b));
      }
    case 6: // double it, then add one
      final s = 1 + rng.nextInt(4);
      terms = [s];
      for (var k = 1; k < 5; k++) {
        terms.add(terms.last * 2 + 1);
      }
    case 7: // cubes
      final s = 1 + rng.nextInt(3);
      terms = [for (var k = 0; k < 5; k++) pow(s + k, 3).toInt()];
    default: // each number is the sum of the previous two
      final x = 1 + rng.nextInt(4), y = 1 + rng.nextInt(5);
      terms = [x, y];
      while (terms.length < 5) {
        terms.add(terms[terms.length - 1] + terms[terms.length - 2]);
      }
  }
  final shown = terms.take(4).join(', ');
  return _numeric(rng, '$shown, ?', terms[4], detail: 'What comes next?');
}

List<QuizQuestion> seriesQuestions(Random rng, int count, {int level = 1}) =>
    [for (var i = 0; i < count; i++) seriesQuestion(rng, i, level: level)];

List<T> _pick<T>(Random rng, List<T> from, int n) => ([...from]..shuffle(rng)).take(n).toList();

/// Picks [n] items for a level. Items are ordered easy to hard by [hardness];
/// each level moves the window along so new levels bring new, harder items.
List<T> _pickForLevel<T>(Random rng, List<T> bank, int n, int level, int Function(T) hardness) {
  final sorted = [...bank]..sort((a, b) => hardness(a).compareTo(hardness(b)));
  final window = min(sorted.length, max(n * 3, 24));
  final span = max(1, sorted.length - window + 1);
  final start = ((level - 1) * (n ~/ 2 + 2)) % span;
  return _pick(rng, sorted.sublist(start, start + window), min(n, window));
}

List<QuizQuestion> vocabQuestions(Random rng, int count, {int level = 1}) {
  final words = _pickForLevel(rng, vocabBank, count, level, (w) => w.$1.length);
  return [
    for (final w in words)
      () {
        final others = _pick(rng, vocabBank.where((o) => o.$1 != w.$1).toList(), 3);
        return QuizQuestion(
          detail: 'Word Sprint',
          prompt: 'What does "${w.$1}" mean?',
          options: [w.$2, ...others.map((o) => o.$2)],
          correct: 0,
          explain: '"${w.$1}" means ${w.$2}.',
        ).shuffled(rng);
      }(),
  ];
}

List<QuizQuestion> spellingQuestions(Random rng, int count, {int level = 1}) {
  final items = _pickForLevel(rng, spellingBank, count, level, (s) => s.$1.length);
  return [
    for (final s in items)
      QuizQuestion(
        detail: 'Spell Check',
        prompt: 'Which spelling is right?',
        options: [s.$1, ...s.$2],
        correct: 0,
        explain: 'It is spelled "${s.$1}".',
      ).shuffled(rng),
  ];
}

String scramble(Random rng, String word) {
  final letters = word.split('');
  var out = word;
  var tries = 0;
  while (out == word && tries++ < 20) {
    letters.shuffle(rng);
    out = letters.join();
  }
  return out;
}

List<QuizQuestion> unscrambleQuestions(Random rng, int count, {int level = 1}) {
  final words = _pickForLevel(rng, unscrambleWords, count, level, (w) => w.length);
  return [
    for (final w in words)
      () {
        final same = unscrambleWords.where((o) => o != w && o.length == w.length).toList();
        final rest = unscrambleWords.where((o) => o != w && o.length != w.length).toList();
        final wrong = [..._pick(rng, same, 3)];
        if (wrong.length < 3) wrong.addAll(_pick(rng, rest, 3 - wrong.length));
        return QuizQuestion(
          detail: 'Which word is hiding here?',
          prompt: scramble(rng, w).toUpperCase().split('').join(' '),
          options: [w, ...wrong],
          correct: 0,
          explain: 'The word is "$w".',
        ).shuffled(rng);
      }(),
  ];
}

List<QuizQuestion> empathyQuestions(Random rng, int count, {int level = 1}) {
  final items = _pickForLevel(rng, empathyBank, count, level, (e) => e.scene.length);
  return [
    for (final e in items)
      QuizQuestion(detail: e.scene, prompt: e.question, options: e.options, correct: 0, explain: e.why)
          .shuffled(rng),
  ];
}

// ------------------------------------------------------------- Fast Fingers

/// Tap the lit square before it fades. It fades faster as you improve.
class FastFingers {
  static const cells = 9;
  static const seconds = 30;
  final Random rng;
  int hits = 0;
  int misses = 0;
  int streak = 0;
  int? target;
  FastFingers([Random? rng]) : rng = rng ?? Random();

  int get windowMs => max(520, 1200 - hits * 25);

  int nextTarget() {
    int t;
    do {
      t = rng.nextInt(cells);
    } while (t == target);
    return target = t;
  }

  bool tap(int cell) {
    if (cell == target) {
      hits++;
      streak++;
      target = null;
      return true;
    }
    misses++;
    streak = 0;
    return false;
  }

  void timeout() {
    misses++;
    streak = 0;
    target = null;
  }

  int get score => hits;
}

// --------------------------------------------------------------- Odd Letter

/// A grid full of one letter with a lookalike hiding in it.
class OddRound {
  final int size;
  final int oddIndex;
  final String base;
  final String odd;
  const OddRound(this.size, this.oddIndex, this.base, this.odd);
}

const oddLetterPairs = <(String, String)>[
  ('O', 'Q'), ('E', 'F'), ('b', 'd'), ('p', 'q'), ('M', 'N'), ('C', 'G'),
  ('P', 'R'), ('U', 'V'), ('h', 'n'), ('S', '5'), ('B', '8'), ('Z', '2'),
];

OddRound oddRound(Random rng, int solved) {
  final size = min(7, 3 + solved ~/ 3);
  final pair = oddLetterPairs[rng.nextInt(oddLetterPairs.length)];
  final flip = rng.nextBool();
  return OddRound(size, rng.nextInt(size * size), flip ? pair.$1 : pair.$2, flip ? pair.$2 : pair.$1);
}
