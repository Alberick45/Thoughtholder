import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/title_generator.dart';
import '../utils/today_list.dart';

/// Ideas that could become today's Main tasks: not already Main, not done, not trashed.
/// Newest first; [query] filters by words in the title or text.
/// [onToday] hides what is already there; without it, everything on Main is hidden.
List<Map<String, dynamic>> pickableForMain(List<Map<String, dynamic>> thoughts, String query,
    {bool Function(Map<String, dynamic>)? onToday}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  bool isDone(Map<String, dynamic> t) =>
      (t['done'] as num?)?.toInt() == 1 || t['status'] == 'completed';
  final out = thoughts.where((t) {
    if ((t['trashed'] as num?)?.toInt() == 1 || t['status'] == 'vaulted_trash') return false;
    if (isDone(t)) return false;
    if (onToday != null ? onToday(t) : (t['bucket'] ?? '').toString().trim().toLowerCase() == 'main') return false;
    if (words.isEmpty) return true;
    final hay = '${t['title'] ?? ''} ${t['content'] ?? ''}'.toLowerCase();
    return words.every(hay.contains);
  }).toList();
  out.sort((a, b) => ((b['created_at'] as num?) ?? 0).compareTo((a['created_at'] as num?) ?? 0));
  return out;
}

/// "Pick from my ideas": choose existing ideas and make them today's Main tasks.
/// Returns how many were added (or null if closed).
Future<int?> showMainPicker(BuildContext context) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const MainPickerSheet(),
  );
}

class MainPickerSheet extends StatefulWidget {
  const MainPickerSheet({super.key});

  @override
  State<MainPickerSheet> createState() => _MainPickerSheetState();
}

class _MainPickerSheetState extends State<MainPickerSheet> {
  final _search = TextEditingController();
  final Set<String> _picked = {};
  String _query = '';
  String _filter = pickFilters.first;
  bool _saving = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_picked.isEmpty || _saving) return;
    setState(() => _saving = true);
    final provider = context.read<ThoughtProvider>();
    final settings = context.read<SettingsService>();
    final n = _picked.length;
    for (final t in provider.thoughts.where((t) => _picked.contains(t['id'])).toList()) {
      if (movesToMain(t)) await provider.fileThought(t['id'] as String, 'Main');
    }
    await settings.addToToday(_picked);
    if (mounted) Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final settings = context.read<SettingsService>();
    final marks = settings.todayMarks;
    final current = tasksInState(provider.thoughts, marks, TodayState.today, DateTime.now());
    final onToday = {for (final t in current) t['id']};
    final items = [
      for (final t in pickableForMain(provider.thoughts, _query, onToday: (t) => onToday.contains(t['id'])))
        if (_filter == pickFilters.first || matchesPickFilter(t, provider.buckets, _filter)) t,
    ];
    final alreadyMain = current.length;
    final total = alreadyMain + _picked.length;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      padding: EdgeInsets.only(bottom: bottomInset),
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
                child: Text("Pick today's Main tasks",
                    style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                icon: Icon(Icons.close, color: colors.mute),
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                total > 3
                    ? '$total picked. That is a lot for one day. Fewer is easier to finish.'
                    : 'Two or three is plenty. Tap the ones you want to do today.',
                style: appFont(color: total > 3 ? colors.gold : colors.mute, fontSize: 13, height: 1.3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              style: appFont(color: colors.text, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Search my ideas',
                hintStyle: appFont(color: colors.mute, fontSize: 15),
                prefixIcon: Icon(Icons.search, color: colors.mute),
                isDense: true,
                filled: true,
                fillColor: colors.bg,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.line)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.line)),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in pickFilters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
          Flexible(
            child: items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _query.isNotEmpty
                          ? 'Nothing matches "$_query".'
                          : _filter != pickFilters.first
                              ? 'Nothing under $_filter.'
                              : 'No other ideas to pick yet. Capture something first.',
                      textAlign: TextAlign.center,
                      style: appFont(color: colors.mute, fontSize: 14),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final t = items[i];
                      final id = t['id'] as String;
                      final on = _picked.contains(id);
                      final bucket = (t['bucket'] ?? '').toString();
                      return CheckboxListTile(
                        value: on,
                        onChanged: (v) => setState(() => v == true ? _picked.add(id) : _picked.remove(id)),
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: colors.gold,
                        dense: true,
                        title: Text(TitleGenerator.getIdeaName(t),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: Text(bucket.isEmpty ? 'Unsorted' : bucket,
                            style: appFont(color: colors.mute, fontSize: 12)),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: _picked.isEmpty || _saving ? null : _add,
                child: Text(
                  _picked.isEmpty ? 'Choose at least one' : 'Add ${_picked.length} to Main',
                  style: appFont(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
