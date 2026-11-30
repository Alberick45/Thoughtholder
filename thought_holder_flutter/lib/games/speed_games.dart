import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import '../utils/pointer_style.dart';
import 'brain_logic.dart';
import 'game_widgets.dart';
import 'mind_sfx.dart';
import 'progress_widgets.dart';

enum _Phase { ready, playing, over }

/// Shared shell for the two 30-second speed games.
abstract class _TimedState<T extends StatefulWidget> extends State<T> {
  String get gameId;
  String get title;
  String get intro;
  IconData get icon;
  Color get tint;

  _Phase phase = _Phase.ready;
  int left = FastFingers.seconds;
  bool newBest = false;
  Timer? clock;

  int get score;
  void onStart();
  void onStop() {}

  @override
  void dispose() {
    clock?.cancel();
    onStop();
    super.dispose();
  }

  void start() {
    clock?.cancel();
    newBest = false;
    left = FastFingers.seconds;
    onStart();
    setState(() => phase = _Phase.playing);
    clock = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => left--);
      if (left <= 0) finish();
    });
  }

  Future<void> finish() async {
    clock?.cancel();
    onStop();
    playMindSfx(context, score > 0 ? MindSfx.win : MindSfx.over);
    final best = await context.read<SettingsService>().recordGameScore(gameId, score);
    if (!mounted) return;
    setState(() {
      phase = _Phase.over;
      newBest = best;
    });
  }

  Widget board(AppColors colors);

  Widget shell(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final best = settings.gameBest(gameId);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: switch (phase) {
                _Phase.ready => ListView(children: [
                    const SizedBox(height: 24),
                    Center(child: Icon(icon, size: 64, color: tint)),
                    const SizedBox(height: 14),
                    Text(title,
                        textAlign: TextAlign.center,
                        style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    Text(intro,
                        textAlign: TextAlign.center,
                        style: appFont(color: colors.mute, fontSize: 15, height: 1.45)),
                    if (best > 0) ...[
                      const SizedBox(height: 8),
                      Text('Best: $best',
                          textAlign: TextAlign.center,
                          style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: FilledButton(
                          onPressed: start,
                          child: Text('Start', style: appFont(fontSize: 17, fontWeight: FontWeight.w800))),
                    ),
                  ]),
                _Phase.playing => Column(children: [
                    Row(children: [
                      Text('Score $score',
                          style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      Tag('${left}s', color: left <= 5 ? colors.bad : tint),
                    ]),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: left / FastFingers.seconds,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                      color: tint,
                      backgroundColor: colors.line,
                    ),
                    const SizedBox(height: 14),
                    Expanded(child: board(colors)),
                  ]),
                _Phase.over => ListView(children: [
                    const SizedBox(height: 28),
                    Icon(icon, size: 56, color: tint),
                    const SizedBox(height: 12),
                    Text('$score',
                        textAlign: TextAlign.center,
                        style: appFont(color: colors.text, fontSize: 44, fontWeight: FontWeight.w800)),
                    Text(resultLine,
                        textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 15)),
                    const SizedBox(height: 10),
                    if (newBest) Center(child: Tag('New best!', color: colors.ok)),
                    if (!newBest && best > 0)
                      Text('Best: $best',
                          textAlign: TextAlign.center,
                          style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
                    GameResultFooter(colors: colors, gameId: gameId, score: score),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                          onPressed: start,
                          child: Text('Play again', style: appFont(fontSize: 17, fontWeight: FontWeight.w800))),
                    ),
                  ]),
              },
            ),
          ),
        ),
      ),
    );
  }

  String get resultLine;
}

// ------------------------------------------------------------ Fast Fingers

class FastFingersScreen extends StatefulWidget {
  const FastFingersScreen({super.key});
  @override
  State<FastFingersScreen> createState() => _FastFingersState();
}

class _FastFingersState extends _TimedState<FastFingersScreen> {
  FastFingers _g = FastFingers();
  Timer? _fade;
  int? _flashWrong;

