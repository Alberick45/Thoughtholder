import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../idea_detail_screen.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import 'browse_rules.dart';
import 'details_panel.dart';
import 'kinds.dart';
import 'side_panel.dart';
import 'thought_tags.dart';

/// Every sorted idea in one list, narrowed with filters.
class BrowseScreen extends StatefulWidget {
  final LibraryStatus initialStatus;
  const BrowseScreen({super.key, this.initialStatus = LibraryStatus.todo});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  late final ValueNotifier<BrowseFilter> _filter = ValueNotifier(BrowseFilter(status: widget.initialStatus));
  bool _filtersOpen = false;
  String? _detailsId;

  @override
  void initState() {
    super.initState();
    _filter.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _openFull(Map<String, dynamic> t) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => IdeaDetailScreen(thought: t)));

  void _openDetails(Map<String, dynamic> t) {
    final id = t['id'] as String;
    if (isWideScreen(context)) {
      setState(() {
        _detailsId = id;
        _filtersOpen = false;
      });
      return;
    }
    final colors = AppColors.of(context.read<SettingsService>().theme);
    showPanelSheet(
      context,
      colors.card,
      (close) => DetailsPanel(
        thoughtId: id,
        onDone: close,
        onOpenFull: () {
          close();
          _openFull(t);
        },
      ),
    );
  }

  Widget _filtersPanel(VoidCallback close) => _FiltersPanel(filter: _filter, onClose: close);

  void _openFilters() {
    if (isWideScreen(context)) {
      setState(() {
        _filtersOpen = !_filtersOpen;
        _detailsId = null;
      });
      return;
    }
    showPanelSheet(context, AppColors.of(context.read<SettingsService>().theme).card, _filtersPanel);
  }

  void _say(ScaffoldMessengerState messenger, String message, Future<void> Function() undo) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: SnackBarAction(label: 'Undo', onPressed: () => undo())));
  }

  /// Ticking asks: finished or thrown away? Unticking (under Finished) just puts the idea back.
  Future<void> _toggleDone(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final id = t['id'] as String;
    if (isThoughtDone(t)) {
      await provider.markDone(id, false);
      return;
    }
    final title = (t['title'] ?? t['content'] ?? '').toString();
    final colors = AppColors.of(context.read<SettingsService>().theme);
    // Green for finished, red for thrown away, each with its own icon and word.
    Widget choice(BuildContext dialog, String key, String label, IconData icon, Color fill) => FilledButton.icon(
          key: Key(key),
          style: FilledButton.styleFrom(
            backgroundColor: fill,
            foregroundColor:
                ThemeData.estimateBrightnessForColor(fill) == Brightness.dark ? Colors.white : Colors.black,
            minimumSize: const Size(110, 44),
          ),
          onPressed: () => Navigator.pop(dialog, key),
          icon: Icon(icon, size: 18),
          label: Text(label),
        );
    final picked = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Done, or trash?'),
        content: Text([
          title,
          if (provider.isPinned(t)) 'Either way it comes off the Board.',
          'Done: you did it. It is kept under Show: Finished.',
          'Trash: you do not want it any more.',
        ].join('\n\n'), maxLines: 10, overflow: TextOverflow.ellipsis),
        actionsOverflowButtonSpacing: 8,
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          choice(dialog, 'browse_trash', 'Trash', Icons.delete_outline, colors.bad),
          choice(dialog, 'browse_done', 'Done', Icons.check, colors.ok),
        ],
      ),
    );
    if (picked == 'browse_done') await provider.markDone(id, true);
    if (picked == 'browse_trash' && mounted) await _trash(t);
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
    if (_detailsId == id) setState(() => _detailsId = null);
    await provider.moveToTrash(id);
    _say(messenger, 'Moved to Trash.', () => provider.restoreFromTrash(id));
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

  Widget _row(Map<String, dynamic> t, Map<String, String> kinds, AppColors colors) {
    final title = (t['title'] ?? '').toString().trim();
    final details = [
      LibraryKinds.singular(kindOfThought(t, kinds)),
      // Only a project's name matters; other old bucket names stay out of sight.
      if (kindOfThought(t, kinds) == LibraryKinds.project && bucketOf(t).isNotEmpty) bucketOf(t),
      ...detailValues(t),
    ].join(' · ');
    return ListTile(
      key: Key('browse_row_${t['id']}'),
      selected: _detailsId == t['id'],
      leading: Checkbox(value: isThoughtDone(t), onChanged: (_) => _toggleDone(t)),
      title: Text(title.isNotEmpty ? title : (t['content'] ?? '').toString(),
          style: appFont(color: colors.text, fontSize: 15)),
      subtitle: Text(details, style: appFont(color: colors.mute, fontSize: 12)),
      onTap: () => _openDetails(t),
      trailing: PopupMenuButton<Future<void> Function(Map<String, dynamic>)>(
        tooltip: 'More',
        onSelected: (action) => action(t),
        itemBuilder: (_) => [
          PopupMenuItem(value: (t) async => _openFull(t), child: const Text('Open')),
          PopupMenuItem(value: (t) async => _openDetails(t), child: const Text('Details...')),
          PopupMenuItem(value: _move, child: const Text('Move...')),
          if (bucketOf(t).isNotEmpty) PopupMenuItem(value: _backToInbox, child: const Text('Back to Inbox')),
          PopupMenuItem(value: _trash, child: const Text('Move to Trash', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
  }

  Widget _kindTab(String? kind, AppColors colors) {
    final selected = _filter.value.kind == kind;
    return Semantics(
      selected: selected,
      child: InkWell(
        key: Key('browse_kind_${kind ?? 'all'}'),
        onTap: () => _filter.value = _filter.value.copyWith(kind: () => kind),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(width: 3, color: selected ? colors.gold : Colors.transparent)),
          ),
          child: Text(kind == null ? 'All' : LibraryKinds.singular(kind),
              textAlign: TextAlign.center,
              style: appFont(color: selected ? colors.gold : colors.mute, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }

  Widget _activeChip(String id, String label, BrowseFilter Function() without) => InputChip(
        key: Key('active_$id'),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        label: Text(label),
        onPressed: () => _filter.value = without(),
        onDeleted: () => _filter.value = without(),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final kinds = kindsByBucket(provider.buckets);
    final f = _filter.value;
    final items = browseThoughts(provider.thoughts, kinds, f);
    final wide = isWideScreen(context);

    final top = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(children: [
        Expanded(
          child: TextField(
            key: const Key('browse_search'),
            onChanged: (v) => _filter.value = _filter.value.copyWith(query: v),
            decoration: const InputDecoration(hintText: 'Search', prefixIcon: Icon(Icons.search), isDense: true),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          key: const Key('browse_filters'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: _openFilters,
          child: Text(f.activeCount == 0 ? 'Filters' : 'Filters ${f.activeCount}'),
        ),
      ]),
    );

    final body = Column(children: [
      top,
      Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [_kindTab(null, colors), for (final k in LibraryKinds.all) _kindTab(k, colors)]),
        ),
      ),
      if (f.activeCount > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 8, children: [
              if (f.where != null) _activeChip('where', whereLabels[f.where]!, () => f.copyWith(where: () => null)),
              if (f.tag != null) _activeChip('tag', userTags[f.tag]!, () => f.copyWith(tag: () => null)),
              if (f.status == LibraryStatus.done)
                _activeChip('status', 'Finished', () => f.copyWith(status: LibraryStatus.todo)),
            ]),
          ),
        ),
      const Divider(height: 1),
      Expanded(
        child: items.isEmpty
            ? Center(child: Text('Nothing here yet.', style: appFont(color: colors.mute)))
            : ListView.builder(itemCount: items.length, itemBuilder: (_, i) => _row(items[i], kinds, colors)),
      ),
    ]);

    Widget? panel;
    if (wide && _filtersOpen) {
      panel = _filtersPanel(() => setState(() => _filtersOpen = false));
    } else if (wide && _detailsId != null) {
      final open = provider.thoughts.where((t) => t['id'] == _detailsId);
      if (open.isNotEmpty) {
        panel = DetailsPanel(
          thoughtId: _detailsId!,
          onDone: () => setState(() => _detailsId = null),
          onOpenFull: () => _openFull(open.first),
        );
      }
    }
    return PanelLayout(colors: colors, panel: panel, child: body);
  }
}

/// Where, Tags and Show. Changes apply straight away, so the count is live.
class _FiltersPanel extends StatelessWidget {
  final ValueNotifier<BrowseFilter> filter;
  final VoidCallback onClose;
  const _FiltersPanel({required this.filter, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    return ValueListenableBuilder<BrowseFilter>(
      valueListenable: filter,
      builder: (_, f, _) {
        final count = browseThoughts(provider.thoughts, kindsByBucket(provider.buckets), f).length;
        // The change is applied to the latest value, so quick taps all count.
        Widget chip(String key, String label, bool selected, BrowseFilter Function(BrowseFilter) change) => ChoiceChip(
              key: Key('filter_$key'),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Text(label),
              selected: selected,
              onSelected: (_) => filter.value = change(filter.value),
            );
        Widget group(String title, List<Widget> chips) =>
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: appFont(color: colors.mute, fontSize: 13)),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, children: chips),
              const SizedBox(height: 14),
            ]);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Filters', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          group('Where', [
            for (final w in whereLabels.entries)
              chip('where_${w.key}', w.value, f.where == w.key,
                  (now) => now.copyWith(where: () => now.where == w.key ? null : w.key)),
          ]),
          group('Tags', [
            for (final t in userTags.entries)
              chip('tag_${t.key}', t.value, f.tag == t.key,
                  (now) => now.copyWith(tag: () => now.tag == t.key ? null : t.key)),
          ]),
          group('Show', [
            chip('show_todo', 'To do', f.status == LibraryStatus.todo,
                (now) => now.copyWith(status: LibraryStatus.todo)),
            chip('show_done', 'Finished', f.status == LibraryStatus.done,
                (now) => now.copyWith(status: LibraryStatus.done)),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(
              key: const Key('filters_show'),
              onPressed: onClose,
              child: Text('Show $count ${count == 1 ? 'note' : 'notes'}'),
            ),
            TextButton(key: const Key('filters_clear'), onPressed: () => filter.value = f.cleared(), child: const Text('Clear')),
          ]),
        ]);
      },
    );
  }
}
