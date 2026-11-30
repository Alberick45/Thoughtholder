import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import 'game_widgets.dart';
import 'memory_match_logic.dart';
import 'mind_sfx.dart';
import 'progress_widgets.dart';
import '../utils/sub_steps.dart' show formatClock;

const _faces = <IconData>[
  Icons.favorite,
  Icons.star,
  Icons.bolt,
  Icons.pets,
  Icons.local_florist,
  Icons.wb_sunny,
  Icons.nightlight_round,
  Icons.music_note,
  Icons.rocket_launch,
  Icons.cake,
];

const _faceColors = <Color>[
  Color(0xFFEF5350),
  Color(0xFFFFCA28),
  Color(0xFF29B6F6),
  Color(0xFF8D6E63),
  Color(0xFFEC407A),
  Color(0xFFFFA726),
  Color(0xFF7E57C2),
  Color(0xFF26A69A),
  Color(0xFF5C6BC0),
  Color(0xFF66BB6A),
];

/// Find the matching pairs. Calm, no timer, no lives.
class MemoryMatchScreen extends StatefulWidget {
  const MemoryMatchScreen({super.key});
  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

class _MemoryMatchScreenState extends State<MemoryMatchScreen> {
  static const _levels = {'Easy': 6, 'Medium': 8, 'Hard': 10};
  String _level = 'Easy';
  late MemoryMatch _game = MemoryMatch(_levels[_level]!);
  Timer? _hideTimer;
  bool _newBest = false;
  bool _announced = false;
  final Stopwatch _watch = Stopwatch()..start();

  String get _id => 'memory_${_levels[_level]}';

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _restart([String? level]) {
    _hideTimer?.cancel();
    setState(() {
      if (level != null) _level = level;
      _game = MemoryMatch(_levels[_level]!);
      _newBest = false;
      _announced = false;
      _watch
        ..reset()
        ..start();
    });
  }

  void _tap(int i) {
    final result = _game.flip(i);
    if (result == FlipResult.ignored) return;
    setState(() {});
    switch (result) {
      case FlipResult.first:
        playMindSfx(context, MindSfx.flip);
      case FlipResult.match:
        playMindSfx(context, MindSfx.match);
        if (_game.won) _finish();
      case FlipResult.mismatch:
        playMindSfx(context, MindSfx.flip);
        _hideTimer?.cancel();
        _hideTimer = Timer(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          setState(_game.hideMismatch);
        });
      case FlipResult.ignored:
        break;
    }
  }

  Future<void> _finish() async {
    if (_announced) return;
    _announced = true;
    _watch.stop();
    final settings = context.read<SettingsService>();
    final best = await settings.recordGameScore(_id, _game.score);
    if (!mounted) return;
    playMindSfx(context, MindSfx.win);
    setState(() => _newBest = best);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final reduce = settings.reduceAnimations;
    final cols = _game.cardCount <= 12 ? 3 : 4;
    final best = settings.gameBest(_id);

    return Scaffold(
      appBar: AppBar(title: const Text('Memory Match')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Row(children: [
                  for (final l in _levels.keys)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(l),
                        selected: _level == l,
                        onSelected: (_) => _restart(l),
                      ),
                    ),
                  const Spacer(),
                  GameClock(watch: _watch, colors: colors),
                  const SizedBox(width: 12),
                  Text('Moves ${_game.moves}', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(best > 0 ? 'Best score $best' : 'Find all the pairs. Take your time.',
                      style: appFont(color: colors.mute, fontSize: 13)),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: _game.won
                      ? _winCard(colors)
                      : LayoutBuilder(builder: (context, box) {
                          final rows = (_game.cardCount / cols).ceil();
                          const gap = 10.0;
                          final w = (box.maxWidth - gap * (cols - 1)) / cols;
                          final h = (box.maxHeight - gap * (rows - 1)) / rows;
                          final size = w < h ? w : h;
                          return Center(
                            child: SizedBox(
                              width: size * cols + gap * (cols - 1),
                              height: size * rows + gap * (rows - 1),
                              child: GridView.count(
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: cols,
                                mainAxisSpacing: gap,
                                crossAxisSpacing: gap,
                                children: [
                                  for (var i = 0; i < _game.cardCount; i++) _card(i, colors, reduce),
                                ],
                              ),
                            ),
                          );
                        }),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(int i, AppColors colors, bool reduce) {
    final up = _game.faceUp[i] || _game.matched[i];
    final face = _game.faces[i];
    final color = _faceColors[face % _faceColors.length];
    return Semantics(
      button: true,
      label: up ? 'Card showing a picture' : 'Hidden card',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => _tap(i),
          child: AnimatedContainer(
            duration: Duration(milliseconds: reduce ? 0 : 220),
            decoration: BoxDecoration(
              color: up ? color.withValues(alpha: _game.matched[i] ? .25 : .9) : colors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _game.matched[i] ? color : (up ? color : colors.gold.withValues(alpha: .5)),
                width: 2,
              ),
            ),
            child: Center(
              child: up
                  ? Icon(_faces[face % _faces.length],
                      size: 34, color: _game.matched[i] ? color : Colors.white)
                  : Icon(Icons.psychology_alt_outlined, size: 28, color: colors.gold.withValues(alpha: .7)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _winCard(AppColors colors) {
    return Center(
      child: GameCard(
        colors: colors,
        accent: colors.ok,
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var s = 1; s <= 3; s++)
              Icon(s <= _game.stars ? Icons.star : Icons.star_border, color: colors.gold, size: 38),
          ]),
          const SizedBox(height: 12),
          Text('All pairs found in ${_game.moves} moves, ${formatClock(_watch.elapsed)}',
              textAlign: TextAlign.center,
              style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
          if (_newBest) ...[
            const SizedBox(height: 6),
            Tag('New best!', color: colors.ok),
          ],
          GameResultFooter(colors: colors, gameId: _id, score: _game.score),
          const SizedBox(height: 14),
          FilledButton(onPressed: () => _restart(), child: const Text('Play again')),
        ]),
      ),
    );
  }
}