  @override
  String get gameId => 'fast_fingers';
  @override
  String get title => 'Fast Fingers';
  @override
  String get intro => 'A square lights up. Tap it before it fades. It gets quicker as you score.';
  @override
  IconData get icon => Icons.touch_app_rounded;
  @override
  Color get tint => const Color(0xFF26C6DA);
  @override
  int get score => _g.score;
  @override
  String get resultLine => '${_g.hits} hit, ${_g.misses} missed';

  @override
  void onStart() {
    _g = FastFingers();
    _light();
  }

  @override
  void onStop() => _fade?.cancel();

  void _light() {
    _fade?.cancel();
    _g.nextTarget();
    _fade = Timer(Duration(milliseconds: _g.windowMs), () {
      if (!mounted || phase != _Phase.playing) return;
      _g.timeout();
      setState(_light);
    });
  }

  void _tap(int cell) {
    if (phase != _Phase.playing) return;
    if (_g.tap(cell)) {
      playMindSfx(context, MindSfx.right);
      setState(_light);
    } else {
      playMindSfx(context, MindSfx.wrong);
      setState(() => _flashWrong = cell);
      Future<void>.delayed(const Duration(milliseconds: 180), () {
        if (mounted) setState(() => _flashWrong = null);
      });
    }
  }

  @override
  Widget board(AppColors colors) => Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: GridView.count(
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              for (var i = 0; i < FastFingers.cells; i++)
                MouseRegion(
                  cursor: PointerStyle.hover,
                  child: GestureDetector(
                    onTapDown: (_) => _tap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 90),
                      decoration: BoxDecoration(
                        color: _g.target == i
                            ? tint
                            : _flashWrong == i
                                ? colors.bad.withValues(alpha: .5)
                                : colors.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _g.target == i ? Colors.white : colors.line, width: 2),
                        boxShadow:
                            _g.target == i ? [BoxShadow(color: tint.withValues(alpha: .7), blurRadius: 22)] : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => shell(context);
}

// -------------------------------------------------------------- Odd Letter

class OddLetterScreen extends StatefulWidget {
  const OddLetterScreen({super.key});
  @override
  State<OddLetterScreen> createState() => _OddLetterState();
}

class _OddLetterState extends _TimedState<OddLetterScreen> {
  final Random _rng = Random();
  int _solved = 0;
  int _wrong = 0;
  late OddRound _round = oddRound(_rng, 0);

  @override
  String get gameId => 'odd_letter';
  @override
  String get title => 'Odd Letter';
  @override
  String get intro => 'Every square shows the same letter except one lookalike. Tap the odd one. The grid grows as you go.';
  @override
  IconData get icon => Icons.visibility_rounded;
  @override
  Color get tint => const Color(0xFF9CCC65);
  @override
  int get score => _solved;
  @override
  String get resultLine => '$_solved found, $_wrong wrong taps';

  @override
  void onStart() {
    _solved = 0;
    _wrong = 0;
    _round = oddRound(_rng, 0);
  }

  void _tap(int i) {
    if (phase != _Phase.playing) return;
    if (i == _round.oddIndex) {
      playMindSfx(context, MindSfx.right);
      setState(() {
        _solved++;
        _round = oddRound(_rng, _solved);
      });
    } else {
      playMindSfx(context, MindSfx.wrong);
      setState(() {
        _wrong++;
        left = max(1, left - 2); // a wrong tap costs two seconds
      });
    }
  }

  @override
  Widget board(AppColors colors) {
    final n = _round.size;
    return LayoutBuilder(builder: (context, box) {
      final side = min(box.maxWidth, box.maxHeight);
      return Center(
        child: SizedBox(
          width: side,
          height: side,
          child: GridView.count(
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: n,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [
              for (var i = 0; i < n * n; i++)
                MouseRegion(
                  cursor: PointerStyle.hover,
                  child: GestureDetector(
                    onTapDown: (_) => _tap(i),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.line),
                      ),
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(i == _round.oddIndex ? _round.odd : _round.base,
                              style: appFont(color: colors.text, fontSize: 28, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => shell(context);
}
