import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/plan_matcher.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/repeat_rule.dart';
import '../utils/snooze.dart';
import '../utils/title_generator.dart';
import '../utils/today_list.dart';
import 'main_picker_sheet.dart';

/// "Plan my day": write what you want to do today, see which of your ideas each line matches,
/// and put them on Main. Returns the ids now planned for today (or null if closed).
Future<List<String>?> showPlanMyDay(BuildContext context) async {
  final planned = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const PlanDaySheet(),
  );
  if (planned == null || planned.isEmpty || !context.mounted) return planned;
  await offerTidyUp(context, planned);
  return planned;
}

const String _newIdea = '__new';
const String _skip = '__skip';

class PlanDaySheet extends StatefulWidget {
  const PlanDaySheet({super.key});
  @override
  State<PlanDaySheet> createState() => _PlanDaySheetState();
}

class _PlanDaySheetState extends State<PlanDaySheet> {
  final _text = TextEditingController();
  List<PlanLine>? _lines;
  final Map<int, String> _choice = {}; // line index -> idea id, _newIdea or _skip
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _match() {
    final provider = context.read<ThoughtProvider>();
    final lines = matchPlan(splitPlanLines(_text.text), provider.thoughts);
    if (lines.isEmpty) return;
    setState(() {
      _lines = lines;
      _choice
        ..clear()
        ..addEntries([
          for (var i = 0; i < lines.length; i++) MapEntry(i, lines[i].best?.idea['id'] as String? ?? _newIdea),
        ]);
    });
  }

  bool _onMain(Map<String, dynamic> idea) => (idea['bucket'] ?? '').toString().trim().toLowerCase() == 'main';

  int get _count => _choice.values.where((c) => c != _skip).length;

  Future<void> _confirm() async {
    final lines = _lines;
    if (lines == null || _saving || _count == 0) return;
    setState(() => _saving = true);
    final provider = context.read<ThoughtProvider>();
    final settings = context.read<SettingsService>();
    final planned = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final c = _choice[i] ?? _skip;
      if (c == _skip) continue;
      if (c == _newIdea) {
        final t = await provider.addThought(lines[i].text, 'thought', tags: 'text-entry', bucket: 'Main');
        planned.add(t['id'] as String);
      } else {
        final idea = lines[i].matches.firstWhere((m) => m.idea['id'] == c).idea;
        if (movesToMain(idea)) await provider.fileThought(c, 'Main');
        planned.add(c);
      }
    }
    await settings.addToToday(planned);
    // The first line you wrote is where today starts.
    if (planned.isNotEmpty) unawaited(settings.setStartHereTask(planned.first));
    if (mounted) Navigator.pop(context, planned);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final lines = _lines;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.only(bottom: inset),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(color: colors.line, width: 2),
      ),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
            child: Row(children: [
              Expanded(
                child: Text('Plan my day',
                    style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                icon: Icon(Icons.close, color: colors.mute),
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          if (lines == null) ..._write(colors) else Flexible(child: _review(colors, lines)),
          if (lines != null) _footer(colors),
        ]),
      ),
    );
  }

  List<Widget> _write(AppColors colors) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () async {
                final added = await showMainPicker(context);
                if (added != null && added > 0 && mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.checklist, size: 20),
              label: Text('Choose from what I have', style: appFont(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Or write what you want to do today, one thing per line. '
              'I will look for the ideas you already have that match.',
              style: appFont(color: colors.mute, fontSize: 13, height: 1.35),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _text,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            style: appFont(color: colors.text, fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Ring mum about the visa\nGym\nFix the website footer',
              hintStyle: appFont(color: colors.mute, fontSize: 15),
              filled: true,
              fillColor: colors.bg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.line)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.line)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: splitPlanLines(_text.text).isEmpty ? null : _match,
              icon: const Icon(Icons.search, size: 20),
              label: Text('Match with my ideas', style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ];

  Widget _review(AppColors colors, List<PlanLine> lines) {
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      itemCount: lines.length,
      itemBuilder: (context, i) {
        final line = lines[i];
        final chosen = _choice[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
          decoration: BoxDecoration(
            color: colors.bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: chosen == _skip ? colors.line : colors.gold.withValues(alpha: 0.6)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line.text, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700, height: 1.3)),
            const SizedBox(height: 4),
            for (final m in line.matches) _option(colors, i, m.idea['id'] as String, TitleGenerator.getIdeaName(m.idea),
                tag: m.kind == MatchKind.same ? 'Same' : 'Related',
                sub: _onMain(m.idea) ? 'Already on Main' : ((m.idea['bucket'] ?? '').toString().isEmpty ? 'Unsorted' : '${m.idea['bucket']}')),
            _option(colors, i, _newIdea, line.matches.isEmpty ? 'No match. Save it as a new idea' : 'None of these. Save as a new idea'),
            _option(colors, i, _skip, 'Skip this line'),
          ]),
        );
      },
    );
  }

  Widget _option(AppColors colors, int line, String value, String label, {String? tag, String? sub}) {
    final on = _choice[line] == value;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _choice[line] = value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(on ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: on ? colors.gold : colors.mute),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(color: value == _skip ? colors.mute : colors.text, fontSize: 14, fontWeight: FontWeight.w600)),
              if (sub != null) Text(sub, style: appFont(color: colors.mute, fontSize: 12)),
            ]),
          ),
          if (tag != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(tag, style: appFont(color: tag == 'Same' ? colors.ok : colors.gold, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
        ]),
      ),
    );
  }

  Widget _footer(AppColors colors) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Row(children: [
          TextButton(onPressed: _saving ? null : () => setState(() => _lines = null), child: const Text('Back')),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _count == 0 || _saving ? null : _confirm,
                child: Text(_count == 0 ? 'Nothing chosen' : 'Put $_count on today',
                    style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ]),
      );
}

