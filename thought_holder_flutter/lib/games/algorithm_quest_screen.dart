import 'dart:async';
import 'dart:math' show min;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import '../utils/pointer_style.dart';
import 'algorithm_logic.dart';
import 'mind_sfx.dart';
import 'progress_widgets.dart';

const _tint = Color(0xFF26A69A);

/// Build a small program out of blocks and watch the robot follow it.
class AlgorithmQuestScreen extends StatefulWidget {
  const AlgorithmQuestScreen({super.key});
  @override
  State<AlgorithmQuestScreen> createState() => _AlgorithmQuestScreenState();
}

class _AlgorithmQuestScreenState extends State<AlgorithmQuestScreen> {
  int _levelIndex = 0;
  final List<Instr> _program = [];
  Loop? _open; // the loop currently being filled
  RunResult? _result;
  int _frame = 0; // which position of the trail is on screen
  Timer? _anim;
  bool _running = false;
  bool _solved = false;
  String _note = '';
  final Stopwatch _watch = Stopwatch()..start();

  Level get level => algorithmLevel(_levelIndex);
  int get _used => programBlocks(_program);

  @override
  void initState() {
    super.initState();
    // Start at the first level you have not finished yet.
    final done = context.read<SettingsService>().gameBest('algorithm_quest');
    _levelIndex = done.clamp(0, algorithmLevelCount - 1);
  }

  @override
  void dispose() {
    _anim?.cancel();
    super.dispose();
  }

  void _reset() {
    _anim?.cancel();
    setState(() {
      _running = false;
      _result = null;
      _frame = 0;
      _solved = false;
      _note = '';
    });
  }

  void _chooseLevel(int i) {
    _anim?.cancel();
    setState(() {
      _levelIndex = i;
      _program.clear();
      _open = null;
      _result = null;
      _frame = 0;
      _running = false;
      _solved = false;
      _note = '';
      _watch
        ..reset()
        ..start();
    });
  }

  bool get _canAdd => !_running && _used < level.maxBlocks;

  void _addStep(Move s) {
    if (!_canAdd) return;
    if (_result != null) _reset();
    setState(() {
      if (_open != null) {
        _open!.body.add(s);
      } else {
        _program.add(s);
      }
    });
    playMindSfx(context, MindSfx.flip);
  }

  void _startLoop(int times) {
    if (!_canAdd || _open != null) return;
    if (_result != null) _reset();
    final loop = Loop(times);
    setState(() {
      _program.add(loop);
      _open = loop;
    });
    playMindSfx(context, MindSfx.flip);
  }

  void _undo() {
    if (_running) return;
    if (_result != null) _reset();
    setState(() {
      if (_open != null) {
        if (_open!.body.isEmpty) {
          _program.remove(_open);
          _open = null;
        } else {
          _open!.body.removeLast();
        }
      } else if (_program.isNotEmpty) {
        _program.removeLast();
      }
    });
  }

  void _clear() {
    if (_running) return;
    setState(() {
      _program.clear();
      _open = null;
      _result = null;
      _frame = 0;
      _solved = false;
      _note = '';
    });
  }

  void _run() {
    if (_running || _program.isEmpty) return;
    // Drop an empty loop so it cannot confuse the run.
    _program.removeWhere((i) => i is Loop && i.body.isEmpty);
    _open = null;
    final r = runProgram(level, _program);
    setState(() {
      _result = r;
      _frame = 0;
      _running = true;
      _solved = false;
      _note = '';
    });
    _anim?.cancel();
    _anim = Timer.periodic(const Duration(milliseconds: 380), (t) {
      if (!mounted) return;
      if (_frame + 1 < r.trail.length) {
        setState(() => _frame++);
        playMindSfx(context, MindSfx.flip);
      } else {
        t.cancel();
        _finishRun(r);
      }
    });
  }

