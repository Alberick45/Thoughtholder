import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import 'arcade_widgets.dart';
import 'daily_game.dart';
import 'revive_flow.dart';
import 'player_progress.dart';
import 'progress_widgets.dart';
import 'game_sounds.dart';
import 'lane_racer_logic.dart';

/// Lane Racer: dodge oncoming cars on a three lane road.
class LaneRacerGame extends StatefulWidget {
  const LaneRacerGame({super.key});
  @override
  State<LaneRacerGame> createState() => _LaneRacerGameState();
}

const List<Color> _trafficColors = [
  Color(0xFFDB5B4B),
  Color(0xFF4F78DE),
  Color(0xFF9B67D9),
  Color(0xFFE88535),
  Color(0xFF44B866),
];

class _LaneRacerGameState extends State<LaneRacerGame>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _gameId = 'lane_racer';
  late LaneRacerLogic _game;
  late final Ticker _ticker;
  final FocusNode _focus = FocusNode(debugLabel: 'lane_racer');
  Duration _last = Duration.zero;
  bool _paused = false;
  bool _recorded = false;
  bool _newBest = false;
  double _visLane = 1; // smoothed lane position for drawing
  double _dragX = 0;
  int _levelShown = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = LaneRacerLogic();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_game.gameOver && !_paused) {
      setState(() => _paused = true);
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (_paused) return;
    final settings = context.read<SettingsService>();
    if (!_game.gameOver) _game.update(dt);
    // glide the car sideways (instant when animations are reduced)
    final target = _game.playerLane.toDouble();
    if (settings.reduceAnimations) {
      _visLane = target;
    } else {
      final k = math.min(1.0, dt * 14);
      _visLane += (target - _visLane) * k;
      if ((target - _visLane).abs() < .01) _visLane = target;
    }
    _handleEvents(settings);
    if (!_game.gameOver || !_recorded) setState(() {});
  }

  void _handleEvents(SettingsService settings) {
    for (final e in _game.drainEvents()) {
      switch (e) {
        case RacerEvent.move:
          GameSounds.play(GameSfx.move, settings);
        case RacerEvent.crash:
          GameSounds.play(GameSfx.crash, settings);
        case RacerEvent.levelUp:
          GameSounds.play(GameSfx.levelUp, settings);
          _levelShown = _game.level;
      }
    }
    if (_game.gameOver && !_recorded) {
      _recorded = true;
      _finish(settings);
    }
  }

  Future<void> _finish(SettingsService settings) async {
    final best = await settings.recordGameScore(_gameId, _game.score);
    // Hearts are lives: losing costs one.
    await settings.spendHeart();
    if (mounted) setState(() => _newBest = best);
  }

  Future<void> _reviveThenRestart() async {
    final settings = context.read<SettingsService>();
    if (await offerRevive(context, settings) && mounted) _restart();
  }

  /// After a loss: play again while hearts last, then a paid revive, then done for today.
  AfterLoss _step(BuildContext context) {
    final s = context.read<SettingsService>();
    return afterLoss(heartsLeft: s.hearts, revivesUsedToday: s.revivesUsedToday);
  }

  String _lossLabel(BuildContext context) {
    switch (_step(context)) {
      case AfterLoss.playAgain:
        return 'Play again';
      case AfterLoss.revive:
        return 'Revive (${ReviveRules.costFor(context.read<SettingsService>().revivesUsedToday)} coins)';
      case AfterLoss.doneForToday:
        return 'Done for today';
    }
  }

  void _lossAction(BuildContext context) {
    switch (_step(context)) {
      case AfterLoss.playAgain:
        _restart();
      case AfterLoss.revive:
        _reviveThenRestart();
      case AfterLoss.doneForToday:
        Navigator.of(context).maybePop();
    }
  }


  bool get _playing => !_paused && !_game.gameOver;

  void _steer(int dir) {
    if (!_playing) return;
    if (dir < 0) {
      _game.moveLeft();
    } else {
      _game.moveRight();
    }
    _handleEvents(context.read<SettingsService>());
    _focus.requestFocus();
    setState(() {});
  }

  void _togglePause() {
    if (_game.gameOver) return;
    setState(() => _paused = !_paused);
    _focus.requestFocus();
  }

  void _restart() {
    setState(() {
      _game = LaneRacerLogic();
      _visLane = 1;
      _paused = false;
      _recorded = false;
      _newBest = false;
      _levelShown = 1;
    });
    _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      _steer(-1);
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) {
      _steer(1);
    } else if (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape) {
      _togglePause();
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      if (_game.gameOver) {
        _restart();
      } else if (_paused) {
        _togglePause();
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final reduce = settings.reduceAnimations;
    final stored = settings.gameBest(_gameId);
    final best = _game.score > stored ? _game.score : stored;

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.bg,
          foregroundColor: colors.text,
          elevation: 0,
          title: Text('Lane Racer',
              style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: _paused ? 'Resume' : 'Pause',
              iconSize: 30,
              icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
              onPressed: _togglePause,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(children: [
                Expanded(child: ArcadeStat(colors: colors, label: 'Score', value: '${_game.score}')),
                Expanded(child: ArcadeStat(colors: colors, label: 'Best', value: '$best')),
                Expanded(child: ArcadeStat(colors: colors, label: 'Speed', value: '$_levelShown')),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: _road(colors, reduce),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('Tap the left or right side, or swipe, to change lane',
                  textAlign: TextAlign.center,
                  style: appFont(color: colors.mute, fontSize: 13)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _road(AppColors colors, bool reduce) {
    return LayoutBuilder(builder: (context, box) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _steer(d.localPosition.dx < box.maxWidth / 2 ? -1 : 1),
              onPanStart: (_) => _dragX = 0,
              onPanUpdate: (d) {
                _dragX += d.delta.dx;
                if (_dragX > 28) {
                  _dragX = 0;
                  _steer(1);
                } else if (_dragX < -28) {
                  _dragX = 0;
                  _steer(-1);
                }
              },
              child: CustomPaint(
                painter: _RoadPainter(
                  colors: colors,
                  obstacles: List.of(_game.obstacles),
                  visLane: _visLane,
                  distance: _game.distance,
                  crashed: _game.gameOver,
                ),
              ),
            ),
          ),
          if (_paused && !_game.gameOver)
            Positioned.fill(
              child: _overlay(
                reduce,
                ArcadeOverlayCard(
                  colors: colors,
                  title: 'Paused',
                  lines: const ['Take your time.'],
                  primaryLabel: 'Resume',
                  onPrimary: _togglePause,
                ),
              ),
            ),
          if (_game.gameOver)
            Positioned.fill(
              child: _overlay(
                reduce,
                ArcadeOverlayCard(
                  colors: colors,
                  title: 'Crash!',
                  lines: [
                    'Score ${_game.score}',
                    if (_newBest) 'New best!',
                    'Hearts left: ${context.read<SettingsService>().hearts}',
                    '+${context.read<SettingsService>().lastAward.xp} XP · Level ${standing().level}',
                  ],
                  shareText: shareResultText(_gameId, _game.score, standing().level, standing().title),
                  primaryLabel: _lossLabel(context),
                  onPrimary: () => _lossAction(context),
                  secondaryLabel: 'Back',
                  onSecondary: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
        ]),
      );
    });
  }

  Widget _overlay(bool reduce, Widget card) {
    final box = Container(
      color: Colors.black.withValues(alpha: .45),
      padding: const EdgeInsets.all(8),
      child: card,
    );
    if (reduce) return box;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      builder: (_, v, child) => Opacity(opacity: v, child: child),
      child: box,
    );
  }
}

class _RoadPainter extends CustomPainter {
  final AppColors colors;
  final List<Obstacle> obstacles;
  final double visLane;
  final double distance;
  final bool crashed;
  _RoadPainter({
    required this.colors,
    required this.obstacles,
    required this.visLane,
    required this.distance,
    required this.crashed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final dark = colors.brightness == Brightness.dark;
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? const Color(0xFF26262B) : const Color(0xFF55555C));
    final laneW = size.width / LaneRacerLogic.lanes;

    // edge lines
    final edge = Paint()
      ..color = Colors.white.withValues(alpha: .7)
      ..strokeWidth = 4;
    canvas.drawLine(const Offset(2, 0), Offset(2, size.height), edge);
    canvas.drawLine(Offset(size.width - 2, 0), Offset(size.width - 2, size.height), edge);

    // moving lane dashes
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: .55)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final period = size.height * .16;
    final offset = (distance * size.height * .025) % period;
    for (var i = 1; i < LaneRacerLogic.lanes; i++) {
      final x = laneW * i;
      for (var y = -period + offset; y < size.height; y += period) {
        canvas.drawLine(Offset(x, y), Offset(x, y + period * .5), dash);
      }
    }

    for (final o in obstacles) {
      final r = _carRect(o.lane.toDouble(), o.y, laneW, size);
      _drawCar(canvas, r, _trafficColors[o.rowId % _trafficColors.length], facingDown: true);
    }
    final pr = _carRect(visLane, LaneRacerLogic.playerTop, laneW, size);
    _drawCar(canvas, pr, crashed ? colors.bad : colors.gold, facingDown: false);
  }

  Rect _carRect(double lane, double y, double laneW, Size size) {
    final w = laneW * .5;
    final h = size.height * LaneRacerLogic.obstacleHeight;
    final cx = laneW * (lane + .5);
    return Rect.fromLTWH(cx - w / 2, y * size.height, w, h);
  }

  void _drawCar(Canvas canvas, Rect r, Color body, {required bool facingDown}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * .28));
    // wheels
    final wheel = Paint()..color = Colors.black.withValues(alpha: .85);
    final ww = r.width * .14;
    final wh = r.height * .2;
    for (final fy in [.16, .66]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(r.left - ww * .6, r.top + r.height * fy, ww, wh), const Radius.circular(3)),
          wheel);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(r.right - ww * .4, r.top + r.height * fy, ww, wh), const Radius.circular(3)),
          wheel);
    }
    canvas.drawRRect(rr, Paint()..color = body);
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black.withValues(alpha: .4));
    // windscreen near the front
    final wsTop = facingDown ? r.top + r.height * .55 : r.top + r.height * .15;
    final ws = RRect.fromRectAndRadius(
        Rect.fromLTWH(r.left + r.width * .16, wsTop, r.width * .68, r.height * .28),
        Radius.circular(r.width * .1));
    canvas.drawRRect(ws, Paint()..color = const Color(0xFF1B2733).withValues(alpha: .85));
  }

  @override
  bool shouldRepaint(covariant _RoadPainter old) => true;
}
