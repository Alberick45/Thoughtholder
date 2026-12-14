import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import '../utils/pointer_style.dart';
import 'brain_logic.dart';
import 'daily_game.dart';
import 'revive_flow.dart';
import 'game_widgets.dart';
import 'mind_sfx.dart';
import 'progress_widgets.dart';
import '../utils/sub_steps.dart' show formatClock;

/// Everything that makes one quiz-style brain game different from another.
class QuizConfig {
  final String id; // best-score key
  final String title;
  final String intro;
  final IconData icon;
  final Color tint;
  final int count; // questions in a round
  final int? totalSeconds; // set for a timed sprint
  final bool alwaysExplain; // show the explanation even when right
  final List<QuizQuestion> Function(Random rng, int count, int level) build;
  const QuizConfig({
    required this.id,
    required this.title,
    required this.intro,
    required this.icon,
    required this.tint,
    required this.build,
    this.count = 10,
    this.totalSeconds,
    this.alwaysExplain = false,
  });
}

class QuizGames {
  static final wordSprint = QuizConfig(
    id: 'word_sprint',
    title: 'Word Sprint',
    intro: 'Pick the right meaning. Wrong answers show you the word so you learn it.',
    icon: Icons.menu_book_rounded,
    tint: const Color(0xFF7E57C2),
    build: (r, c, l) => vocabQuestions(r, c, level: l),
  );
  static final spellCheck = QuizConfig(
    id: 'spell_check',
    title: 'Spell Check',
    intro: 'Three spellings, one is right. Trains the words people trip on most.',
    icon: Icons.spellcheck_rounded,
    tint: const Color(0xFF5C6BC0),
    build: (r, c, l) => spellingQuestions(r, c, level: l),
  );
  static final unscramble = QuizConfig(
    id: 'unscramble',
    title: 'Unscramble',
    intro: 'The letters are mixed up. Which word is hiding?',
    icon: Icons.shuffle_rounded,
    tint: const Color(0xFF29B6F6),
    build: (r, c, l) => unscrambleQuestions(r, c, level: l),
  );
  static final quickMath = QuizConfig(
    id: 'quick_math',
    title: 'Quick Math',
    intro: '60 seconds. Answer as many as you can. It gets harder as you go.',
    icon: Icons.calculate_rounded,
    tint: const Color(0xFFFF7043),
    count: 80,
    totalSeconds: 60,
    build: (r, c, l) => mathQuestions(r, c, level: l),
  );
  static final numberSeries = QuizConfig(
    id: 'number_series',
    title: 'Number Series',
    intro: 'Find the rule behind the numbers, then say what comes next.',
    icon: Icons.timeline_rounded,
    tint: const Color(0xFFFFA726),
    build: (r, c, l) => seriesQuestions(r, c, level: l),
  );
  static final walkInTheirShoes = QuizConfig(
    id: 'empathy',
    title: 'Walk in Their Shoes',
    intro: 'Short real-life scenes. See it from the other person\'s side and pick the most understanding answer.',
    icon: Icons.diversity_1_rounded,
    tint: const Color(0xFFEC407A),
    count: 8,
    alwaysExplain: true,
    build: (r, c, l) => empathyQuestions(r, c, level: l),
  );
}

enum _Phase { ready, playing, over }

class QuizGameScreen extends StatefulWidget {
  final QuizConfig config;
  const QuizGameScreen({super.key, required this.config});
  @override
  State<QuizGameScreen> createState() => _QuizGameScreenState();
}

class _QuizGameScreenState extends State<QuizGameScreen> {
  final Random _rng = Random();
  final FocusNode _focus = FocusNode();
  _Phase _phase = _Phase.ready;
  QuizSession? _session;
  Timer? _clock;
  Timer? _advance;
  int _left = 0;
  bool _newBest = false;
  final Stopwatch _watch = Stopwatch();

  QuizConfig get cfg => widget.config;

  int _level = 1; // the level being played
  bool _passed = false; // this round earned the next level

  /// Longer rounds as levels climb (timed sprints keep their clock instead).
  int _countFor(int level) => cfg.totalSeconds != null ? cfg.count : cfg.count + min(5, (level - 1) ~/ 2);

  /// Fine score to clear a level: 7 in 10 right, or a rising target in a sprint.
  bool _clears(QuizSession s) => cfg.totalSeconds != null
      ? s.correct >= 12 + 3 * (_level - 1)
      : s.correct * 10 >= s.questions.length * 7;

  @override
  void initState() {
    super.initState();
    _level = context.read<SettingsService>().gameLevel(cfg.id);
  }

