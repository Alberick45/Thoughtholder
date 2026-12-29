import 'smart_questions_card.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../database_helper.dart';
import '../utils/effort.dart';
import '../services/doable_guide.dart';
import '../services/intent_detection_service.dart';
import '../thought_provider.dart';
import '../utils/natural_date_parser.dart';

/// Guided "Make it doable": a few plain questions that turn a vague idea into
/// something a person can start. Every question can be skipped.
///
/// Filing is handed back to the caller so this file never needs to know how
/// buckets are chosen or undone:
///  * [suggestBuckets]: best bucket names for this idea (may be empty)
///  * [fileTo]: files the idea straight into a bucket
///  * [chooseBucket]: opens the normal bucket picker (it files by itself)
class MakeDoableSheet extends StatefulWidget {
  final ThoughtProvider provider;
  final Map<String, dynamic> thought;
  final AppColors colors;
  final List<String> Function() suggestBuckets;
  final Future<void> Function(String bucket) fileTo;
  final void Function() chooseBucket;
  const MakeDoableSheet({
    super.key,
    required this.provider,
    required this.thought,
    required this.colors,
    required this.suggestBuckets,
    required this.fileTo,
    required this.chooseBucket,
  });

  static Future<void> show(
    BuildContext context, {
    required ThoughtProvider provider,
    required Map<String, dynamic> thought,
    required AppColors colors,
    required List<String> Function() suggestBuckets,
    required Future<void> Function(String bucket) fileTo,
    required void Function() chooseBucket,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => MakeDoableSheet(
        provider: provider,
        thought: thought,
        colors: colors,
        suggestBuckets: suggestBuckets,
        fileTo: fileTo,
        chooseBucket: chooseBucket,
      ),
    );
  }

  @override
  State<MakeDoableSheet> createState() => _MakeDoableSheetState();
}

class _MakeDoableSheetState extends State<MakeDoableSheet> {
  late final String _id = widget.thought['id'] as String;
  late final IntentResult _detected = IntentDetectionService.detect((widget.thought['content'] as String?) ?? '');
  late String _intent = (widget.thought['intent_type'] as String?) ?? _detected.intentType;
  late final _action = TextEditingController(text: _firstNonEmpty(widget.thought['action_text'], _detected.action));
  late final _state = TextEditingController();
  late final _unit = TextEditingController(text: (widget.thought['goal_unit'] as String?) ?? _detected.goalUnit ?? '');
  late final _count = TextEditingController(
      text: '${(widget.thought['goal_target'] as num?)?.toInt() ?? _detected.goalTarget ?? ''}');
  late final _cue = TextEditingController(text: _firstNonEmpty(widget.thought['trigger_text'], _detected.trigger));
  late DateTime? _due = (widget.thought['deadline_at'] as num?) != null
      ? DateTime.fromMillisecondsSinceEpoch((widget.thought['deadline_at'] as num).toInt())
      : _detected.deadline;
  final TextEditingController _dueText = TextEditingController();
  late String _effort = (widget.thought['time_val'] as String?) ?? 'Medium';
  late String _where = ((widget.thought['where_val'] as String?)?.trim().isNotEmpty == true) ? (widget.thought['where_val'] as String).trim() : 'unset';
  MeasureKind? _kind;
  int _percent = 30;
  int _minutes = 25;
  final List<TextEditingController> _steps = [];
  bool _saving = false;
  late final bool _alreadyFiled = ((widget.thought['bucket'] as String?) ?? '').trim().isNotEmpty &&
      (widget.thought['bucket'] as String) != 'Unsorted';

  static String _firstNonEmpty(Object? a, String? b) {
    final x = (a as String?)?.trim() ?? '';
    return x.isNotEmpty ? x : (b ?? '');
  }

