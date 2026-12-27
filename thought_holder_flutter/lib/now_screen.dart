import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'settings_service.dart';
import 'thought_provider.dart';
import 'utils/now_filter.dart';
import 'utils/task_completion.dart';
import 'utils/title_generator.dart';

class NowScreen extends StatefulWidget {
  const NowScreen({super.key});

  @override
  State<NowScreen> createState() => _NowScreenState();
}

class _NowScreenState extends State<NowScreen> {
  String _where = 'all';
  int? _maxMinutes;

  bool _isDone(Map<String, dynamic> t) =>
      (t['done'] as int? ?? 0) == 1 || (t['status'] as String?) == 'completed';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);

    final candidates = provider.thoughts.where((t) {
      final b = t['bucket'];
      final filed = b != null && b.toString().trim().isNotEmpty;
      final trashed = (t['trashed'] as int? ?? 0) == 1;
      return filed && !trashed && !_isDone(t);
    }).map((e) => Map<String, dynamic>.from(e)).toList();

    final items = NowFilter.apply(candidates, where: _where, maxMinutes: _maxMinutes);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        title: Text('Now', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
        iconTheme: IconThemeData(color: colors.text),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Pick a place and a time. One small thing.',
              style: appFont(color: colors.mute, fontSize: 14)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in const [('all', 'All'), ('anywhere', 'Anywhere'), ('out', 'Out')])
              ChoiceChip(
                label: Text(e.$2),
                selected: _where == e.$1,
                onSelected: (_) => setState(() => _where = e.$1),
                selectedColor: colors.gold,
                labelStyle: TextStyle(color: _where == e.$1 ? Colors.black : colors.text),
                backgroundColor: colors.card,
                side: BorderSide(color: _where == e.$1 ? colors.gold : colors.line),
              ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              label: const Text('Any time'),
              selected: _maxMinutes == null,
              onSelected: (_) => setState(() => _maxMinutes = null),
              selectedColor: colors.gold,
              labelStyle: TextStyle(color: _maxMinutes == null ? Colors.black : colors.text),
              backgroundColor: colors.card,
              side: BorderSide(color: _maxMinutes == null ? colors.gold : colors.line),
            ),
            for (final m in NowFilter.durations)
              ChoiceChip(
                label: Text('$m min'),
                selected: _maxMinutes == m,
                onSelected: (_) => setState(() => _maxMinutes = m),
                selectedColor: colors.gold,
                labelStyle: TextStyle(color: _maxMinutes == m ? Colors.black : colors.text),
                backgroundColor: colors.card,
                side: BorderSide(color: _maxMinutes == m ? colors.gold : colors.line),
              ),
          ]),
          const SizedBox(height: 16),
          if (items.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
              child: Text('Nothing fits this moment. Try Any time, or add a Where tag while sorting.',
                  style: appFont(color: colors.mute)),
            )
          else
            for (final t in items.take(20)) _NowTile(thought: t, colors: colors),
        ],
      ),
    );
  }
}

class _NowTile extends StatelessWidget {
  final Map<String, dynamic> thought;
  final AppColors colors;
  const _NowTile({required this.thought, required this.colors});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ThoughtProvider>();
    final name = TitleGenerator.getIdeaName(thought);
    final where = ((thought['where_val'] as String?) ?? 'unset').toLowerCase();
    final whereLabel = where == 'anywhere' ? 'Anywhere' : where == 'out' ? 'Out' : where == 'laptop' ? 'Laptop' : null;
    final mins = NowFilter.minutesFor(thought);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text([if (whereLabel != null) whereLabel, if (mins != null) '$mins min'].join(' · '),
              style: appFont(color: colors.mute, fontSize: 12.5)),
        ])),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () async {
            await completeMainTask(context, provider, thought, showUndo: false);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Done. Nice one.')));
            }
          },
          style: FilledButton.styleFrom(backgroundColor: colors.gold, foregroundColor: Colors.black),
          child: const Text('Done'),
        ),
      ]),
    );
  }
}
