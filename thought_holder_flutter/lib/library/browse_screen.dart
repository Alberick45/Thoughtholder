import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../idea_detail_screen.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/effort.dart';
import '../utils/now_filter.dart';
import 'browse_rules.dart';
import 'inbox_screen.dart' show whereLabels;
import 'kinds.dart';
import 'thought_tags.dart';

/// Every sorted idea in one list, narrowed with filters.
class BrowseScreen extends StatefulWidget {
  final LibraryStatus initialStatus;
  const BrowseScreen({super.key, this.initialStatus = LibraryStatus.todo});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  String? _kind;
  String? _where;
  String? _tag;
  late LibraryStatus _status = widget.initialStatus;
  String _query = '';

  void _say(ScaffoldMessengerState messenger, String message, Future<void> Function() undo) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: SnackBarAction(label: 'Undo', onPressed: () => undo())));
  }

  /// Ticking asks first. Unticking (under Finished) just puts the idea back.
  Future<void> _toggleDone(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final id = t['id'] as String;
    if (isThoughtDone(t)) {
      await provider.markDone(id, false);
      return;
    }
    final title = (t['title'] ?? t['content'] ?? '').toString();
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Mark as done?'),
        content: Text([
          title,
          if (provider.isPinned(t)) 'It will also come off the Board.',
          'You can find it later under Show: Finished.',
        ].join('\n\n'), maxLines: 8, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Done')),
        ],
      ),
    );
    if (yes == true) await provider.markDone(id, true);
  }

  Future<void> _backToInbox(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = t['id'] as String;
    final bucket = bucketOf(t);
    await provider.unfileThought(id);
    _say(messenger, 'Moved to Inbox.', () => provider.fileThought(id, bucket));
  }

  Future<void> _trash(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = t['id'] as String;
    await provider.moveToTrash(id);
    _say(messenger, 'Moved to Trash.', () => provider.restoreFromTrash(id));
  }

  Future<void> _editTags(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final chosen = tagsOf(t['tags']);
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: StatefulBuilder(
          builder: (_, setSheet) => Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final tag in userTags.entries)
                FilterChip(
                  key: Key('edit_tag_${tag.key}'),
                  label: Text(tag.value),
                  selected: chosen.contains(tag.key),
                  onSelected: (on) => setSheet(() => on ? chosen.add(tag.key) : chosen.remove(tag.key)),
                ),
            ]),
          ),
        ),
      ),
    );
    // Saved when the sheet closes.
    final next = withTags(t['tags'], chosen);
    if (next != (t['tags'] ?? '').toString()) await provider.setTags(t['id'] as String, next);
  }

  Future<void> _move(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = t['id'] as String;
    final from = bucketOf(t);
    final kind = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in LibraryKinds.all)
              ActionChip(key: Key('move_kind_$k'), label: Text(LibraryKinds.singular(k)), onPressed: () => Navigator.pop(sheet, k)),
          ]),
        ),
      ),
    );
    if (kind == null) return;
    final to = await LibraryKinds.ensureUnfiledBucket(provider, kind);
    await provider.fileThought(id, to);
    _say(messenger, 'Moved to ${LibraryKinds.singular(kind)}.', () => from.isEmpty ? provider.unfileThought(id) : provider.fileThought(id, from));
  }

  /// One labelled group of filter chips. With room they wrap onto more lines;
  /// on a phone they stay on one line that scrolls sideways.
  Widget _chips<T>(String label, List<(T, String)> options, T selected, ValueChanged<T> onPick, AppColors colors, bool wrap) {
    final chips = [
      for (final (value, text) in options)
        ChoiceChip(
          key: Key('browse_${label}_$text'),
          label: Text(text),
          selected: selected == value,
          onSelected: (_) => onPick(value),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(width: 52, child: Text(label, style: appFont(color: colors.mute, fontSize: 12))),
        Expanded(
          child: wrap
              ? Wrap(spacing: 8, runSpacing: 6, children: chips)
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [for (final c in chips) Padding(padding: const EdgeInsets.only(right: 8), child: c)]),
                ),
        ),
      ]),
    );
  }

  Widget _filters(AppColors colors, bool wrap) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _chips<String?>('Kind', [(null, 'All'), for (final k in LibraryKinds.all) (k, LibraryKinds.singular(k))], _kind,
          (v) => setState(() => _kind = v),
          colors, wrap),
      _chips<String?>('Where', [(null, 'Any'), for (final w in whereLabels.entries) (w.key, w.value)], _where,
          (v) => setState(() => _where = v), colors, wrap),
      _chips<String?>('Tag', [(null, 'Any'), for (final t in userTags.entries) (t.key, t.value)], _tag,
          (v) => setState(() => _tag = v), colors, wrap),
      _chips<LibraryStatus>('Show', const [(LibraryStatus.todo, 'To do'), (LibraryStatus.done, 'Finished')], _status,
          (v) => setState(() => _status = v), colors, wrap),
    ]);
  }

  Widget _row(Map<String, dynamic> t, Map<String, String> kinds, AppColors colors) {
    final title = (t['title'] ?? '').toString().trim();
    final minutes = NowFilter.minutesFor(t);
    final details = [
      LibraryKinds.singular(kindOfThought(t, kinds)),
      // Only a project's name matters; other old bucket names stay out of sight.
      if (kindOfThought(t, kinds) == LibraryKinds.project && bucketOf(t).isNotEmpty) bucketOf(t),
      if (whereLabels[t['where_val']] != null) whereLabels[t['where_val']]!,
      minutes == null ? "Time: don't know" : Effort.timeLabel(t['time_val']),
      if (Effort.energyOf(t['tags']) != null) '${Effort.energies[Effort.energyOf(t['tags'])]} energy',
      for (final tag in tagsOf(t['tags'])) userTags[tag]!,
    ].join(' · ');
    return ListTile(
      key: Key('browse_row_${t['id']}'),
      leading: Checkbox(value: isThoughtDone(t), onChanged: (_) => _toggleDone(t)),
      title: Text(title.isNotEmpty ? title : (t['content'] ?? '').toString(),
          maxLines: 2, overflow: TextOverflow.ellipsis, style: appFont(color: colors.text, fontSize: 15)),
      subtitle: Text(details, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: colors.mute, fontSize: 12)),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => IdeaDetailScreen(thought: t))),
      trailing: PopupMenuButton<Future<void> Function(Map<String, dynamic>)>(
        tooltip: 'More',
        onSelected: (action) => action(t),
        itemBuilder: (_) => [
          PopupMenuItem(value: _move, child: const Text('Move...')),
          PopupMenuItem(value: _editTags, child: const Text('Tags...')),
          if (bucketOf(t).isNotEmpty) PopupMenuItem(value: _backToInbox, child: const Text('Back to Inbox')),
          PopupMenuItem(value: _trash, child: const Text('Move to Trash', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final kinds = kindsByBucket(provider.buckets);
    final items = browseThoughts(provider.thoughts, kinds,
        BrowseFilter(kind: _kind, where: _where, tag: _tag, status: _status, query: _query));

    final search = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: TextField(
        key: const Key('browse_search'),
        onChanged: (v) => setState(() => _query = v),
        decoration: const InputDecoration(hintText: 'Search', prefixIcon: Icon(Icons.search), isDense: true),
      ),
    );
    final list = items.isEmpty
        ? Center(child: Text('Nothing here yet.', style: appFont(color: colors.mute)))
        : ListView.builder(itemCount: items.length, itemBuilder: (_, i) => _row(items[i], kinds, colors));

    return LayoutBuilder(builder: (context, box) {
      return Column(children: [
        search,
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _filters(colors, box.maxWidth >= 600)),
        const Divider(height: 12),
        Expanded(child: list),
      ]);
    });
  }
}
