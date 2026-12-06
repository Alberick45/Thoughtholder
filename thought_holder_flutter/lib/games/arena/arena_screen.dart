import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../app_theme.dart';
import '../../settings_service.dart';
import '../mind_sfx.dart';
import '../progress_widgets.dart';
import 'arena_board.dart';
import 'arena_board_iso.dart';
import 'arena_campaign.dart';
import 'arena_engine.dart';
import 'arena_lang.dart';

const _tint = Color(0xFF26A69A);
const _loopTint = Color(0xFFFFA726);
const _ifTint = Color(0xFFAB47BC);

List<Node> _copy(List<Node> list) => [
      for (final n in list)
        switch (n) {
          Act a => Act(a.kind, a.n),
          Repeat r => Repeat(r.times, _copy(r.body)),
          Until u => Until(u.cond, negate: u.negate, body: _copy(u.body)),
          If i => If(i.cond, negate: i.negate, then: _copy(i.then), orElse: _copy(i.orElse)),
          _ => n,
        }
    ];

/// Robot Missions: program a small vehicle to finish jobs on a grid.
/// 111 levels, a garage of parts, blocks / Python / Arduino C, scored runs.
class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key});
  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends State<ArenaScreen> {
  late String _id;
  List<Node> _program = [];
  late List<Node> _slot;
  final List<List<Node>> _history = [];
  int _tab = 0; // 0 blocks, 1 python, 2 C
  final _py = TextEditingController();
  final _c = TextEditingController();
  final Set<Part> _chosen = {};

  RunOutcome? _out;
  int _frame = -1;
  Timer? _timer;
  bool _running = false;
  int _speed = 1;
  String _note = '';
  int _turns = 0; // quarter turns of the 3D view
  bool _solvedNow = false;
  bool _newBest = false;

  ArenaLevel get level => arenaLevel(_id);
  Vehicle get vehicle => {...level.required, ..._chosen};
  int get _index => arenaLevelIds.indexOf(_id);

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsService>();
    _id = arenaLevelIds.contains(s.arenaLevelId) ? s.arenaLevelId : 'l1';
    _chosen.addAll(Part.values.where((p) => s.arenaParts.contains(p.name)));
    _slot = _program;
    _py.addListener(_textChanged);
    _c.addListener(_textChanged);
  }

  void _textChanged() {
    if (mounted && !_running) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    _py.dispose();
    _c.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ levels

  void _goto(String id) {
    _timer?.cancel();
    context.read<SettingsService>().setArenaLevelId(id);
    setState(() {
      _id = id;
      _program = [];
      _slot = _program;
      _history.clear();
      _py.clear();
      _c.clear();
      _resetRun();
    });
  }

  void _resetRun() {
    _timer?.cancel();
    _running = false;
    _out = null;
    _frame = -1;
    _note = '';
    _solvedNow = false;
    _newBest = false;
  }

  // ----------------------------------------------------------- editing

  void _mutate(void Function() change) {
    if (_running) return;
    _history.add(_copy(_program));
    if (_history.length > 40) _history.removeAt(0);
    setState(() {
      if (_out != null) _resetRun();
      change();
    });
  }

  void _undo() {
    if (_running || _history.isEmpty) return;
    setState(() {
      _program = _history.removeLast();
      _slot = _program;
      _resetRun();
    });
  }

  void _clearAll() {
    if (_program.isEmpty) return;
    final before = _copy(_program);
    _mutate(() {
      _program = [];
      _slot = _program;
    });
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: const Text('Program cleared'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => setState(() {
            _program = before;
            _slot = _program;
          }),
        ),
      ));
  }

  void _add(Node n) {
    _mutate(() {
      _slot.add(n);
      if (n is Repeat) _slot = n.body;
      if (n is Until) _slot = n.body;
      if (n is If) _slot = n.then;
    });
    playMindSfx(context, MindSfx.flip);
  }

  void _remove(List<Node> list, Node n) => _mutate(() {
        list.remove(n);
        if (!_contains(_program, _slot)) _slot = _program;
      });

  bool _contains(List<Node> root, List<Node> target) {
    if (identical(root, target)) return true;
    for (final n in root) {
      final inner = switch (n) {
        Repeat r => [r.body],
        Until u => [u.body],
        If i => [i.then, i.orElse],
        _ => <List<Node>>[],
      };
      for (final l in inner) {
        if (_contains(l, target)) return true;
      }
    }
    return false;
  }

  List<Node>? _parentOfSlot(List<Node> root) {
    for (final n in root) {
      final inner = switch (n) {
        Repeat r => [r.body],
        Until u => [u.body],
        If i => [i.then, i.orElse],
        _ => <List<Node>>[],
      };
      for (final l in inner) {
        if (identical(l, _slot)) return root;
        final deeper = _parentOfSlot(l);
        if (deeper != null) return deeper;
      }
    }
    return null;
  }

  // -------------------------------------------------------------- run

  /// The program to run, from the open tab. Null (with a note) if the text has an error.
  List<Node>? _currentProgram() {
    if (_tab == 0) return _program;
    try {
      return parseProgram((_tab == 1 ? _py : _c).text, _tab == 1 ? Lang.python : Lang.c);
    } on LangError catch (e) {
      _note = e.toString();
      return null;
    }
  }

  void _run() {
    if (_running) return;
    _timer?.cancel();
    _resetRun();
    final prog = _currentProgram();
    if (prog == null) {
      setState(() {});
      return;
    }
    final out = runArena(level, prog, chosen: _chosen);
    if (out.frames.isEmpty) {
      setState(() => _note = out.error ?? 'Nothing to run.');
      return;
    }
    setState(() {
      _out = out;
      _frame = 0;
      _running = true;
    });
    _startTimer(out);
  }

  void _startTimer(RunOutcome out) {
    _timer?.cancel();
    final ms = (450 / _speed).round();
    _timer = Timer.periodic(Duration(milliseconds: ms), (t) {
      if (!mounted) return;
      if (_frame + 1 < out.frames.length) {
        setState(() => _frame++);
        if (out.frames[_frame].bumped) playMindSfx(context, MindSfx.wrong);
      } else {
        t.cancel();
        _finish(out);
      }
    });
  }

  Future<void> _finish(RunOutcome out) async {
    final settings = context.read<SettingsService>();
    if (out.solved) {
      playMindSfx(context, MindSfx.win);
      final isNew = await settings.recordArenaScore(_id, out.score);
      if (!mounted) return;
      setState(() {
        _running = false;
        _solvedNow = true;
        _newBest = isNew;
      });
    } else {
      playMindSfx(context, MindSfx.wrong);
      setState(() {
        _running = false;
        _note = out.error ?? 'Not finished yet: ${out.missing.take(3).join('; ')}.';
      });
    }
  }

  void _setSpeed(int s) {
    setState(() => _speed = s);
    final out = _out;
    if (_running && out != null) _startTimer(out);
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final lv = level;
    final frame = (_out != null && _frame >= 0 && _frame < _out!.frames.length) ? _out!.frames[_frame] : null;
    final blocks = _blocksNow();
    final liveScore = frame != null ? frame.time + 0.6 * blocks + partsCost(vehicle) : 0.6 * blocks + partsCost(vehicle);
    return Scaffold(
      appBar: AppBar(title: const Text('Robot Missions')),
      bottomNavigationBar: _bottomBar(colors, frame, blocks, liveScore),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
              _levelBar(colors),
              const SizedBox(height: 8),
              Text(lv.lesson, style: appFont(color: colors.mute, fontSize: 13, height: 1.4)),
              const SizedBox(height: 10),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: settings.arenaView3d
                      ? ArenaBoardIso(level: lv, frame: frame, vehicle: vehicle, turns: _turns)
                      : ArenaBoard(level: lv, frame: frame, vehicle: vehicle, colors: colors),
                ),
              ),
              _viewBar(colors, settings),
              const SizedBox(height: 4),
              _legend(colors),
              const SizedBox(height: 12),
              _garage(colors),
              const SizedBox(height: 12),
              _editorTabs(colors),
              const SizedBox(height: 8),
              if (_tab == 0) ..._blockEditor(colors) else ..._textEditor(colors),
              const SizedBox(height: 12),
              _resultPanel(colors, lv),
            ]),
          ),
        ),
      ),
    );
  }

  int _blocksNow() {
    if (_tab == 0) return countBlocks(_program);
    try {
      return countBlocks(parseProgram((_tab == 1 ? _py : _c).text, _tab == 1 ? Lang.python : Lang.c));
    } on LangError {
      return 0;
    }
  }

  Widget _levelBar(AppColors colors) {
    final i = _index;
    final lv = level;
    final cleared = context.watch<SettingsService>().arenaBest(_id) != null;
    return Row(children: [
      IconButton(
        tooltip: 'Previous level',
        onPressed: _running || i == 0 ? null : () => _goto(arenaLevelIds[i - 1]),
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _running ? null : () => _pickLevel(colors),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (cleared) Icon(Icons.check_circle_rounded, size: 16, color: colors.ok),
                if (cleared) const SizedBox(width: 4),
                Flexible(
                  child: Text(lv.name,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                Icon(Icons.arrow_drop_down_rounded, color: colors.mute),
              ]),
              Text('${lv.group}  •  level ${i + 1} of $arenaLevelCount',
                  style: appFont(color: colors.mute, fontSize: 12)),
            ]),
          ),
        ),
      ),
      IconButton(
        tooltip: 'Next level',
        onPressed: _running || i + 1 >= arenaLevelCount ? null : () => _goto(arenaLevelIds[i + 1]),
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ]);
  }

  void _pickLevel(AppColors colors) {
    final settings = context.read<SettingsService>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.bg,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .8,
        maxChildSize: .95,
        builder: (ctx, scroll) => ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
          Text('All levels', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
          Text('${settings.arenaClearedCount} of $arenaLevelCount cleared. Every level is open from the start.',
              style: appFont(color: colors.mute, fontSize: 12)),
          for (final g in arenaGroups) ...[
            const SizedBox(height: 16),
            Text(g.name, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w800)),
            Text(g.blurb, style: appFont(color: colors.mute, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var k = 0; k < g.count; k++)
                _levelDot(colors, settings, g.firstIndex + k, k + 1, ctx),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _levelDot(AppColors colors, SettingsService settings, int index, int label, BuildContext sheet) {
    final id = arenaLevelIds[index];
    final done = settings.arenaBest(id) != null;
    final here = id == _id;
    return Semantics(
      button: true,
      label: 'Level ${index + 1}${done ? ', cleared' : ''}',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          Navigator.pop(sheet);
          _goto(id);
        },
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: here ? _tint : colors.card,
            border: Border.all(color: done ? colors.ok : colors.line, width: 2),
          ),
          child: done && !here
              ? Icon(Icons.check_rounded, size: 18, color: colors.ok)
              : Text('$label', style: appFont(color: here ? Colors.white : colors.text, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
      ),
    );
  }

  Widget _viewBar(AppColors colors, SettingsService settings) {
    final is3d = settings.arenaView3d;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      ChoiceChip(label: const Text('3D'), selected: is3d, onSelected: (_) => settings.setArenaView3d(true)),
      const SizedBox(width: 8),
      ChoiceChip(label: const Text('2D'), selected: !is3d, onSelected: (_) => settings.setArenaView3d(false)),
      // Always there (disabled in 2D) so nothing jumps when you switch.
      IconButton(
        tooltip: 'Turn the board',
        onPressed: is3d ? () => setState(() => _turns = (_turns + 1) % 4) : null,
        icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
      ),
    ]);
  }

  Widget _legend(AppColors colors) {
    final w = level.newWorld();
    final bits = <String>[
      if (w.items.isNotEmpty && w.bins.isNotEmpty) 'Colour items go in the bin of the same colour',
      if (w.spots.isNotEmpty) 'Dashed squares need an item put down on them',
      if (w.crates.isNotEmpty) 'Push brown crates onto the X marks',
      if (w.finish != null) 'End on the checkered pad',
    ];
    if (bits.isEmpty) return const SizedBox.shrink();
    return Text(bits.join('  •  '), textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 12, height: 1.4));
  }

  Widget _garage(AppColors colors) {
    final need = level.required;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Garage', style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in Part.values)
            Tooltip(
              message: '${p.does}${need.contains(p) ? ' (this level needs it)' : ''}',
              child: FilterChip(
                label: Text('${p.label}  +${p.cost}'),
                selected: vehicle.contains(p),
                onSelected: _running || need.contains(p)
                    ? null
                    : (on) {
                        setState(() {
                          if (on) {
                            _chosen.add(p);
                          } else {
                            _chosen.remove(p);
                          }
                          _resetRun();
                        });
                        context.read<SettingsService>().setArenaParts([for (final c in _chosen) c.name]);
                      },
              ),
            ),
        ]),
        const SizedBox(height: 4),
        Text('Parts cost score. A lean vehicle is a strategy.', style: appFont(color: colors.mute, fontSize: 11)),
      ]),
    );
  }

  Widget _editorTabs(AppColors colors) {
    const names = ['Blocks', 'Python', 'Arduino C'];
    return Wrap(spacing: 8, runSpacing: 6, children: [
      for (var i = 0; i < names.length; i++)
        ChoiceChip(
          label: Text(names[i]),
          selected: _tab == i,
          onSelected: _running
              ? null
              : (_) => setState(() {
                    _tab = i;
                    _resetRun();
                  }),
        ),
    ]);
  }

  // ------------------------------------------------------ block editor

  List<Widget> _blockEditor(AppColors colors) {
    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.line)),
        child: _program.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(6),
                child: Text('Tap the blocks below to add them here.', style: appFont(color: colors.mute, fontSize: 13)),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: _tiles(colors, _program)),
      ),
      const SizedBox(height: 8),
      _palette(colors),
      const SizedBox(height: 4),
      Wrap(children: [
        TextButton.icon(
          onPressed: _running || _history.isEmpty ? null : _undo,
          icon: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Undo'),
        ),
        TextButton.icon(
          onPressed: _running || _program.isEmpty ? null : _clearAll,
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Clear'),
        ),
        TextButton.icon(
          onPressed: _running || identical(_slot, _program) ? null : () => setState(() => _slot = _parentOfSlot(_program) ?? _program),
          icon: const Icon(Icons.subdirectory_arrow_left_rounded, size: 18),
          label: const Text('Leave block'),
        ),
      ]),
    ];
  }

  String _condText(Cond c, bool negate) => negate ? 'NOT ${c.label}' : c.label;

  List<Widget> _tiles(AppColors colors, List<Node> list) {
    final out = <Widget>[];
    for (final n in list) {
      switch (n) {
        case Act a:
          out.add(_actTile(colors, list, a));
        case Repeat r:
          out.add(_container(colors, list, n, _loopTint, [
            _header(colors, 'Repeat', _loopTint, r.body, trailing: _stepper(colors, '${r.times}×', () {
              if (r.times > 1) _mutate(() => r.times--);
            }, () {
              if (r.times < ArenaLimits.maxRepeat) _mutate(() => r.times++);
            })),
            ..._tiles(colors, r.body),
          ]));
        case Until u:
          out.add(_container(colors, list, n, _loopTint, [
            _header(colors, 'Repeat until ${_condText(u.cond, u.negate)}', _loopTint, u.body),
            ..._tiles(colors, u.body),
          ]));
        case If i:
          out.add(_container(colors, list, n, _ifTint, [
            _header(colors, 'If ${_condText(i.cond, i.negate)}', _ifTint, i.then),
            ..._tiles(colors, i.then),
            _header(colors, 'Else', _ifTint, i.orElse),
            ..._tiles(colors, i.orElse),
          ]));
        default:
          break;
      }
    }
    return out;
  }

  Widget _header(AppColors colors, String label, Color tint, List<Node> slot, {Widget? trailing}) {
    final selected = identical(_slot, slot);
    return InkWell(
      onTap: _running ? null : () => setState(() => _slot = slot),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: selected ? .3 : .12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? tint : Colors.transparent, width: 2),
        ),
        child: Row(children: [
          Expanded(child: Text(label, style: appFont(color: colors.text, fontSize: 13, fontWeight: FontWeight.w700))),
          if (selected) Text('adding here', style: appFont(color: colors.mute, fontSize: 11)),
          if (trailing != null) trailing,
        ]),
      ),
    );
  }

  Widget _container(AppColors colors, List<Node> parent, Node n, Color tint, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      decoration: BoxDecoration(border: Border(left: BorderSide(color: tint, width: 3))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
        _removeButton(parent, n),
      ]),
    );
  }

  Widget _removeButton(List<Node> parent, Node n) => IconButton(
        tooltip: 'Remove this block',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.close_rounded, size: 18),
        onPressed: _running ? null : () => _remove(parent, n),
      );

  Widget _stepper(AppColors colors, String label, VoidCallback minus, VoidCallback plus) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
          tooltip: 'Fewer',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
          onPressed: _running ? null : minus),
      Text(label, style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
      IconButton(
          tooltip: 'More',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
          onPressed: _running ? null : plus),
    ]);
  }

  Widget _actTile(AppColors colors, List<Node> parent, Act a) {
    final (label, icon) = switch (a.kind) {
      ActKind.forward => ('Forward', Icons.arrow_upward_rounded),
      ActKind.left => ('Turn left', Icons.turn_left_rounded),
      ActKind.right => ('Turn right', Icons.turn_right_rounded),
      ActKind.pick => ('Pick up', Icons.back_hand_rounded),
      ActKind.drop => ('Put down', Icons.south_rounded),
    };
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(color: _tint.withValues(alpha: .14), borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(icon, size: 16, color: _tint),
        const SizedBox(width: 6),
        Expanded(child: Text(label, style: appFont(color: colors.text, fontSize: 13, fontWeight: FontWeight.w700))),
        if (a.kind == ActKind.forward)
          _stepper(colors, '${a.n}', () {
            if (a.n > 1) _mutate(() => a.n--);
          }, () {
            if (a.n < ArenaLimits.maxForward) _mutate(() => a.n++);
          }),
        _removeButton(parent, a),
      ]),
    );
  }

  Widget _palette(AppColors colors) {
    final v = vehicle;
    Widget btn(String label, IconData icon, VoidCallback? onTap, {Color color = _tint, String? why}) {
      final b = Opacity(
        opacity: onTap == null ? .45 : 1,
        child: ActionChip(
          avatar: Icon(icon, size: 16, color: color),
          label: Text(label),
          side: BorderSide(color: color),
          onPressed: onTap,
        ),
      );
      return why == null ? b : Tooltip(message: why, child: b);
    }

    final can = !_running;
    return Wrap(spacing: 8, runSpacing: 6, children: [
      btn('Forward', Icons.arrow_upward_rounded, can ? () => _add(Act(ActKind.forward)) : null),
      btn('Turn left', Icons.turn_left_rounded, can ? () => _add(Act(ActKind.left)) : null),
      btn('Turn right', Icons.turn_right_rounded, can ? () => _add(Act(ActKind.right)) : null),
      btn('Pick up', Icons.back_hand_rounded, can && v.contains(Part.gripper) ? () => _add(Act(ActKind.pick)) : null,
          why: v.contains(Part.gripper) ? null : 'Needs the Gripper'),
      btn('Put down', Icons.south_rounded, can && v.contains(Part.gripper) ? () => _add(Act(ActKind.drop)) : null,
          why: v.contains(Part.gripper) ? null : 'Needs the Gripper'),
      btn('Repeat', Icons.repeat_rounded, can ? () => _add(Repeat(2)) : null, color: _loopTint),
      btn('Repeat until', Icons.sync_rounded, can && v.contains(Part.sensor) ? () => _addConditional(true) : null,
          color: _loopTint, why: v.contains(Part.sensor) ? null : 'Needs the Sensor'),
      btn('If / else', Icons.call_split_rounded, can && v.contains(Part.sensor) ? () => _addConditional(false) : null,
          color: _ifTint, why: v.contains(Part.sensor) ? null : 'Needs the Sensor'),
    ]);
  }

  Future<void> _addConditional(bool isLoop) async {
    final colors = AppColors.of(context.read<SettingsService>().theme);
    final picked = await showModalBottomSheet<(Cond, bool)>(
      context: context,
      backgroundColor: colors.bg,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
          Text(isLoop ? 'Repeat until...' : 'If...', style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800)),
          for (final c in Cond.values) ...[
            ListTile(dense: true, title: Text(c.label), onTap: () => Navigator.pop(ctx, (c, false))),
            ListTile(dense: true, title: Text('NOT: ${c.label}'), onTap: () => Navigator.pop(ctx, (c, true))),
          ],
        ]),
      ),
    );
    if (picked == null || !mounted) return;
    _add(isLoop ? Until(picked.$1, negate: picked.$2) : If(picked.$1, negate: picked.$2));
  }

  // ------------------------------------------------------- text editor

  List<Widget> _textEditor(AppColors colors) {
    final lang = _tab == 1 ? Lang.python : Lang.c;
    final ctl = _tab == 1 ? _py : _c;
    String status;
    var ok = true;
    if (ctl.text.trim().isEmpty) {
      status = 'Write your program, or start from your blocks.';
      ok = true;
    } else {
      try {
        final p = parseProgram(ctl.text, lang);
        status = 'Looks good, ${countBlocks(p)} block${countBlocks(p) == 1 ? '' : 's'}';
      } on LangError catch (e) {
        status = e.toString();
        ok = false;
      }
    }
    final snippets = lang == Lang.python
        ? ['forward(1)', 'turn_left()', 'turn_right()', 'pick()', 'drop()', 'for _ in range(4):\n    ', 'while not at_goal():\n    ', 'if front_clear():\n    ']
        : ['forward(1);', 'turnLeft();', 'turnRight();', 'pick();', 'drop();', 'for (int i = 0; i < 4; i++) {\n  \n}', 'while (!atGoal()) {\n  \n}', 'if (frontClear()) {\n  \n}'];
    return [
      TextField(
        controller: ctl,
        enabled: !_running,
        minLines: 8,
        maxLines: 14,
        maxLength: ArenaLimits.maxSourceChars,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: lang == Lang.python ? 'forward(3)\nturn_right()' : 'void mission() {\n  forward(3);\n  turnRight();\n}',
          counterText: '',
        ),
      ),
      const SizedBox(height: 4),
      // Reserved height so the screen does not jump as the message changes.
      SizedBox(
        height: 38,
        child: Text(status, style: appFont(color: ok ? colors.ok : colors.bad, fontSize: 12, height: 1.3), maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      Wrap(spacing: 6, runSpacing: 6, children: [
        ActionChip(
          avatar: const Icon(Icons.auto_fix_high_rounded, size: 16),
          label: const Text('Start from my blocks'),
          onPressed: _running || _program.isEmpty
              ? null
              : () {
                  ctl.text = programToText(_program, lang);
                },
        ),
        for (final s in snippets)
          ActionChip(
            label: Text(s.split('\n').first, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            onPressed: _running ? null : () => _insert(ctl, s),
          ),
      ]),
      const SizedBox(height: 6),
      Text(
        lang == Lang.python
            ? 'Sensors: front_clear() item_ahead() bin_ahead() holding() at_goal() bin_matches() crate_ahead() spot_empty(). Sensors need the Sensor part.'
            : 'Sensors: frontClear() itemAhead() binAhead() holding() atGoal() binMatches() crateAhead() spotEmpty(). Sensors need the Sensor part.',
        style: appFont(color: colors.mute, fontSize: 11, height: 1.4),
      ),
    ];
  }

  void _insert(TextEditingController c, String s) {
    final t = c.text;
    final sel = c.selection;
    final at = sel.isValid ? sel.start : t.length;
    final prefix = t.isNotEmpty && at > 0 && t[at - 1] != '\n' ? '\n' : '';
    final text = t.replaceRange(at, sel.isValid ? sel.end : at, '$prefix$s${s.endsWith('\n') || s.endsWith('    ') || s.endsWith('}') ? '' : '\n'}');
    c.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    HapticFeedback.selectionClick();
  }

  // ------------------------------------------------------------ results

  Widget _resultPanel(AppColors colors, ArenaLevel lv) {
    final settings = context.watch<SettingsService>();
    final best = settings.arenaBest(_id);
    final par = lv.parScore;
    final out = _out;
    final lines = <Widget>[];
    Color border = colors.line;
    if (_solvedNow && out != null) {
      border = colors.ok;
      lines.add(Text(_newBest ? 'Solved. New best score.' : 'Solved.',
          style: appFont(color: colors.ok, fontSize: 16, fontWeight: FontWeight.w800)));
      lines.add(Text(
        'Score ${out.score.toStringAsFixed(1)} = time ${out.time.toStringAsFixed(1)} s + ${out.blocks} block${out.blocks == 1 ? '' : 's'} x 0.6 + parts ${out.parts.toStringAsFixed(1)}  (lower is better)',
        style: appFont(color: colors.text, fontSize: 13, height: 1.4),
      ));
      if (par != null) {
        lines.add(Text(
          out.score <= par + 1e-9 ? 'You matched or beat the reference run (${par.toStringAsFixed(1)}).' : 'Reference run: ${par.toStringAsFixed(1)}. Can you get lower?',
          style: appFont(color: colors.mute, fontSize: 12),
        ));
      }
    } else if (_note.isNotEmpty) {
      border = colors.bad;
      lines.add(Text(_note, style: appFont(color: colors.text, fontSize: 13, height: 1.4)));
    } else {
      lines.add(Text(
        best != null
            ? 'Your best here: ${best.toStringAsFixed(1)}${par != null ? '   Reference run: ${par.toStringAsFixed(1)}' : ''}'
            : (par != null ? 'Reference run to beat: ${par.toStringAsFixed(1)}  (scores are kept on this device)' : 'Scores are kept on this device.'),
        style: appFont(color: colors.mute, fontSize: 12, height: 1.4),
      ));
    }
    final hasNext = _index + 1 < arenaLevelCount;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ...lines,
        if (_solvedNow && hasNext) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => _goto(arenaLevelIds[_index + 1]),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Next level'),
          ),
        ],
        if (_solvedNow) GameResultFooter(colors: colors, gameId: 'robot_arena', score: settings.arenaClearedCount),
      ]),
    );
  }

  Widget _bottomBar(AppColors colors, StepFrame? frame, int blocks, double liveScore) {
    Widget stat(String label, String value) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(value, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w800)),
            Text(label, style: appFont(color: colors.mute, fontSize: 10)),
          ]),
        );
    return Material(
      color: colors.card,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  stat('time', '${(frame?.time ?? 0).toStringAsFixed(1)} s'),
                  stat('blocks', '$blocks'),
                  stat('score', liveScore.toStringAsFixed(1)),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: 1, label: Text('1x')),
                      ButtonSegment(value: 2, label: Text('2x')),
                      ButtonSegment(value: 4, label: Text('4x')),
                    ],
                    selected: {_speed},
                    onSelectionChanged: (s) => _setSpeed(s.first),
                  ),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  IconButton(
                    tooltip: 'Reset the run',
                    onPressed: _out == null && _note.isEmpty ? null : () => setState(_resetRun),
                    icon: const Icon(Icons.restart_alt_rounded),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                        onPressed: _running ? null : _run,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(_running ? 'Running...' : 'Run', style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