/// The other open Main tasks that are not part of today's plan and do not repeat.
/// Pure: [main] are the Main rows, [planned] the ids just chosen, [isSnoozed] tells which wait already.
List<Map<String, dynamic>> extrasOnMain(
    List<Map<String, dynamic>> main, Set<String> planned, bool Function(Object? id) isSnoozed) {
  bool done(Map<String, dynamic> t) => (t['done'] as num?)?.toInt() == 1 || t['status'] == 'completed';
  return [
    for (final t in main)
      if (!done(t) &&
          !planned.contains(t['id']) &&
          !isSnoozed(t['id']) &&
          repeatOf(t['recurrence'] as String?) == Repeat.none)
        t
  ];
}

/// After planning: "You also have N other tasks on Main. Move them to Later?" One tap, with Undo.
Future<void> offerTidyUp(BuildContext context, List<String> planned) async {
  final provider = context.read<ThoughtProvider>();
  final settings = context.read<SettingsService>();
  final extras = extrasOnMain(
      tasksInState(provider.thoughts, settings.todayMarks, TodayState.today, DateTime.now()),
      planned.toSet(),
      settings.isSnoozed);
  if (extras.isEmpty) return;
  final colors = AppColors.of(settings.theme);
  final until = restReturnTime(DateTime.now());
  final move = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.card,
      title: Text('Keep today clear?', style: appFont(color: colors.text, fontWeight: FontWeight.w800, fontSize: 18)),
      content: Text(
        'You also have ${extras.length} other ${extras.length == 1 ? 'task' : 'tasks'} on Main that '
        '${extras.length == 1 ? 'is' : 'are'} not in today\'s plan. Move ${extras.length == 1 ? 'it' : 'them'} to Later? '
        'Nothing is deleted. ${extras.length == 1 ? 'It comes' : 'They come'} back ${snoozeLabel(until, DateTime.now())}.',
        style: appFont(color: colors.mute, fontSize: 14, height: 1.4),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep them on Main')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Move to Later')),
      ],
    ),
  );
  if (move != true || !context.mounted) return;
  final ids = [for (final t in extras) t['id'].toString()];
  for (final id in ids) {
    unawaited(settings.snoozeTask(id, until));
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('${ids.length} moved to later.'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          for (final id in ids) {
            unawaited(settings.unsnoozeTask(id));
          }
        },
      ),
    ));
}