  @override
  void initState() {
    super.initState();
    final saved = (widget.thought['measure_text'] as String?) ?? '';
    _kind = kindOfMeasure(saved);
    if (_kind == MeasureKind.state) _state.text = saved.replaceFirst(RegExp(r'^Done when ', caseSensitive: false), '').replaceAll(RegExp(r'\.$'), '');
    final p = RegExp(r'finish (\d+)%').firstMatch(saved);
    if (p != null) _percent = int.parse(p.group(1)!);
    final m = RegExp(r'spend (\d+) minutes').firstMatch(saved);
    if (m != null) _minutes = int.parse(m.group(1)!);
    final c = RegExp(r'reach (\d+)(?: (.*?))?\.$').firstMatch(saved);
    if (c != null) {
      _count.text = c.group(1)!;
      if ((c.group(2) ?? '').isNotEmpty) _unit.text = c.group(2)!;
    }
    final raw = widget.thought['sub_steps'] as String?;
    var steps = <String>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is List) steps = d.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList();
      } catch (_) {}
    }
    if (steps.isEmpty) steps = IntentDetectionService.defaultSubSteps(_intent, _action.text);
    for (final s in steps) {
      _steps.add(TextEditingController(text: s));
    }
  }

  @override
  void dispose() {
    for (final c in [_action, _state, _unit, _count, _cue, _dueText, ..._steps]) {
      c.dispose();
    }
    super.dispose();
  }

  AppColors get c => widget.colors;

  String get _measure => _kind == null
      ? ''
      : composeMeasure(_kind!,
          count: int.tryParse(_count.text.trim()),
          unit: _unit.text,
          percent: _percent,
          state: _state.text,
          minutes: _minutes);

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final steps = _steps.map((e) => e.text.trim()).where((t) => t.isNotEmpty).take(3).toList();
    final target = _kind == MeasureKind.count ? int.tryParse(_count.text.trim()) : null;
    final unit = _kind == MeasureKind.count ? _unit.text.trim() : '';
    await widget.provider.updateActionPlan(
      _id,
      actionText: _action.text.trim(),
      measureText: _measure,
      deadlineAt: _due,
      clearDeadline: _due == null,
      triggerText: _cue.text.trim(),
      intentType: _intent,
      intentConfidence: _detected.confidence,
      subStepsJson: jsonEncode(steps),
      nextSubStepIndex: 0,
      goalTarget: target,
      clearGoalTarget: target == null,
      goalUnit: unit,
      clearGoalUnit: unit.isEmpty,
    );
    await DatabaseHelper.instance.updateThoughtRanking(
      _id,
      timeVal: _effort,
      whenVal: _due == null ? null : whenLabelFor(_due, DateTime.now()),
    );
    await widget.provider.setWhereVal(_id, _where);
    await widget.provider.loadThoughts();
  }

  Future<void> _saveAnd(Future<void> Function()? then) async {
    await _save();
    if (!mounted) return;
    final nav = Navigator.of(context);
    nav.pop();
    if (then != null) await then();
  }

  // ------------------------------------------------------------------- UI

  Widget _q(String number, String title, {String? help}) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$number  $title', style: appFont(color: c.text, fontSize: 15.5, fontWeight: FontWeight.w800)),
          if (help != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(help, style: appFont(color: c.mute, fontSize: 12.5, height: 1.35)),
            ),
        ]),
      );

  InputDecoration _dec(String hint, {String? label}) => InputDecoration(
        hintText: hint,
        labelText: label,
        hintStyle: appFont(color: c.mute),
        labelStyle: appFont(color: c.mute),
        filled: true,
        fillColor: c.bg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      );


  Widget _chips<T>(List<T> items, T? selected, String Function(T) label, void Function(T) onTap) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final i in items)
            ChoiceChip(
              label: Text(label(i)),
              selected: selected == i,
              onSelected: (_) => setState(() => onTap(i)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final hint = actionHint(_action.text);
    final isIdea = _intent == 'idea';
    final needsCue = _intent == 'habit' || _intent == 'goal' || _intent == 'reminder';
    final suggestions = _alreadyFiled ? const <String>[] : widget.suggestBuckets().take(3).toList();
    final measure = _measure;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        shrinkWrap: true,
        children: [
          Text('Make it doable', style: appFont(color: c.gold, fontWeight: FontWeight.w800, fontSize: 20)),
          const SizedBox(height: 4),
          Text('A few quick questions to turn this into something you can start. Skip any you are unsure about.',
              style: appFont(color: c.mute, fontSize: 13.5, height: 1.4)),

          _q('1.', 'What kind of thing is this?', help: intentHelp[_intent]),
          _chips<String>(const ['task', 'habit', 'goal', 'reminder', 'idea'], _intent, (s) => s[0].toUpperCase() + s.substring(1),
              (t) => _intent = t),

          if (!isIdea) ...[
            _q('2.', 'What is the very first thing you will do?',
                help: 'Be specific, like you are telling a friend exactly what to do.'),
            TextField(
              controller: _action,
              style: appFont(color: c.text),
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: _dec('e.g. Open Gmail and delete 50 old emails'),
            ),
            if (hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.lightbulb_outline, size: 15, color: c.gold),
                  const SizedBox(width: 6),
                  Expanded(child: Text(hint, style: appFont(color: c.gold, fontSize: 12.5, height: 1.35))),
                ]),
              ),

            _q('3.', 'How will you know it is done?',
                help: _kind == null ? 'Pick the one that fits best. This is the part most people skip, and it is what makes a goal real.' : measureKindHelp[_kind]),
            _chips<MeasureKind>(MeasureKind.values, _kind, (k) => measureKindLabels[k]!, (k) => _kind = k),
            if (_kind == MeasureKind.count) ...[
              const SizedBox(height: 8),
              Row(children: [
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _count,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    style: appFont(color: c.text),
                    decoration: _dec('50', label: 'How many'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    onChanged: (_) => setState(() {}),
                    style: appFont(color: c.text),
                    decoration: _dec('old emails deleted', label: 'Of what'),
                  ),
                ),
              ]),
            ],
            if (_kind == MeasureKind.percent) ...[
              Slider(
                value: _percent.toDouble(),
                min: 10,
                max: 100,
                divisions: 9,
                label: '$_percent%',
                onChanged: (v) => setState(() => _percent = v.round()),
              ),
              Text('$_percent% of it', style: appFont(color: c.text, fontWeight: FontWeight.w700)),
            ],
            if (_kind == MeasureKind.state) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _state,
                onChanged: (_) => setState(() {}),
                style: appFont(color: c.text),
                decoration: _dec('e.g. my Gmail is not full and I can receive mail'),
              ),
            ],
            if (_kind == MeasureKind.time) ...[
              const SizedBox(height: 8),
              _chips<int>(const [10, 15, 25, 45, 60], _minutes, (m) => '$m min', (m) => _minutes = m),
            ],
            if (_kind == null || _kind == MeasureKind.state) ...[
              const SizedBox(height: 8),
              Text('Examples (tap to use):', style: appFont(color: c.mute, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in measureExamples(_intent, _action.text))
                  ActionChip(
                    label: Text(e, style: appFont(color: c.text, fontSize: 12.5)),
                    onPressed: () => setState(() {
                      _kind = MeasureKind.state;
                      _state.text = e;
                    }),
                  ),
              ]),
            ],
            if (measure.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: c.goldBg, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Icon(Icons.flag_outlined, size: 16, color: c.gold),
                  const SizedBox(width: 8),
                  Expanded(child: Text(measure, style: appFont(color: c.gold, fontWeight: FontWeight.w700, fontSize: 13.5))),
                ]),
              ),

            _q('4.', 'By when?', help: 'A date makes it real. You can add a time of day too.'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ActionChip(label: const Text('Today'), onPressed: () => setState(() => _due = _at(0))),
              ActionChip(label: const Text('Tomorrow'), onPressed: () => setState(() => _due = _at(1))),
              for (final d in _nextWeekdayChips())
                ActionChip(label: Text(d.$1), onPressed: () => setState(() => _due = d.$2)),
              ActionChip(label: const Text('Next week'), onPressed: () => setState(() => _due = _at(7))),
              ActionChip(label: const Text('No date'), onPressed: () => setState(() { _due = null; _dueText.clear(); })),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _dueText,
              style: appFont(color: c.text),
              decoration: _dec('Type a date (e.g. next tuesday, tomorrow, in 3 days)').copyWith(
                suffixIcon: IconButton(
                  tooltip: 'Apply date',
                  icon: const Icon(Icons.check_circle_outline),
                  onPressed: _applyDueText,
                ),
              ),
              onSubmitted: (_) => _applyDueText(),
            ),
            Row(children: [
              Expanded(
                child: Text(
                  _due == null ? 'No due date' : 'Due ${NaturalDateParser.labelFor(_due!, now: DateTime.now())}',
                  style: appFont(color: c.mute),
                ),
              ),
              TextButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final p = await showDatePicker(
                      context: context,
                      initialDate: _due ?? now,
                      firstDate: now.subtract(const Duration(days: 1)),
                      lastDate: now.add(const Duration(days: 365 * 3)));
                  if (p != null) setState(() => _due = DateTime(p.year, p.month, p.day, _due?.hour ?? 9, _due?.minute ?? 0));
                },
                child: const Text('Pick date'),
              ),
              if (_due != null)
                TextButton(
                  onPressed: () async {
                    final t = await showTimePicker(
                        context: context, initialTime: TimeOfDay(hour: _due!.hour, minute: _due!.minute));
                    if (t != null) setState(() => _due = DateTime(_due!.year, _due!.month, _due!.day, t.hour, t.minute));
                  },
                  child: const Text('Pick time'),
                ),
            ]),
                        const SizedBox(height: 4),
            Text('How long will it take?', style: appFont(color: c.mute, fontSize: 12.5)),
            const SizedBox(height: 4),
            _chips<String>(Effort.times, _effort, Effort.timeLabel, (e) => _effort = e),
            const SizedBox(height: 10),
            Text('Where?', style: appFont(color: c.mute, fontSize: 12.5)),
            const SizedBox(height: 4),
            _chips<String>(const ['laptop', 'anywhere', 'out'], _where == 'unset' ? '' : _where, (w) => w == 'laptop' ? 'Laptop' : (w == 'out' ? 'Out' : 'Anywhere'), (w) => _where = w),
          ],

          if (needsCue) ...[
            _q('5.', 'What will remind you to do it?', help: 'Tie it to something you already do every day.'),
            TextField(controller: _cue, style: appFont(color: c.text), decoration: _dec('e.g. After breakfast')),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in cueSuggestions)
                ActionChip(label: Text(s, style: appFont(color: c.text, fontSize: 12.5)), onPressed: () => setState(() => _cue.text = s)),
            ]),
            const SizedBox(height: 8),
            Text('If-then plan (optional)', style: appFont(color: c.mute, fontSize: 12.5)),
            const SizedBox(height: 2),
            Text('Example: "If I sit at my desk after breakfast, then I open the doc."',
                style: appFont(color: c.mute, fontSize: 12)),
          ],

          if (!isIdea) ...[
            _q('${needsCue ? 6 : 5}.', 'Break it into small steps',
                help: 'Each step should take a few minutes. We started you off; change them freely.'),
            SmartQuestionsCard(
              text: '${widget.thought['content'] ?? ''} ${_action.text}',
              colors: c,
              currentSteps: _steps.map((e) => e.text).toList(),
              onToggle: (step, add) => setState(() {
                if (add) {
                  final empty = _steps.indexWhere((e) => e.text.trim().isEmpty);
                  if (empty >= 0) {
                    _steps[empty].text = step;
                  } else if (_steps.length < 3) {
                    _steps.add(TextEditingController(text: step));
                  }
                } else {
                  final at = _steps.indexWhere((e) => e.text.trim().toLowerCase() == step.trim().toLowerCase());
                  if (at >= 0) _steps.removeAt(at).dispose();
                }
              }),
            ),
            for (var i = 0; i < _steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Expanded(child: TextField(controller: _steps[i], style: appFont(color: c.text), decoration: _dec('Step ${i + 1}'))),
                  IconButton(
                    tooltip: 'Remove step',
                    onPressed: () => setState(() => _steps.removeAt(i).dispose()),
                    icon: Icon(Icons.close, color: c.mute),
                  ),
                ]),
              ),
            Row(children: [
              if (_steps.length < 3)
                TextButton.icon(
                  onPressed: () => setState(() => _steps.add(TextEditingController())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add next action'),
                ),
              TextButton.icon(
                onPressed: () => setState(() {
                  for (final s in _steps) {
                    s.dispose();
                  }
                  _steps
                    ..clear()
                    ..addAll(IntentDetectionService.defaultSubSteps(_intent, _action.text).take(3).map((t) => TextEditingController(text: t)));
                }),
                icon: const Icon(Icons.refresh),
                label: const Text('Suggest steps'),
              ),
            ]),
          ],

          if (!_alreadyFiled) ...[
            _q('${isIdea ? 2 : (needsCue ? 7 : 6)}.', 'Where should it live?',
                help: 'Filing it moves it out of your Unsorted list so it stops nagging you.'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final b in suggestions)
                ActionChip(
                  avatar: const Icon(Icons.folder_outlined, size: 16),
                  label: Text('File in $b'),
                  onPressed: _saving ? null : () => _saveAnd(() => widget.fileTo(b)),
                ),
              ActionChip(
                avatar: const Icon(Icons.search, size: 16),
                label: const Text('Choose another bucket'),
                onPressed: _saving ? null : () => _saveAnd(() async => widget.chooseBucket()),
              ),
            ]),
          ],

          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : () => _saveAnd(null),
              child: Text(_alreadyFiled ? 'Save' : 'Save and leave it unsorted for now'),
            ),
          ),
        ],
      ),
    );
  }

  DateTime _at(int daysAhead) {
    final n = DateTime.now().add(Duration(days: daysAhead));
    return DateTime(n.year, n.month, n.day, _due?.hour ?? 9, _due?.minute ?? 0);
  }

  List<(String, DateTime)> _nextWeekdayChips() {
    final now = DateTime.now();
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final out = <(String, DateTime)>[];
    for (var i = 1; i <= 7; i++) {
      final d = now.add(Duration(days: i));
      out.add((names[d.weekday - 1], DateTime(d.year, d.month, d.day, _due?.hour ?? 9, _due?.minute ?? 0)));
    }
    return out;
  }

  void _applyDueText() {
    final parsed = NaturalDateParser.parse(_dueText.text, now: DateTime.now(), defaultHour: _due?.hour ?? 9, defaultMinute: _due?.minute ?? 0);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't read that date. Try 'tomorrow' or 'next tue'.")));
      return;
    }
    setState(() => _due = parsed);
  }
}
