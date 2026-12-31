import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/bucket_kind.dart';
import 'kinds.dart';

class TidyBucketsScreen extends StatefulWidget {
  const TidyBucketsScreen({super.key});

  @override
  State<TidyBucketsScreen> createState() => _TidyBucketsScreenState();
}

class _TidyBucketsScreenState extends State<TidyBucketsScreen> {
  /// Kinds as they were when the screen opened, for Undo.
  final Map<String, String> _original = {};

  /// Buckets the user chose a kind for here; "the rest" leaves these alone.
  final Set<String> _chosen = {};

  /// System buckets and the automatic "Unfiled ..." ones are not for tidying.
  static List<Map<String, dynamic>> _tidyable(List<Map<String, dynamic>> buckets) {
    final unfiled = {for (final k in LibraryKinds.all) LibraryKinds.defaultBucketName(k).toLowerCase()};
    return buckets.where((b) {
      final type = (b['type'] ?? '').toString().toLowerCase();
      final name = (b['name'] ?? '').toString().trim().toLowerCase();
      return name.isNotEmpty && type != 'raw' && type != 'main' && type != 'sides' && !unfiled.contains(name);
    }).toList();
  }

  static String _kindOf(Map<String, dynamic> b) => BucketKinds.normalize((b['kind'] ?? '').toString());

  @override
  void initState() {
    super.initState();
    for (final b in _tidyable(context.read<ThoughtProvider>().buckets)) {
      _original[(b['name'] ?? '').toString()] = _kindOf(b);
    }
  }

  Future<void> _setKind(String name, String kind) async {
    _chosen.add(name);
    await context.read<ThoughtProvider>().setBucketKind(name, kind);
  }

  Future<void> _resort(String name) async {
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ids = [for (final t in provider.getThoughtsForBucket(name)) t['id'] as String];
    final undo = await provider.returnToInbox(ids);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${ids.length} sent to Inbox.'),
        action: SnackBarAction(label: 'Undo', onPressed: () => undo()),
      ));
  }

  Future<void> _undo(AppColors colors) async {
    final provider = context.read<ThoughtProvider>();
    final current = {for (final b in _tidyable(provider.buckets)) (b['name'] ?? '').toString(): _kindOf(b)};
    for (final e in _original.entries) {
      if (current[e.key] != null && current[e.key] != e.value) await provider.setBucketKind(e.key, e.value);
    }
    _chosen.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Undid bucket changes.')));
  }

  Future<void> _setRestEveryday() async {
    final provider = context.read<ThoughtProvider>();
    final losing = [
      for (final b in _tidyable(provider.buckets))
        if (!_chosen.contains((b['name'] ?? '').toString()) && _kindOf(b) != LibraryKinds.everyday)
          (b['name'] ?? '').toString(),
    ];
    if (losing.isEmpty) return;
    // This drops labels such as Project, so say which ones first.
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(losing.length == 1 ? 'Change 1 bucket to Everyday?' : 'Change ${losing.length} buckets to Everyday?'),
        content: Text('${losing.join(', ')} will lose ${losing.length == 1 ? 'its' : 'their'} current kind. '
            'Goals stop suggesting steps from anything that was a project.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep them')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Change')),
        ],
      ),
    );
    if (yes != true) return;
    for (final name in losing) {
      await provider.setBucketKind(name, LibraryKinds.everyday);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final buckets = _tidyable(provider.buckets);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        title: Text('Re-sort old buckets', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
        actions: [
          TextButton(onPressed: () => _undo(colors), child: Text('Undo', style: appFont(color: colors.gold, fontWeight: FontWeight.w700))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Give each bucket a kind. ${buckets.length} buckets. This only changes labels; no ideas are deleted.',
              style: appFont(color: colors.mute, fontSize: 13, height: 1.4)),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _setRestEveryday,
            child: Text('Set the rest to Everyday', style: appFont(color: colors.text, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          for (final b in buckets) ...[
            _bucketRow(context, colors, (b['name'] ?? '').toString(), _kindOf(b)),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _bucketRow(BuildContext context, AppColors colors, String name, String kind) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in LibraryKinds.all)
            ChoiceChip(
              label: Text(LibraryKinds.singular(k)),
              selected: kind == k,
              onSelected: (_) async {
                await _setKind(name, k);
              },
            ),
        ]),
        if (context.read<ThoughtProvider>().getIdeaCountForBucket(name) > 0)
          TextButton(
            onPressed: () => _resort(name),
            child: Text('Sort these ${context.read<ThoughtProvider>().getIdeaCountForBucket(name)} one by one'),
          ),
      ]),
    );
  }
}
