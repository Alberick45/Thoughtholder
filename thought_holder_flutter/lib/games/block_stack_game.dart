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
import 'block_stack_logic.dart';
import 'game_sounds.dart';

/// Block Stack: a calm falling-blocks game. Touch buttons, board gestures and keyboard.
class BlockStackGame extends StatefulWidget {
  const BlockStackGame({super.key});
  @override
  State<BlockStackGame> createState() => _BlockStackGameState();
}

/// Mid-tone colours with a dark edge so they read on both the dark and light themes.
const List<Color> _pieceColors = [
  Color(0xFF2EB8CC), // I
  Color(0xFFE8B52E), // O
  Color(0xFF9B67D9), // T
  Color(0xFF44B866), // S
  Color(0xFFDB5B4B), // Z
  Color(0xFF4F78DE), // J
  Color(0xFFE88535), // L
];

class _BlockStackGameState extends State<BlockStackGame>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _gameId = 'block_stack';
  late BlockStackLogic _game;
  late final Ticker _ticker;
  final FocusNode _focus = FocusNode(debugLabel: 'block_stack');
  Duration _last = Duration.zero;
  bool _paused = false;
  bool _recorded = false;
  bool _newBest = false;
  double _dragX = 0;
  double _dragY = 0;
  bool _dragMovedSideways = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = BlockStackLogic();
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
    if (_paused || _game.gameOver) return;
    _game.update(dt);
    _afterChange();
  }

  void _afterChange() {
    final settings = context.read<SettingsService>();
    for (final e in _game.drainEvents()) {
      switch (e) {
        case BlockEvent.lock:
          break;
        case BlockEvent.lineClear:
          GameSounds.play(GameSfx.lineClear, settings);
        case BlockEvent.levelUp:
          GameSounds.play(GameSfx.levelUp, settings);
        case BlockEvent.gameOver:
          GameSounds.play(GameSfx.over, settings);
      }
    }
    if (_game.gameOver && !_recorded) {
      _recorded = true;
      _finish(settings);
    }
    setState(() {});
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

  void _act(bool Function() action, {bool sound = true}) {
    if (!_playing) return;
    final ok = action();
    if (ok && sound) GameSounds.play(GameSfx.move, context.read<SettingsService>());
    _afterChange();
    _focus.requestFocus();
  }

  void _left() => _act(_game.moveLeft);
  void _right() => _act(_game.moveRight);
  void _rotate() => _act(() => _game.rotate());
  void _rotateBack() => _act(() => _game.rotate(clockwise: false));
  void _soft() => _act(_game.softDrop, sound: false);
  void _hold() => _act(_game.swapHold);
  void _hard() => _act(() {
        _game.hardDrop();
        return true;
      });

  void _togglePause() {
    if (_game.gameOver) return;
    setState(() => _paused = !_paused);
    _focus.requestFocus();
  }

  void _restart() {
    setState(() {
      _game = BlockStackLogic();
      _paused = false;
      _recorded = false;
      _newBest = false;
    });
    _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    final repeat = event is KeyRepeatEvent;
    if (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape) {
      if (!repeat) _togglePause();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      _left();
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) {
      _right();
    } else if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.keyS) {
      _soft();
    } else if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyX) {
      if (!repeat) _rotate();
    } else if (k == LogicalKeyboardKey.keyZ) {
      if (!repeat) _rotateBack();
    } else if (k == LogicalKeyboardKey.space) {
      if (!repeat) _hard();
    } else if (k == LogicalKeyboardKey.keyC || k == LogicalKeyboardKey.shiftLeft) {
      if (!repeat) _hold();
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
    final best = _game.score > settings.gameBest(_gameId)
        ? _game.score
        : settings.gameBest(_gameId);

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
          title: Text('Block Stack',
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
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _boardArea(colors, reduce)),
                  const SizedBox(width: 12),
                  SizedBox(width: 92, child: _sidePanel(colors, best)),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: _controls(colors),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _boardArea(AppColors colors, bool reduce) {
    return LayoutBuilder(builder: (context, box) {
      final cell = (box.maxWidth / BlockStackLogic.cols)
          .clamp(0.0, box.maxHeight / BlockStackLogic.rows);
      final w = cell * BlockStackLogic.cols;
      final h = cell * BlockStackLogic.rows;
      return Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _rotate,
              onPanStart: (_) {
                _dragX = 0;
                _dragY = 0;
                _dragMovedSideways = false;
              },
              onPanUpdate: (d) {
                _dragX += d.delta.dx;
                _dragY += d.delta.dy;
                while (_dragX >= cell) {
                  _dragX -= cell;
                  _dragMovedSideways = true;
                  _right();
                }
                while (_dragX <= -cell) {
                  _dragX += cell;
                  _dragMovedSideways = true;
                  _left();
                }
                while (_dragY >= cell) {
                  _dragY -= cell;
                  _soft();
                }
                if (_dragY < 0) _dragY = 0;
              },
              onPanEnd: (d) {
                if (!_dragMovedSideways && d.velocity.pixelsPerSecond.dy > 1800) _hard();
              },
              child: CustomPaint(
                size: Size(w, h),
                painter: _BoardPainter(
                  board: _game.board,
                  current: _game.current?.cells ?? const [],
                  currentKind: _game.current?.kind,
                  ghost: _game.ghostCells,
                  colors: colors,
                  cell: cell,
                  version: _game.score * 1000 + _game.lines + _game.board.hashCode,
                  tick: _paintTick(),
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
                    title: 'Game over',
                    lines: [
                      'Score ${_game.score}',
                      '${_game.lines} lines, level ${_game.level}',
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
        ),
      );
    });
  }

  // The painter compares this to know when the falling piece moved.
  int _paintTick() {
    final p = _game.current;
    if (p == null) return -1;
    return (p.row * 100 + p.col) * 10 + p.rot + p.kind.index * 100000;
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

  Widget _sidePanel(AppColors colors, int best) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ArcadeStat(colors: colors, label: 'Score', value: '${_game.score}'),
        const SizedBox(height: 8),
        ArcadeStat(colors: colors, label: 'Best', value: '$best'),
        const SizedBox(height: 8),
        ArcadeStat(colors: colors, label: 'Level', value: '${_game.level}'),
        const SizedBox(height: 8),
        ArcadeStat(colors: colors, label: 'Lines', value: '${_game.lines}'),
        const SizedBox(height: 14),
        Text('NEXT',
            style: appFont(color: colors.mute, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 4),
        _MiniPiece(kind: _game.next, colors: colors),
        const SizedBox(height: 12),
        Text('HOLD',
            style: appFont(color: colors.mute, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 4),
        _MiniPiece(kind: _game.hold, colors: colors, dim: !_game.canHold),
      ]),
    );
  }

  Widget _controls(AppColors colors) {
    Widget b(IconData i, String l, VoidCallback f, {bool primary = false}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ArcadeButton(colors: colors, icon: i, label: l, onPressed: f, primary: primary),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        b(Icons.arrow_back_rounded, 'Left', _left),
        b(Icons.rotate_right_rounded, 'Rotate', _rotate, primary: true),
        b(Icons.arrow_forward_rounded, 'Right', _right),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        b(Icons.arrow_downward_rounded, 'Soft drop', _soft),
        b(Icons.vertical_align_bottom_rounded, 'Hard drop', _hard),
        b(Icons.swap_vert_rounded, 'Hold', _hold),
      ]),
    ]);
  }
}

