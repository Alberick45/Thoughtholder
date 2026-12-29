import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/effort.dart';
import '../widgets/effort_picker.dart';
import 'thought_tags.dart';

const whereLabels = {'laptop': 'Laptop', 'anywhere': 'Anywhere', 'out': 'Out'};

/// What has been chosen for an idea, in words. Unchosen values are left out.
List<String> detailValues(Map<String, dynamic> t, {String? where}) {
  final energy = Effort.energyOf(t['tags']);
  return [
    if (whereLabels[where ?? t['where_val']] != null) whereLabels[where ?? t['where_val']]!,
    if (Effort.minutes(t['time_val']) != null) Effort.timeLabel(t['time_val']),
    if (energy != null) '${Effort.energies[energy]} energy',
    for (final tag in tagsOf(t['tags'])) userTags[tag]!,
  ];
}

/// Tags, Where, How long and Energy for one idea. Every tap saves at once.
class DetailsPanel extends StatefulWidget {
  final String thoughtId;
  final VoidCallback onDone;
  final VoidCallback? onOpenFull;

  /// Set by the Inbox, where a suggested Where shows before it is saved.
  final ValueNotifier<String>? whereDraft;

  const DetailsPanel({super.key, required this.thoughtId, required this.onDone, this.onOpenFull, this.whereDraft});

  @override
  State<DetailsPanel> createState() => _DetailsPanelState();
}

class _DetailsPanelState extends State<DetailsPanel> {
  /// The tags field as last tapped, so quick taps never work from a stale value.
  String? _tags;

  @override
  void didUpdateWidget(DetailsPanel old) {
    super.didUpdateWidget(old);
    if (old.thoughtId != widget.thoughtId) _tags = null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final id = widget.thoughtId;
    final found = provider.thoughts.where((t) => t['id'] == id);
    if (found.isEmpty) return const SizedBox.shrink();
    final thought = found.first;
    final raw = _tags ?? (thought['tags'] ?? '').toString();
    final draft = widget.whereDraft;
    final where = draft?.value ?? (thought['where_val'] ?? 'unset').toString();
    final label = appFont(color: colors.mute, fontSize: 13);

    // Read at tap time, not at build time, or a quick second tap drops the first.
    String current() => _tags ?? raw;
    void saveTags(String next) {
      setState(() => _tags = next);
      provider.setTags(id, next);
    }

    void saveWhere(String next) {
      setState(() => draft?.value = next);
      provider.setWhereVal(id, next);
    }

    Widget group(String title, List<Widget> chips) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: label),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: chips),
          const SizedBox(height: 14),
        ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Details', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text((thought['content'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: label),
      const SizedBox(height: 14),
      group('Tags', [
        for (final tag in userTags.entries)
          FilterChip(
            key: Key('detail_tag_${tag.key}'),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            label: Text(tag.value),
            selected: tagsOf(raw).contains(tag.key),
            onSelected: (on) {
              final next = tagsOf(current());
              on ? next.add(tag.key) : next.remove(tag.key);
              saveTags(withTags(current(), next));
            },
          ),
      ]),
      group('Where', [
        for (final w in whereLabels.entries)
          ChoiceChip(
            key: Key('detail_where_${w.key}'),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            label: Text(w.value),
            selected: where == w.key,
            onSelected: (on) => saveWhere(on ? w.key : 'unset'),
          ),
      ]),
      EffortPicker(
        timeVal: thought['time_val'],
        energy: Effort.energyOf(raw),
        alignment: WrapAlignment.start,
        labelStyle: label,
        onTime: (t) => provider.setEffort(id, t),
        onEnergy: (e) => saveTags(Effort.withEnergy(current(), e)),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton(key: const Key('detail_done'), onPressed: widget.onDone, child: const Text('Done')),
        TextButton(
          key: const Key('detail_clear'),
          onPressed: () {
            saveWhere('unset');
            saveTags(Effort.withEnergy(withTags(current(), {}), null));
            provider.setEffort(id, Effort.unknown);
          },
          child: const Text('Clear'),
        ),
        if (widget.onOpenFull != null)
          TextButton(onPressed: widget.onOpenFull, child: const Text('Open full page')),
      ]),
    ]);
  }
}
