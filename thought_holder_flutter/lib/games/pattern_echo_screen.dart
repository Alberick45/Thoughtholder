import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import 'game_widgets.dart';
import 'mind_sfx.dart';
import 'pattern_echo_logic.dart';
import 'progress_widgets.dart';

const _padColors = <Color>[Color(0xFF42A5F5), Color(0xFFEF5350), Color(0xFF66BB6A), Color(0xFFFFCA28)];
// Different shapes as well as colours, so it works for colour-blind players.
const _padIcons = <IconData>[Icons.circle, Icons.square_rounded, Icons.change_history, Icons.star_rounded];

enum _Phase { ready, watching, yourTurn, over }

/// Watch the lights, then repeat them. Each round adds one more.
class PatternEchoScreen extends StatefulWidget {
  const PatternEchoScreen({super.key});
  @override
  State<PatternEchoScreen> createState() => _PatternEchoScreenState();
}

class _PatternEchoScreenState extends State<PatternEchoScreen> {
  final PatternEcho _game = PatternEcho();
  _Phase _phase = _Phase.ready;
  int? _lit;
  bool _newBest = false;
  int _run = 0; // bumps to cancel an old "watch" sequence
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _run++;
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    _game.reset();
    _newBest = false;
    await _nextRound();
  }

  Future<void> _nextRound() async {
    final run = ++_run;
    _game.nextRound();
    setState(() {
      _phase = _Phase.watching;
      _lit = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    for (final pad in _game.sequence) {
      if (!mounted || run != _run) return;
      setState(() => _lit = pad);
      playMindSfx(context, MindSfx.flip);
      await Future<void>.delayed(_game.stepTime);
      if (!mounted || run != _run) return;
      setState(() => _lit = null);
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }
    if (!mounted || run != _run) return;
    setState(() => _phase = _Phase.yourTurn);
  }

  Future<void> _press(int pad) async {
    if (_phase != _Phase.yourTurn) return;
    setState(() => _lit = pad);
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (mounted) setState(() => _lit = null);
    });
    final result = _game.press(pad);
    switch (result) {
      case EchoInput.correct:
        playMindSfx(context, MindSfx.right);
      case EchoInput.roundDone:
        playMindSfx(context, MindSfx.match);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (mounted) await _nextRound();
      case EchoInput.wrong:
        playMindSfx(context, MindSfx.over);
        final settings = context.read<SettingsService>();
        final best = await settings.recordGameScore('pattern_echo', _game.score);
        if (!mounted) return;
        setState(() {
          _phase = _Phase.over;
          _newBest = best;
        });
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final pads = {
      LogicalKeyboardKey.digit1: 0,
      LogicalKeyboardKey.digit2: 1,
      LogicalKeyboardKey.digit3: 2,
      LogicalKeyboardKey.digit4: 3,
    };
    final pad = pads[k];
    if (pad == null) return KeyEventResult.ignored;
    _press(pad);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final best = settings.gameBest('pattern_echo');
    final String status;
    switch (_phase) {
      case _Phase.ready:
        status = 'Watch the lights, then repeat them.';
      case _Phase.watching:
        status = 'Watch...';
      case _Phase.yourTurn:
        status = 'Your turn';
      case _Phase.over:
        status = 'Round ${_game.score + 1} slipped. You finished ${_game.score}.';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pattern Echo')),
      body: SafeArea(
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(children: [
                    Text('Round ${_game.length == 0 ? 0 : _game.length}',
                        style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Text(best > 0 ? 'Best $best' : '', style: appFont(color: colors.mute)),
                  ]),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(status, style: appFont(color: colors.mute, fontSize: 14)),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: GridView.count(
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          children: [for (var i = 0; i < PatternEcho.pads; i++) _pad(i, colors)],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_phase == _Phase.over && _newBest) Tag('New best!', color: colors.ok),
                  if (_phase == _Phase.over)
                    GameResultFooter(colors: colors, gameId: 'pattern_echo', score: _game.score),
                  if (_phase == _Phase.ready || _phase == _Phase.over) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _start,
                        child: Text(_phase == _Phase.ready ? 'Start' : 'Play again',
                            style: appFont(fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pad(int i, AppColors colors) {
    final lit = _lit == i;
    final c = _padColors[i];
    final active = _phase == _Phase.yourTurn;
    return Semantics(
      button: true,
      label: 'Pad ${i + 1}',
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: () => _press(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              color: lit ? c : c.withValues(alpha: .28),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: c, width: lit ? 4 : 2),
              boxShadow: lit ? [BoxShadow(color: c.withValues(alpha: .6), blurRadius: 24)] : null,
            ),
            child: Center(
              child: Icon(_padIcons[i], size: 44, color: lit ? Colors.white : c),
            ),
          ),
        ),
      ),
    );
  }
}