void _paintBlock(Canvas canvas, Rect r, Color c, {bool ghost = false}) {
  final rr = RRect.fromRectAndRadius(r.deflate(1), Radius.circular(r.width * .22));
  if (ghost) {
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.withValues(alpha: .6));
    return;
  }
  canvas.drawRRect(rr, Paint()..color = c);
  canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.black.withValues(alpha: .35));
  // soft highlight on the top edge
  final hl = RRect.fromRectAndRadius(
      Rect.fromLTWH(rr.left + r.width * .12, rr.top + r.width * .1, rr.width - r.width * .24, r.width * .14),
      Radius.circular(r.width * .07));
  canvas.drawRRect(hl, Paint()..color = Colors.white.withValues(alpha: .28));
}

class _BoardPainter extends CustomPainter {
  final List<List<int>> board;
  final List<Cell> current;
  final PieceKind? currentKind;
  final List<Cell> ghost;
  final AppColors colors;
  final double cell;
  final int version;
  final int tick;
  _BoardPainter({
    required this.board,
    required this.current,
    required this.currentKind,
    required this.ghost,
    required this.colors,
    required this.cell,
    required this.version,
    required this.tick,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bg = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    canvas.drawRRect(bg, Paint()..color = colors.card);
    final grid = Paint()
      ..color = colors.line.withValues(alpha: .5)
      ..strokeWidth = 1;
    for (var c = 1; c < BlockStackLogic.cols; c++) {
      canvas.drawLine(Offset(c * cell, 0), Offset(c * cell, size.height), grid);
    }
    for (var r = 1; r < BlockStackLogic.rows; r++) {
      canvas.drawLine(Offset(0, r * cell), Offset(size.width, r * cell), grid);
    }
    for (var r = 0; r < BlockStackLogic.rows; r++) {
      for (var c = 0; c < BlockStackLogic.cols; c++) {
        final v = board[r][c];
        if (v != 0) {
          _paintBlock(canvas, Rect.fromLTWH(c * cell, r * cell, cell, cell), _pieceColors[v - 1]);
        }
      }
    }
    if (currentKind != null) {
      final col = _pieceColors[currentKind!.index];
      for (final g in ghost) {
        if (g.row >= 0) _paintBlock(canvas, Rect.fromLTWH(g.col * cell, g.row * cell, cell, cell), col, ghost: true);
      }
      for (final g in current) {
        if (g.row >= 0) _paintBlock(canvas, Rect.fromLTWH(g.col * cell, g.row * cell, cell, cell), col);
      }
    }
    canvas.drawRRect(
        bg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = colors.line);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

class _MiniPiece extends StatelessWidget {
  final PieceKind? kind;
  final AppColors colors;
  final bool dim;
  const _MiniPiece({required this.kind, required this.colors, this.dim = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 56,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.line),
      ),
      child: kind == null
          ? null
          : Opacity(
              opacity: dim ? .4 : 1,
              child: CustomPaint(painter: _MiniPainter(kind!)),
            ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  final PieceKind kind;
  _MiniPainter(this.kind);

  @override
  void paint(Canvas canvas, Size size) {
    final cells = shapeCells(kind, 0);
    final minR = cells.map((c) => c.row).reduce((a, b) => a < b ? a : b);
    final maxR = cells.map((c) => c.row).reduce((a, b) => a > b ? a : b);
    final minC = cells.map((c) => c.col).reduce((a, b) => a < b ? a : b);
    final maxC = cells.map((c) => c.col).reduce((a, b) => a > b ? a : b);
    const s = 14.0;
    final ox = (size.width - (maxC - minC + 1) * s) / 2;
    final oy = (size.height - (maxR - minR + 1) * s) / 2;
    for (final c in cells) {
      _paintBlock(canvas, Rect.fromLTWH(ox + (c.col - minC) * s, oy + (c.row - minR) * s, s, s),
          _pieceColors[kind.index]);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPainter old) => old.kind != kind;
}
