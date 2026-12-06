import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/achievement_service.dart';
import '../services/daily_quests.dart';
import '../services/bucket_suggester.dart';
import '../widgets/bucket_chooser.dart';
import '../widgets/suggest_buckets_sheet.dart' show BucketClassifier;
import 'game_widgets.dart';
import '../thought_provider.dart';
import '../services/economy_config.dart';
import '../settings_service.dart';
import '../settings/create_bucket_sheet.dart';
import 'sort_game_service.dart';

class SortGameScreen extends StatefulWidget {
  const SortGameScreen({super.key});
  @override
  State<SortGameScreen> createState() => _SortGameScreenState();
}

class _SortGameScreenState extends State<SortGameScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  int _index = 0;
  bool _expanded = false;
  // cache so suggestions are not recomputed on every rebuild
  String? _sugForId;
  int _sugThoughtCount = -1;
  List<BucketSuggestion> _sug = const [];
  final List<String> _sortedIds = [];
  final Set<String> _trashedIds = {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final batch = await SortGameService.instance.pickBatch();
    await SortGameService.instance.markShown(batch.map((e)=>e['id'].toString()).toList());
    if (!mounted) return;
    setState(() { _items = batch; _index = 0; _expanded = false; _sortedIds.clear(); _trashedIds.clear(); _loading = false; });
  }

  Future<void> _finishIfDone() async {
    if (_index < _items.length) return;
    final settings = context.read<SettingsService>();
    int heartsEarned = 0;
    if (_sortedIds.isNotEmpty) {
      // Every 5 ideas sorted today earns a heart that every game can use.
      final before = settings.sortGameSortedToday();
      await settings.recordSortGameSorted(_sortedIds.length);
      final after = settings.sortGameSortedToday();
      final owed = (after ~/ EconomyConfig.sortedPerHeart) - (before ~/ EconomyConfig.sortedPerHeart);
      if (owed > 0) heartsEarned = await settings.addHearts(owed, cap: EconomyConfig.heartsCap);
      final n = _sortedIds.toSet().length;
      await AchievementService.instance.bump('sorted_total', n);
      await AchievementService.instance.bump(DailyQuests.sortedKey(), n);
      await AchievementService.instance.refresh();
    }
    final dailySorted = settings.sortGameSortedToday();
    final requiredDaily = EconomyConfig.sortBatchSize;
    final shouldAward = dailySorted >= requiredDaily && _sortedIds.isNotEmpty;
    final res = shouldAward
        ? await SortGameService.instance.completeBatch(sortedIds: _sortedIds, requiredCount: 1)
        : await SortGameService.instance.completeBatch(sortedIds: const [], requiredCount: 999);
    if (!mounted) return;
    final heartNote = heartsEarned > 0 ? ' +$heartsEarned heart${heartsEarned == 1 ? '' : 's'} for your games!' : '';
    final msg = shouldAward
        ? 'Sorted ${_sortedIds.length} this batch. Today: $dailySorted/$requiredDaily. +${res.awardedCoins} coins${res.capReached ? ' (daily cap reached)' : ''}. Balance: ${res.newBalance}.$heartNote'
        : 'Sorted ${_sortedIds.length} this batch. Today: $dailySorted/$requiredDaily. Sort $requiredDaily total today to earn coins.$heartNote You can leave and come back.';
    await showDialog(context: context, builder: (ctx)=>AlertDialog(
      title: Text(shouldAward ? 'Progress saved' : 'Batch paused'),
      content: Text(msg),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text('OK'))],
    ));
    _load();
  }

  void _next() { setState(() { _index++; _expanded = false; }); }

  List<String> _allBuckets(ThoughtProvider provider, SettingsService settings) => provider
      .getOrderedBuckets(settings.bucketOrder)
      .map((b) => b['name'].toString())
      .where((n) => n.toLowerCase() != 'raw')
      .toList();

  List<BucketSuggestion> _suggestionsFor(
      ThoughtProvider provider, SettingsService settings, Map<String, dynamic> thought, List<String> buckets) {
    final id = thought['id'].toString();
    final count = provider.thoughts.length;
    if (_sugForId == id && _sugThoughtCount == count) return _sug;
    final samples = BucketSuggester.samplesFrom(provider.thoughts);
    final guess = BucketClassifier.suggestBucket(thought, buckets);
    _sug = BucketSuggester.suggest(
      text: '${thought['title'] ?? ''} ${thought['content'] ?? ''}',
      buckets: buckets,
      samples: samples,
      recent: settings.recentBuckets,
      classifierGuess: guess.toLowerCase() == 'general' ? null : guess,
    );
    _sugForId = id;
    _sugThoughtCount = count;
    return _sug;
  }

  /// One tap on a suggestion: create the bucket first when the suggestion is new.
  Future<void> _pick(String name, List<String> existing) async {
    final provider = context.read<ThoughtProvider>();
    var target = name;
    if (!existing.any((b) => b.toLowerCase() == name.toLowerCase())) {
      target = await provider.addBucket(name);
      if (target.isEmpty) return;
    }
    await _assign(target);
  }

  Future<void> _changeBucket(String id, Map<String, dynamic> thought) async {
    final provider = context.read<ThoughtProvider>();
    final settings = context.read<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final buckets = _allBuckets(provider, settings);
    _sugForId = null; // thoughts changed since; recompute
    final suggestions = _suggestionsFor(provider, settings, thought, buckets);
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Move to a different bucket', style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('No pressure. You can change it again any time.', style: appFont(color: colors.mute, fontSize: 13)),
            BucketChooser(
              colors: colors,
              suggestions: suggestions,
              buckets: buckets,
              onPick: (name) => Navigator.pop(ctx, name),
              onCreateNew: () async {
                final name = await showCreateBucketSheet(ctx, provider, colors);
                if (name != null && ctx.mounted) Navigator.pop(ctx, name);
              },
            ),
          ]),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    var target = picked;
    if (!buckets.any((b) => b.toLowerCase() == picked.toLowerCase())) {
      target = await provider.addBucket(picked);
      if (target.isEmpty) return;
    }
    await provider.fileThought(id, target);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Moved to $target')));
  }

  Future<void> _assign(String bucket) async {
    if (_index >= _items.length) return;
    final t = _items[_index];
    final id = t['id'].toString();
    await context.read<ThoughtProvider>().fileThought(id, bucket);
    if (!_sortedIds.contains(id)) _sortedIds.add(id); // re-filing after Previous must not count twice
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Filed to $bucket'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Change', onPressed: () => _changeBucket(id, t)),
      ));
    _next();
    await _finishIfDone();
  }

  Future<void> _trash() async {
    if (_index >= _items.length) return;
    final t = _items[_index];
    final id = t['id'].toString();
    await context.read<ThoughtProvider>().moveToTrash(id);
    _trashedIds.add(id);
    if (!mounted) return;
    _next();
    await _finishIfDone();
  }

  /// Goes back one idea so a skipped or mis-filed one can be handled again.
  /// Trashed ideas are gone, so Previous steps over them.
  void _previous() {
    var i = _index - 1;
    while (i >= 0 && _trashedIds.contains(_items[i]['id'].toString())) {
      i--;
    }
    if (i < 0) return;
    setState(() { _index = i; _expanded = false; });
  }

  bool get _canGoBack {
    for (var i = _index - 1; i >= 0; i--) {
      if (!_trashedIds.contains(_items[i]['id'].toString())) return true;
    }
    return false;
  }

  Future<void> _skip() async {
    if (_index >= _items.length) return;
    final t = _items[_index];
    final id = t['id'].toString();
    await SortGameService.instance.clearShown([id]); // allow it to reappear later; not counted as sorted
    if (!mounted) return;
    _next();
    await _finishIfDone();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final allBuckets = _allBuckets(provider, settings);

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_items.isEmpty) {
      body = _emptyState(colors, Icons.inbox_outlined, 'All caught up',
          'No unsorted thoughts are ready right now. Add a thought today for coins and half a heart, or finish tasks in Task Sprint to earn hearts.',
          action: FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Refresh')));
    } else if (_index >= _items.length) {
      body = _emptyState(colors, Icons.check_circle_outline, 'Batch done', 'Nice sorting.');
    } else {
      body = SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                _progressCard(colors, settings),
                const SizedBox(height: 14),
                _thoughtCard(colors),
                BucketChooser(
                  key: ValueKey(_items[_index]['id']), // fresh state for every thought
                  colors: colors,
                  suggestions: _suggestionsFor(provider, settings, _items[_index], allBuckets),
                  buckets: allBuckets,
                  onPick: (name) => _pick(name, allBuckets),
                  onCreateNew: () async {
                    final name = await showCreateBucketSheet(context, provider, colors);
                    if (name != null && mounted) await _assign(name);
                  },
                ),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _action(colors, Icons.arrow_back, 'Previous', _canGoBack ? colors.gold : colors.mute.withValues(alpha: .45), _canGoBack ? _previous : null)),
                  const SizedBox(width: 10),
                  Expanded(child: _action(colors, Icons.skip_next, 'Skip', colors.mute, _skip)),
                  const SizedBox(width: 10),
                  Expanded(child: _action(colors, Icons.delete_outline, 'Trash', colors.bad, _trash)),
                ]),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(backgroundColor: colors.bg, elevation: 0, title: const Text('Sort Game')),
      body: body,
    );
  }

  Widget _emptyState(AppColors colors, IconData icon, String title, String text, {Widget? action}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 64, color: colors.mute),
          const SizedBox(height: 14),
          Text(title, style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 14)),
          if (action != null) ...[const SizedBox(height: 18), action],
        ]),
      ),
    );
  }

  Widget _progressCard(AppColors colors, SettingsService settings) {
    final today = settings.sortGameSortedToday();
    final need = EconomyConfig.sortBatchSize;
    return GameCard(
      colors: colors,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('Thought ${_index + 1} of ${_items.length}',
                style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          Icon(Icons.monetization_on, size: 16, color: colors.gold),
          const SizedBox(width: 4),
          Text('+${EconomyConfig.sortBatchReward} at $need', style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 12),
        SegmentedProgress(total: _items.length, done: _index, colors: colors),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: ThinBar(value: need == 0 ? 0 : today / need, color: colors.ok, colors: colors, height: 5)),
          const SizedBox(width: 10),
          Text('$today/$need today', style: appFont(color: colors.mute, fontSize: 12)),
        ]),
      ]),
    );
  }

  Widget _thoughtCard(AppColors colors) {
    final text = (_items[_index]['content'] ?? '').toString();
    final long = text.length > 160;
    return GameCard(
      colors: colors,
      accent: colors.gold,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.format_quote, color: colors.gold.withValues(alpha: .6), size: 26),
        const SizedBox(height: 4),
        Text(
          text,
          maxLines: _expanded ? null : 5,
          overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w600, height: 1.4),
        ),
        if (long)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Show less' : 'Read more', style: appFont(color: colors.gold, fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }

  Widget _action(AppColors colors, IconData icon, String label, Color color, VoidCallback? onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: color),
      label: Text(label, style: appFont(color: color, fontSize: 13, fontWeight: FontWeight.w700, height: 1.1)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 13),
        side: BorderSide(color: color.withValues(alpha: .5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