  @override
  void dispose() {
    _clock?.cancel();
    _advance?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _start() {
    _clock?.cancel();
    _advance?.cancel();
    _session = QuizSession(cfg.build(_rng, _countFor(_level), _level));
    _passed = false;
    _newBest = false;
    _watch
      ..reset()
      ..start();
    _left = cfg.totalSeconds ?? 0;
    setState(() => _phase = _Phase.playing);
    if (cfg.totalSeconds != null) {
      _clock = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _left--);
        if (_left <= 0) _finish();
      });
    }
  }

  Future<void> _finish() async {
    _clock?.cancel();
    _advance?.cancel();
    _watch.stop();
    final s = _session!;
    playMindSfx(context, s.correct > 0 ? MindSfx.win : MindSfx.over);
    final settings = context.read<SettingsService>();
    final best = await settings.recordGameScore(cfg.id, s.correct);
    final passed = _clears(s);
    if (passed) await settings.setGameLevel(cfg.id, _level + 1);
    // Hearts are lives: a round you do not clear costs one.
    if (!passed) await settings.spendHeart();
    if (!mounted) return;
    setState(() {
      _phase = _Phase.over;
      _newBest = best;
      _passed = passed;
    });
  }

  void _pick(int choice) {
    final s = _session;
    if (_phase != _Phase.playing || s == null || s.answered || s.finished) return;
    final ok = s.answer(choice);
    playMindSfx(context, ok ? MindSfx.right : MindSfx.wrong);
    setState(() {});
    final manual = s.current.explain != null && (cfg.alwaysExplain || !ok);
    if (!manual) {
      _advance = Timer(const Duration(milliseconds: 650), _next);
    }
  }

  void _next() {
    final s = _session;
    if (!mounted || s == null || !s.answered) return;
    s.next();
    if (s.finished) {
      _finish();
    } else {
      setState(() {});
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final s = _session;
    if (_phase != _Phase.playing || s == null || s.finished) return KeyEventResult.ignored;
    final digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    final i = digits.indexOf(e.logicalKey);
    if (i >= 0 && i < s.current.options.length && !s.answered) {
      _pick(i);
      return KeyEventResult.handled;
    }
    if (s.answered && (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.space)) {
      _advance?.cancel();
      _next();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    return Scaffold(
      appBar: AppBar(title: Text(cfg.title)),
      body: SafeArea(
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: switch (_phase) {
                  _Phase.ready => _ready(colors, settings),
                  _Phase.playing => _playing(colors),
                  _Phase.over => _over(colors, settings),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ready(AppColors colors, SettingsService settings) {
    final best = settings.gameBest(cfg.id);
    return ListView(children: [
      const SizedBox(height: 24),
      Center(
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: cfg.tint.withValues(alpha: .18),
            shape: BoxShape.circle,
            border: Border.all(color: cfg.tint, width: 2),
          ),
          child: Icon(cfg.icon, size: 42, color: cfg.tint),
        ),
      ),
      const SizedBox(height: 18),
      Text(cfg.title,
          textAlign: TextAlign.center,
          style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Text(cfg.intro,
          textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 15, height: 1.45)),
      const SizedBox(height: 8),
      Tag('Level $_level', color: cfg.tint),
      const SizedBox(height: 6),
      if (best > 0)
        Text('Best: $best', textAlign: TextAlign.center, style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
      const SizedBox(height: 24),
      SizedBox(
        height: 54,
        child: FilledButton(
          onPressed: _start,
          child: Text('Start', style: appFont(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
      ),
    ]);
  }

  Widget _playing(AppColors colors) {
    final s = _session!;
    final q = s.current;
    final timed = cfg.totalSeconds != null;
    final done = s.answered;
    final right = done && s.picked == q.correct;
    final manual = done && q.explain != null && (cfg.alwaysExplain || !right);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text(timed ? 'Score ${s.correct}' : 'Question ${s.index + 1} of ${s.questions.length}',
            style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800)),
        const Spacer(),
        if (s.streak >= 2) Tag('${s.streak} in a row', color: colors.gold),
        if (!timed) ...[
          const SizedBox(width: 8),
          GameClock(watch: _watch, colors: colors),
        ],
        if (timed) ...[
          const SizedBox(width: 8),
          Tag('${_left}s', color: _left <= 10 ? colors.bad : cfg.tint),
        ],
      ]),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: timed ? (_left / cfg.totalSeconds!).clamp(0, 1) : s.index / s.questions.length,
        minHeight: 6,
        borderRadius: BorderRadius.circular(3),
        color: cfg.tint,
        backgroundColor: colors.line,
      ),
      Expanded(
        child: ListView(children: [
          const SizedBox(height: 18),
          if (q.detail != null)
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: cfg.tint.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cfg.tint.withValues(alpha: .4)),
              ),
              child: Text(q.detail!, style: appFont(color: colors.text, fontSize: 15, height: 1.45)),
            ),
          Text(q.prompt,
              style: appFont(
                  color: colors.text,
                  fontSize: timed || q.options.length > 3 && q.prompt.length < 24 ? 30 : 19,
                  fontWeight: FontWeight.w800,
                  height: 1.3)),
          const SizedBox(height: 16),
          for (var i = 0; i < q.options.length; i++) _option(colors, q, i),
          if (manual) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: right ? colors.ok : colors.bad),
              ),
              child: Text(q.explain!, style: appFont(color: colors.text, fontSize: 14, height: 1.45)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: () {
                  _advance?.cancel();
                  _next();
                },
                child: Text(s.index + 1 >= s.questions.length ? 'See my result' : 'Next',
                    style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }

  Widget _option(AppColors colors, QuizQuestion q, int i) {
    final s = _session!;
    final done = s.answered;
    final isRight = i == q.correct;
    final isPicked = s.picked == i;
    Color border = colors.line;
    Color fill = colors.card;
    if (done && isRight) {
      border = colors.ok;
      fill = colors.ok.withValues(alpha: .14);
    } else if (done && isPicked) {
      border = colors.bad;
      fill = colors.bad.withValues(alpha: .14);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: 'Option ${i + 1}: ${q.options[i]}',
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            mouseCursor: PointerStyle.hover,
            onTap: done ? null : () => _pick(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border, width: done && (isRight || isPicked) ? 2 : 1),
              ),
              child: Row(children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cfg.tint.withValues(alpha: .18),
                  ),
                  child: Text('${i + 1}', style: appFont(color: cfg.tint, fontSize: 13, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(q.options[i], style: appFont(color: colors.text, fontSize: 16, height: 1.3)),
                ),
                if (done && isRight) Icon(Icons.check_circle, color: colors.ok),
                if (done && isPicked && !isRight) Icon(Icons.cancel, color: colors.bad),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _over(AppColors colors, SettingsService settings) {
    final s = _session!;
    final total = cfg.totalSeconds != null ? s.index + (s.answered ? 1 : 0) : s.questions.length;
    return ListView(children: [
      const SizedBox(height: 28),
      Icon(cfg.icon, size: 56, color: cfg.tint),
      const SizedBox(height: 12),
      Text(cfg.totalSeconds != null ? '${s.correct} right' : '${s.correct} of $total',
          textAlign: TextAlign.center,
          style: appFont(color: colors.text, fontSize: 34, fontWeight: FontWeight.w800)),
      if (_passed) Center(child: Tag('Level $_level cleared!', color: colors.ok)),
      const SizedBox(height: 6),
      Text(_message(s), textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 15, height: 1.4)),
      if (cfg.totalSeconds == null)
        Text('Time ${formatClock(_watch.elapsed)}',
            textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 13)),
      const SizedBox(height: 10),
      if (_newBest) Center(child: Tag('New best!', color: colors.ok)),
      if (!_newBest && settings.gameBest(cfg.id) > 0)
        Text('Best: ${settings.gameBest(cfg.id)}',
            textAlign: TextAlign.center, style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
      GameResultFooter(colors: colors, gameId: cfg.id, score: s.correct),
      if (!_passed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Hearts left: ${settings.hearts}',
              textAlign: TextAlign.center, style: appFont(color: colors.bad, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
      const SizedBox(height: 18),
      _nextButton(settings),
    ]);
  }

  /// Next level after a clear. After a loss: try again while hearts last, then a revive, then done for today.
  Widget _nextButton(SettingsService settings) {
    final step = _passed
        ? AfterLoss.playAgain
        : afterLoss(heartsLeft: settings.hearts, revivesUsedToday: settings.revivesUsedToday);
    final String label;
    final VoidCallback onTap;
    switch (step) {
      case AfterLoss.playAgain:
        label = _passed ? 'Next level (${_level + 1})' : 'Try level $_level again';
        onTap = () {
          if (_passed) _level++;
          _start();
        };
      case AfterLoss.revive:
        label = 'Revive (${ReviveRules.costFor(settings.revivesUsedToday)} coins)';
        onTap = () async {
          if (await offerRevive(context, settings) && mounted) _start();
        };
      case AfterLoss.doneForToday:
        label = 'Done for today';
        onTap = () => Navigator.of(context).maybePop();
    }
    return SizedBox(
      height: 52,
      child: FilledButton(onPressed: onTap, child: Text(label, style: appFont(fontSize: 17, fontWeight: FontWeight.w800))),
    );
  }

  String _message(QuizSession s) {
    if (cfg.totalSeconds != null) {
      return s.correct >= 25 ? 'Lightning fast.' : s.correct >= 12 ? 'Sharp work. Try to beat it.' : 'Warm-up done. It gets quicker each round.';
    }
    final share = s.correct / s.questions.length;
    if (share >= .9) return 'Excellent. That is hard to beat.';
    if (share >= .6) return 'Good round. Each play makes the next easier.';
    return 'Every round teaches something. Try again.';
  }
}
