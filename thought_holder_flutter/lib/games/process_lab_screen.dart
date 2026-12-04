import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import 'game_widgets.dart';
import 'mind_sfx.dart';
import 'process_lab_logic.dart';
import 'progress_widgets.dart';

const _tint = Color(0xFFFF8A65);

/// Build a process by dragging and tapping blocks. Typing is optional: you can
/// also say it in words and the AI (or your device) turns it into blocks.
class ProcessLabScreen extends StatefulWidget {
  const ProcessLabScreen({super.key});
  @override
  State<ProcessLabScreen> createState() => _ProcessLabScreenState();
}

class _ProcessLabScreenState extends State<ProcessLabScreen> {
  final _input = TextEditingController();
  late String _title;
  int _idx = 0; // which challenge is on screen (0-based); Previous and Next move it
  final Map<int, _Draft> _drafts = {}; // work in progress, kept so Previous brings it back
  late List<ProcessStep> _tray;
  List<ProcessStep> _steps = [];
  final List<List<ProcessStep>> _undo = [];
  Set<String> _fresh = {};
  int? _selected;
  bool _busy = false;
  bool _done = false;
  bool _say = false; // the typing box is tucked away until asked for
  bool _usedAi = false;
  String _note = '';
  int _tweaks = 0;

  @override
  void initState() {
    super.initState();
    _go(context.read<SettingsService>().gameLevel('process_lab') - 1, save: false);
  }

