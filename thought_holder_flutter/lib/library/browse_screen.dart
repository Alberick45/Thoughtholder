import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../idea_detail_screen.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/now_filter.dart';
import 'browse_rules.dart';
import 'inbox_screen.dart' show whereLabels;
import 'kinds.dart';

/// Every sorted idea in one list, narrowed with filters.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  String? _kind;
  String? _where;
  String? _bucket;
  LibraryStatus _status = LibraryStatus.todo;
  String _query = '';

  void _say(ScaffoldMessengerState messenger, String message, Future<void> Function() undo) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: SnackBarAction(label: 'Undo', onPressed: () => undo())));
  }

  Future<void> _toggleDone(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = t['id'] as String;
    final wasDone = isThoughtDone(t);
    final wasPinned = provider.isPinned(t);
    await provider.markDone(id, !wasDone);
    _say(messenger, wasDone ? 'Back on the list.' : 'Done.', () async {
      await provider.markDone(id, wasDone);
      if (wasPinned) await provider.pinToBoard(id);
    });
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

  Future<void> _move(Map<String, dynamic> t) async {
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = t['id'] as String;
    final from = bucketOf(t);
    final picked = await showModalBottomSheet<({String? kind, String? bucket})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MoveSheet(buckets: provider.buckets),
    );
    if (picked == null) return;
    final to = picked.bucket ?? await LibraryKinds.ensureUnfiledBucket(provider, picked.kind!);
    await provider.fileThought(id, to);
    _say(messenger, 'Moved to $to.', () => from.isEmpty ? provider.unfileThought(id) : provider.fileThought(id, from));
  }

  Widget _chips<T>(String label, List<(T, String)> options, T selected, ValueChanged<T> onPick, AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Text('$label  ', style: appFont(color: colors.mute, fontSize: 12)),
          for (final (value, text) in options)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                key: Key('browse_${label}_$text'),
                label: Text(text),
                selected: selected == value,
                onSelected: (_) => onPick(value),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _filters(ThoughtProvider provider, AppColors colors) {
    final names = [
      for (final b in provider.buckets)
        if (LibraryKinds.normalize(b['kind']?.toString()) == _kind) (b['name'] ?? '').toString(),
    ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _chips<String?>('Kind', [(null, 'All'), for (final k in LibraryKinds.all) (k, LibraryKinds.singular(k))], _kind,
          (v) => setState(() {
                _kind = v;
                _bucket = null;
              }),
          colors),
      _chips<String?>('Where', [(null, 'Any'), for (final w in whereLabels.entries) (w.key, w.value)], _where,
          (v) => setState(() => _where = v), colors),
      _chips<LibraryStatus>('Show', const [(LibraryStatus.todo, 'To do'), (LibraryStatus.done, 'Finished')], _status,
          (v) => setState(() => _status = v), colors),
      if (_kind != null && names.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: DropdownMenu<String>(
            key: ValueKey('browse_bucket_$_kind'),
            label: const Text('Bucket'),
            enableFilter: true,
            requestFocusOnTap: true,
            initialSelection: _bucket ?? '',
            menuHeight: 320,
            dropdownMenuEntries: [
              const DropdownMenuEntry(value: '', label: 'All buckets'),
              for (final n in names) DropdownMenuEntry(value: n, label: n),
            ],
            onSelected: (v) => setState(() => _bucket = (v == null || v.isEmpty) ? null : v),
          ),
        ),
    ]);
  }

  Widget _row(Map<String, dynamic> t, Map<String, String> kinds, AppColors colors) {
    final title = (t['title'] ?? '').toString().trim();
    final minutes = NowFilter.minutesFor(t);
    final details = [
      LibraryKinds.singular(kindOfThought(t, kinds)),
      if (bucketOf(t).isNotEmpty) bucketOf(t),
      if (whereLabels[t['where_val']] != null) whereLabels[t['where_val']]!,
      if (minutes != null) '$minutes min',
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
        BrowseFilter(kind: _kind, where: _where, bucket: _bucket, status: _status, query: _query));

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
      if (box.maxWidth >= 840) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 280, child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: _filters(provider, colors))),
          Expanded(child: Column(children: [search, Expanded(child: list)])),
        ]);
      }
      return Column(children: [
        search,
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _filters(provider, colors)),
        const Divider(height: 8),
        Expanded(child: list),
      ]);
    });
  }
}

/// Pick a kind (its "Unfiled" bucket) or one particular bucket.
class _MoveSheet extends StatefulWidget {
  final List<Map<String, dynamic>> buckets;
  const _MoveSheet({required this.buckets});

  @override
  State<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<_MoveSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = [
      for (final b in widget.buckets)
        if ((b['name'] ?? '').toString().toLowerCase().contains(_query.toLowerCase())) b,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .6,
        child: Column(children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in LibraryKinds.all)
              ActionChip(
                key: Key('move_kind_$k'),
                label: Text(LibraryKinds.singular(k)),
                onPressed: () => Navigator.pop(context, (kind: k, bucket: null)),
              ),
          ]),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(hintText: 'Or find a bucket', prefixIcon: Icon(Icons.search)),
          ),
          Expanded(
            child: ListView(children: [
              for (final b in matches)
                ListTile(
                  title: Text((b['name'] ?? '').toString()),
                  subtitle: Text(LibraryKinds.singular(b['kind']?.toString())),
                  onTap: () => Navigator.pop(context, (kind: null, bucket: (b['name'] ?? '').toString())),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