  Future<void> _finishRun(RunResult r) async {
    final settings = context.read<SettingsService>();
    if (r.reached) {
      playMindSfx(context, MindSfx.win);
      _watch.stop();
      await settings.recordGameScore('algorithm_quest', level.number);
      if (!mounted) return;
      setState(() {
        _running = false;
        _solved = true;
        _note = _used < level.maxBlocks
            ? 'You made it using $_used of ${level.maxBlocks} blocks.'
            : 'You made it, using every block.';
      });
    } else {
      playMindSfx(context, MindSfx.wrong);
      final end = r.trail.last;
      setState(() {
        _running = false;
        _note = r.bumps > 0
            ? 'The robot bumped into something ${r.bumps} time${r.bumps == 1 ? '' : 's'}. Check your turns.'
            : 'The robot stopped at column ${end.x + 1}, row ${end.y + 1}. Not at the star yet.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final cleared = settings.gameBest('algorithm_quest');
    return Scaffold(
      appBar: AppBar(title: const Text('Algorithm Quest')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              _levelPicker(colors, cleared),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text(level.name, style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800))),
                GameClock(watch: _watch, colors: colors),
              ]),
              const SizedBox(height: 4),
              Text(level.lesson, style: appFont(color: colors.mute, fontSize: 14, height: 1.4)),
              const SizedBox(height: 14),
              Center(child: _board(colors)),
              const SizedBox(height: 14),
              _programView(colors),
              const SizedBox(height: 10),
              _palette(colors),
              const SizedBox(height: 12),
              _actions(colors, cleared),
              if (_note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _solved ? colors.ok : colors.bad),
                  ),
                  child: Text(_note, style: appFont(color: colors.text, fontSize: 14, height: 1.4)),
                ),
                if (_solved) GameResultFooter(colors: colors, gameId: 'algorithm_quest', score: level.number),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _levelPicker(AppColors colors, int cleared) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: min(algorithmLevelCount, cleared + 4),
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final unlocked = i <= cleared;
          final selected = i == _levelIndex;
          return MouseRegion(
            cursor: unlocked ? PointerStyle.hover : SystemMouseCursors.forbidden,
            child: GestureDetector(
              onTap: unlocked ? () => _chooseLevel(i) : null,
              child: Container(
                width: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? _tint : colors.card,
                  border: Border.all(color: i < cleared ? colors.ok : colors.line, width: 2),
                ),
                child: unlocked
                    ? Text('${i + 1}',
                        style: appFont(
                            color: selected ? Colors.white : colors.text, fontWeight: FontWeight.w800))
                    : Icon(Icons.lock_outline, size: 16, color: colors.mute),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _board(AppColors colors) {
    final trail = _result?.trail;
    final robot = trail != null ? trail[_frame] : Robot(level.startX, level.startY, level.startDir);
    return LayoutBuilder(builder: (context, box) {
      final maxW = box.maxWidth.clamp(0, 400).toDouble();
      final cell = (maxW / level.w).clamp(30, 64).toDouble();
      return SizedBox(
        width: cell * level.w,
        height: cell * level.h,
        child: Stack(children: [
          for (var y = 0; y < level.h; y++)
            for (var x = 0; x < level.w; x++)
              Positioned(
                left: x * cell,
                top: y * cell,
                width: cell,
                height: cell,
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: level.isWall(x, y) ? colors.line : colors.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.line),
                  ),
                  child: level.isWall(x, y)
                      ? Icon(Icons.block, size: cell * .5, color: colors.mute)
                      : (x == level.goalX && y == level.goalY)
                          ? Icon(Icons.star_rounded, size: cell * .7, color: colors.gold)
                          : null,
                ),
              ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            left: robot.x * cell,
            top: robot.y * cell,
            width: cell,
            height: cell,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: AnimatedRotation(
                turns: robot.dir / 4,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  decoration: BoxDecoration(
                    color: _tint,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [BoxShadow(color: _tint.withValues(alpha: .5), blurRadius: 10)],
                  ),
                  child: Icon(Icons.navigation_rounded, color: Colors.white, size: cell * .55),
                ),
              ),
            ),
          ),
        ]),
      );
    });
  }

  Widget _programView(AppColors colors) {
    Widget chip(String label, {Color? color, bool active = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (color ?? _tint).withValues(alpha: .18),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color ?? _tint, width: active ? 2 : 1),
          ),
          child: Text(label, style: appFont(color: colors.text, fontSize: 13, fontWeight: FontWeight.w700)),
        );
    String name(Move s) => switch (s.cmd) {
          Cmd.forward => 'Forward',
          Cmd.left => 'Turn left',
          Cmd.right => 'Turn right',
        };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Your program', style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('$_used / ${level.maxBlocks} blocks',
              style: appFont(color: _used >= level.maxBlocks ? colors.gold : colors.mute, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        if (_program.isEmpty)
          Text('Tap the blocks below to add them here.', style: appFont(color: colors.mute, fontSize: 13))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final i in _program)
              if (i is Move)
                chip(name(i))
              else if (i is Loop)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFA726), width: identical(i, _open) ? 2 : 1),
                  ),
                  child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    chip('Repeat ${i.times}×', color: const Color(0xFFFFA726)),
                    for (final s in i.body) chip(name(s)),
                    if (identical(i, _open)) Text('…', style: appFont(color: colors.mute)),
                  ]),
                ),
          ]),
      ]),
    );
  }

  Widget _palette(AppColors colors) {
    Widget btn(String label, IconData icon, VoidCallback? onTap, {Color color = _tint}) => Opacity(
          opacity: onTap == null ? .4 : 1,
          child: MouseRegion(
            cursor: onTap == null ? SystemMouseCursors.forbidden : PointerStyle.hover,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                  Text(label, style: appFont(color: colors.text, fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        );
    final can = _canAdd;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      btn('Forward', Icons.arrow_upward_rounded, can ? () => _addStep(forward) : null),
      btn('Turn left', Icons.turn_left_rounded, can ? () => _addStep(turnLeft) : null),
      btn('Turn right', Icons.turn_right_rounded, can ? () => _addStep(turnRight) : null),
      if (level.loops) ...[
        for (final n in const [2, 3, 4, 5])
          btn('Repeat $n×', Icons.repeat_rounded, can && _open == null ? () => _startLoop(n) : null,
              color: const Color(0xFFFFA726)),
        if (_open != null)
          btn('End repeat', Icons.check_rounded, _running ? null : () => setState(() => _open = null),
              color: const Color(0xFFFFA726)),
      ],
    ]);
  }

  Widget _actions(AppColors colors, int cleared) {
    final hasNext = _levelIndex + 1 < algorithmLevelCount;
    return Row(children: [
      IconButton(
        tooltip: 'Undo last block',
        onPressed: _running ? null : _undo,
        icon: const Icon(Icons.undo_rounded),
      ),
      IconButton(
        tooltip: 'Clear all',
        onPressed: _running ? null : _clear,
        icon: const Icon(Icons.delete_outline_rounded),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: SizedBox(
          height: 50,
          child: _solved && hasNext
              ? FilledButton.icon(
                  onPressed: () => _chooseLevel(_levelIndex + 1),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text('Next level', style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
                )
              : FilledButton.icon(
                  onPressed: _running || _program.isEmpty ? null : _run,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(_solved ? 'All levels done' : 'Run',
                      style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
        ),
      ),
    ]);
  }
}