  /// Shows challenge [i], keeping what was built on the one we leave.
  void _go(int i, {bool save = true}) {
    if (save && !_done) {
      _drafts[_idx] = _Draft(_steps, [..._undo], _tray, _tweaks);
    }
    _idx = max(0, i);
    _title = processPrompts[_idx % processPrompts.length];
    final d = _drafts[_idx];
    _tray = d != null ? d.tray : [...kitFor(_title)];
    _steps = d != null ? d.steps : [];
    _undo
      ..clear()
      ..addAll(d?.undo ?? const []);
    _fresh = {};
    _selected = null;
    _note = '';
    _tweaks = d?.tweaks ?? 0;
    _done = false;
    _say = false;
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------- editing steps

  void _commit(List<ProcessStep> next, {String note = '', Set<String>? fresh, int? select}) {
    setState(() {
      _undo.add(_steps);
      if (_undo.length > 30) _undo.removeAt(0);
      _steps = next;
      _fresh = fresh ?? {};
      _selected = select;
      _note = note;
      _tweaks++;
    });
  }

  void _add(ProcessStep s, {int? at}) {
    HapticFeedback.selectionClick();
    playMindSfx(context, MindSfx.flip);
    final list = [..._steps];
    final i = (at ?? list.length).clamp(0, list.length);
    list.insert(i, s);
    // A step with options asks which one right away, because that is the fun part.
    _commit(list, note: 'Added "${s.label}"', fresh: {s.label}, select: i);
  }

  void _removeAt(int i) {
    final gone = _steps[i].label;
    _commit([..._steps]..removeAt(i), note: 'Removed "$gone"');
  }

  void _move(int i, int to) {
    if (to < 0 || to >= _steps.length) return;
    final list = [..._steps];
    list.insert(to, list.removeAt(i));
    _commit(list, note: 'Moved', select: to);
  }

  void _pickChoice(int i, String c) {
    final list = [..._steps];
    list[i] = list[i].withDetail(list[i].detail == c ? '' : c);
    playMindSfx(context, MindSfx.match);
    _commit(list, note: list[i].detail.isEmpty ? 'Cleared the style' : '"${list[i].label}": $c', select: i);
  }

  void _reorder(int oldI, int newI) {
    if (newI > oldI) newI--;
    if (oldI == newI) return;
    final list = [..._steps];
    list.insert(newI, list.removeAt(oldI));
    _commit(list, note: 'Reordered', select: newI);
  }

  void _undoLast() {
    if (_undo.isEmpty) return;
    setState(() {
      _steps = _undo.removeLast();
      _fresh = {};
      _selected = null;
      _note = 'Undone';
    });
  }

  Future<void> _rename(int i) async {
    final c = TextEditingController(text: _steps[i].label);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename this step'),
        content: TextField(controller: c, autofocus: true, onSubmitted: (v) => Navigator.pop(ctx, v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty && mounted) {
      final list = [..._steps];
      list[i] = list[i].withLabel(v.trim());
      _commit(list, note: 'Renamed', select: i);
    }
  }

  // --------------------------------------------------------- say it instead

  Future<void> _submit() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final settings = context.read<SettingsService>();
    final building = _steps.isEmpty;
    setState(() => _busy = true);
    List<ProcessStep>? next;
    var note = '';
    if (settings.hasGroqKey) {
      next = await askProcessAi(apiKey: settings.groqApiKey, title: _title, description: text, current: _steps);
      if (next != null) {
        _usedAi = true;
        note = building ? 'Built with AI' : 'Updated with AI';
      }
    }
    if (next == null) {
      if (building) {
        next = localSteps(text);
        note = 'Built on your device';
      } else {
        final r = localEdit(_steps, text);
        next = r.steps;
        note = r.note;
      }
      if (!settings.hasGroqKey) note += ' · connect Groq in Settings for smarter edits';
    }
    if (!mounted) return;
    final before = _steps.map((s) => s.label).toSet();
    final after = next.map((s) => s.label).toSet();
    setState(() => _busy = false);
    if (next.isEmpty) {
      setState(() => _note = 'Nothing came out. Try a few more words, or use the blocks.');
      return;
    }
    _commit(next, note: note, fresh: after.difference(before));
    _input.clear();
  }

  Future<void> _askKit() async {
    final settings = context.read<SettingsService>();
    if (!settings.hasGroqKey) {
      setState(() => _note = 'Connect Groq in Settings to get AI blocks.');
      return;
    }
    setState(() => _busy = true);
    final more = await askKitAi(apiKey: settings.groqApiKey, title: _title);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (more == null || more.isEmpty) {
        _note = 'The AI did not answer. Try again in a moment.';
      } else {
        _usedAi = true;
        final have = _tray.map((s) => s.label.toLowerCase()).toSet();
        _tray = [..._tray, ...more.where((s) => !have.contains(s.label.toLowerCase()))];
        _note = 'Added ${more.length} AI blocks to the tray';
      }
    });
  }

  Future<void> _finish() async {
    final settings = context.read<SettingsService>();
    playMindSfx(context, MindSfx.win);
    await settings.recordGameScore('process_lab', _steps.length);
    await settings.setGameLevel('process_lab', settings.gameLevel('process_lab') + 1);
    _drafts.remove(_idx);
    if (mounted) setState(() => _done = true);
  }

  // --------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    return Scaffold(
      appBar: AppBar(title: const Text('Process Lab')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: _done ? _finished(colors) : _designer(colors, settings),
          ),
        ),
      ),
    );
  }

  Widget _designer(AppColors colors, SettingsService settings) {
    final reduce = settings.reduceAnimations;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 8), children: [
          Row(children: [
            Tag('Level ${settings.gameLevel('process_lab')}', color: _tint),
            const SizedBox(width: 8),
            if (_steps.isNotEmpty) Tag('${_steps.length} steps', color: colors.mute),
            const Spacer(),
            IconButton(
              tooltip: 'Previous challenge',
              onPressed: _idx == 0 ? null : () => setState(() => _go(_idx - 1)),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text('${_idx + 1}', style: appFont(color: colors.mute, fontWeight: FontWeight.w800)),
            IconButton(
              tooltip: 'Next challenge',
              onPressed: () => setState(() => _go(_idx + 1)),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ]),
          Text(_title, style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            _steps.isEmpty
                ? 'Tap a block or drag it into the flow. Order matters.'
                : 'Drag cards to reorder. Tap one to change how it is done.',
            style: appFont(color: colors.mute, fontSize: 14),
          ),
          const SizedBox(height: 12),
          _flow(colors, reduce),
          if (_note.isNotEmpty && !_busy)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_note, style: appFont(color: colors.gold, fontSize: 12.5)),
            ),
          if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ]),
      ),
      _tray_(colors, reduce),
      _bottomBar(colors),
    ]);
  }

  Widget _flow(AppColors colors, bool reduce) {
    if (_steps.isEmpty) {
      return DragTarget<ProcessStep>(
        onAcceptWithDetails: (d) => _add(d.data),
        builder: (_, cand, _) => AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 150,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cand.isNotEmpty ? _tint.withValues(alpha: .18) : colors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cand.isNotEmpty ? _tint : colors.line, width: 2),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.touch_app_rounded, size: 34, color: cand.isNotEmpty ? _tint : colors.mute),
            const SizedBox(height: 8),
            Text('Drop your first block here', style: appFont(color: colors.mute, fontSize: 15)),
          ]),
        ),
      );
    }
    return Column(children: [
      ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: _steps.length,
        onReorder: _reorder,
        proxyDecorator: (child, _, anim) => AnimatedBuilder(
          animation: anim,
          builder: (_, c) => Transform.scale(scale: 1 + 0.05 * anim.value, child: Material(color: Colors.transparent, child: c)),
          child: child,
        ),
        itemBuilder: (_, i) => Padding(
          key: ValueKey('step_$i${_steps[i].label}'),
          padding: const EdgeInsets.only(bottom: 4),
          child: DragTarget<ProcessStep>(
            onAcceptWithDetails: (d) => _add(d.data, at: i),
            builder: (_, cand, _) => Column(children: [
              if (cand.isNotEmpty) _dropLine(),
              ReorderableDelayedDragStartListener(
                index: i,
                child: _StepCard3D(
                  index: i,
                  step: _steps[i],
                  selected: _selected == i,
                  fresh: _fresh.contains(_steps[i].label),
                  colors: colors,
                  reduce: reduce,
                  last: i == _steps.length - 1,
                  handle: ReorderableDragStartListener(
                    index: i,
                    child: Icon(Icons.drag_indicator_rounded, color: colors.mute),
                  ),
                  onTap: () => setState(() => _selected = _selected == i ? null : i),
                  onPick: (c) => _pickChoice(i, c),
                  onRemove: () => _removeAt(i),
                  onUp: () => _move(i, i - 1),
                  onDown: () => _move(i, i + 1),
                  onRename: () => _rename(i),
                ),
              ),
            ]),
          ),
        ),
      ),
      DragTarget<ProcessStep>(
        onAcceptWithDetails: (d) => _add(d.data),
        builder: (_, cand, _) => AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: cand.isNotEmpty ? 56 : 30,
          alignment: Alignment.center,
          decoration: cand.isNotEmpty
              ? BoxDecoration(color: _tint.withValues(alpha: .15), borderRadius: BorderRadius.circular(12), border: Border.all(color: _tint, width: 2))
              : null,
          child: Text(cand.isNotEmpty ? 'Drop to add at the end' : 'Drag blocks here to add',
              style: appFont(color: cand.isNotEmpty ? _tint : colors.mute, fontSize: 12)),
        ),
      ),
    ]);
  }

  Widget _dropLine() => Container(
        height: 6,
        margin: const EdgeInsets.symmetric(vertical: 3),
        decoration: BoxDecoration(color: _tint, borderRadius: BorderRadius.circular(3)),
      );

  Widget _tray_(AppColors colors, bool reduce) {
    final used = _steps.map((s) => s.label).toSet();
    return Container(
      constraints: const BoxConstraints(maxHeight: 190),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(color: colors.card, border: Border(top: BorderSide(color: colors.line))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Blocks', style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.w800)),
          const Spacer(),
          TextButton.icon(
            onPressed: _busy ? null : _askKit,
            icon: const Icon(Icons.auto_awesome, size: 15),
            label: const Text('More blocks (AI)'),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ]),
        Flexible(
          child: SingleChildScrollView(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final b in _tray)
                _TrayBlock(
                  step: b,
                  colors: colors,
                  reduce: reduce,
                  used: used.contains(b.label),
                  onTap: () => _add(b),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 4),
      ]),
    );
  }

  Widget _bottomBar(AppColors colors) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      color: colors.bg,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_say)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 3,
                  style: appFont(color: colors.text),
                  decoration: InputDecoration(
                    hintText: _steps.isEmpty ? 'Describe it...' : 'e.g. remove the lettuce, cut it diagonally',
                    hintStyle: appFont(color: colors.mute),
                    filled: true,
                    fillColor: colors.card,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(height: 48, child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('Go'))),
            ]),
          ),
        Row(children: [
          IconButton(
            tooltip: 'Undo',
            onPressed: _undo.isEmpty ? null : _undoLast,
            icon: const Icon(Icons.undo_rounded),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _say = !_say),
            icon: Icon(_say ? Icons.keyboard_hide_rounded : Icons.keyboard_rounded, size: 18),
            label: Text(_say ? 'Hide typing' : 'Type it instead'),
          ),
          const Spacer(),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: colors.ok, foregroundColor: Colors.black),
            onPressed: _busy || _steps.isEmpty ? null : _finish,
            icon: const Icon(Icons.check_rounded),
            label: const Text("It's perfect"),
          ),
        ]),
      ]),
    );
  }

  Widget _finished(AppColors colors) {
    String line(int i) => '${i + 1}. ${_steps[i].label}${_steps[i].detail.isEmpty ? '' : ' (${_steps[i].detail})'}';
    return ListView(padding: const EdgeInsets.all(20), children: [
      const SizedBox(height: 20),
      const Icon(Icons.account_tree_rounded, size: 56, color: _tint),
      const SizedBox(height: 12),
      Text('Process designed!',
          textAlign: TextAlign.center, style: appFont(color: colors.text, fontSize: 28, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text('"$_title" in ${_steps.length} steps after $_tweaks change${_tweaks == 1 ? '' : 's'}${_usedAi ? ', with AI' : ''}.',
          textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 15, height: 1.4)),
      GameResultFooter(colors: colors, gameId: 'process_lab', score: _steps.length),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        onPressed: () => Clipboard.setData(ClipboardData(text: '$_title\n${[for (var i = 0; i < _steps.length; i++) line(i)].join('\n')}')),
        icon: const Icon(Icons.copy_rounded),
        label: const Text('Copy the steps'),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 52,
        child: FilledButton(
          onPressed: () {
            _drafts.remove(_idx);
            setState(() => _go(_idx + 1, save: false));
          },
          child: Text('Next challenge', style: appFont(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- 3D widgets

/// Tilts toward the pointer (mouse) and sinks when pressed, with a layered
/// shadow so it looks like it sits above the page.
class _Tilt3D extends StatefulWidget {
  final Widget child;
  final bool reduce;
  final VoidCallback? onTap;
  const _Tilt3D({required this.child, required this.reduce, this.onTap});
  @override
  State<_Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<_Tilt3D> {
  Offset _t = Offset.zero; // -1..1 across the widget
  bool _down = false;

  void _hover(PointerEvent e, Size s) {
    if (widget.reduce || s.isEmpty) return;
    setState(() => _t = Offset((e.localPosition.dx / s.width) * 2 - 1, (e.localPosition.dy / s.height) * 2 - 1));
  }

  @override
  Widget build(BuildContext context) {
    final tilt = widget.reduce ? Offset.zero : _t;
    final m = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateX(-tilt.dy * 0.10)
      ..rotateY(tilt.dx * 0.10)
      ..scaleByDouble(_down ? 0.97 : 1.0, _down ? 0.97 : 1.0, 1, 1);
    return LayoutBuilder(
      builder: (_, box) => MouseRegion(
        onHover: (e) => _hover(e, Size(box.maxWidth, box.maxHeight.isFinite ? box.maxHeight : 60)),
        onExit: (_) => setState(() => _t = Offset.zero),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            transform: m,
            transformAlignment: Alignment.center,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

List<BoxShadow> _depth(Color c, double h, bool glow) => [
      BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 10 * h, offset: Offset(0, 6 * h)),
      BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 2, offset: Offset(0, 2 * h)),
      if (glow) BoxShadow(color: c.withValues(alpha: .45), blurRadius: 16, spreadRadius: 1),
    ];

class _TrayBlock extends StatelessWidget {
  final ProcessStep step;
  final AppColors colors;
  final bool reduce;
  final bool used;
  final VoidCallback onTap;
  const _TrayBlock({required this.step, required this.colors, required this.reduce, required this.used, required this.onTap});

  Widget _face({double opacity = 1}) => Opacity(
        opacity: opacity,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(colors.card, _tint, .28)!, Color.lerp(colors.card, _tint, .08)!],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _tint.withValues(alpha: .6)),
            boxShadow: _depth(_tint, .7, false),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(step.emoji.isEmpty ? '🔹' : step.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 7),
            Text(step.label, style: appFont(color: colors.text, fontSize: 13, fontWeight: FontWeight.w700, height: 1.1)),
            if (step.choices.isNotEmpty) ...[
              const SizedBox(width: 5),
              Icon(Icons.tune_rounded, size: 13, color: colors.mute),
            ],
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Draggable<ProcessStep>(
      data: step,
      feedback: Material(color: Colors.transparent, child: Transform.scale(scale: 1.08, child: _face())),
      childWhenDragging: _face(opacity: .3),
      child: _Tilt3D(reduce: reduce, onTap: onTap, child: _face(opacity: used ? .6 : 1)),
    );
  }
}

class _StepCard3D extends StatelessWidget {
  final int index;
  final ProcessStep step;
  final bool selected;
  final bool fresh;
  final bool last;
  final bool reduce;
  final AppColors colors;
  final Widget handle;
  final VoidCallback onTap, onRemove, onUp, onDown, onRename;
  final void Function(String) onPick;
  const _StepCard3D({
    required this.index,
    required this.step,
    required this.selected,
    required this.fresh,
    required this.last,
    required this.reduce,
    required this.colors,
    required this.handle,
    required this.onTap,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
    required this.onRename,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final accent = selected ? colors.gold : (fresh ? colors.ok : _tint);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + min(index, 8) * 30),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateX((1 - t) * -0.5)
            ..translateByDouble(0, (1 - t) * 20, 0, 1),
          child: child,
        ),
      ),
      child: Column(children: [
        _Tilt3D(
          reduce: reduce,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(colors.card, accent, selected ? .30 : .16)!, colors.card],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent, width: selected ? 2 : 1.2),
              boxShadow: _depth(accent, selected ? 1.5 : 1, selected || fresh),
            ),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: accent.withValues(alpha: .25), shape: BoxShape.circle),
                  child: Text('${index + 1}', style: appFont(color: accent, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
                const SizedBox(width: 10),
                Text(step.emoji.isEmpty ? '🔹' : step.emoji, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(step.label, style: appFont(color: colors.text, fontSize: 15.5, fontWeight: FontWeight.w700)),
                    if (step.detail.isNotEmpty)
                      Text(step.detail, style: appFont(color: accent, fontSize: 13, fontWeight: FontWeight.w700)),
                  ]),
                ),
                handle,
              ]),
              if (selected) ...[
                const SizedBox(height: 10),
                if (step.choices.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final c in step.choices)
                        ChoiceChip(
                          label: Text(c),
                          selected: step.detail == c,
                          onSelected: (_) => onPick(c),
                          visualDensity: VisualDensity.compact,
                        ),
                    ]),
                  ),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  IconButton(tooltip: 'Move up', visualDensity: VisualDensity.compact, onPressed: index == 0 ? null : onUp, icon: const Icon(Icons.arrow_upward_rounded, size: 20)),
                  IconButton(tooltip: 'Move down', visualDensity: VisualDensity.compact, onPressed: last ? null : onDown, icon: const Icon(Icons.arrow_downward_rounded, size: 20)),
                  IconButton(tooltip: 'Rename', visualDensity: VisualDensity.compact, onPressed: onRename, icon: const Icon(Icons.edit_rounded, size: 20)),
                  IconButton(tooltip: 'Remove', visualDensity: VisualDensity.compact, onPressed: onRemove, icon: Icon(Icons.delete_outline_rounded, size: 20, color: colors.bad)),
                ]),
              ],
            ]),
          ),
        ),
        if (!last) Icon(Icons.keyboard_arrow_down_rounded, color: colors.line, size: 22),
      ]),
    );
  }
}

/// What was built on one challenge, so going Previous and Next never loses it.
class _Draft {
  final List<ProcessStep> steps;
  final List<List<ProcessStep>> undo;
  final List<ProcessStep> tray;
  final int tweaks;
  _Draft(this.steps, this.undo, this.tray, this.tweaks);
}
