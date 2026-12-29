import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/effort.dart';
import '../utils/where_suggester.dart';
import '../widgets/effort_picker.dart';
import 'browse_rules.dart';
import 'kinds.dart';
import 'thought_tags.dart';

const whereLabels = {'laptop': 'Laptop', 'anywhere': 'Anywhere', 'out': 'Out'};

/// The unsorted ideas, one at a time: tap a kind and the next one appears.
/// Previous steps back through skips and filings.
/// Keys: 1-5 pick a kind, S skips, P or Left goes back.
class InboxScreen extends StatefulWidget {
  /// Only the visible screen may take keyboard focus.
  final bool active;
  final VoidCallback? onBrowse;
  const InboxScreen({super.key, this.active = true, this.onBrowse});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final FocusNode _focus = FocusNode(debugLabel: 'inbox');
  String? _shownId;
  String _where = 'unset';
  bool _busy = false;
  String? _moved; // what just happened, shown above the kind buttons

  /// The tags field as tapped, so a second tap never works from a stale value.
  final Map<String, String> _tagDraft = {};

  /// How to reverse each skip or filing made on this screen, newest last.
  final List<Future<void> Function()> _history = [];

  void _skip(String id) {
    final provider = context.read<ThoughtProvider>();
    _history.add(() async => provider.unskipThought(id));
    provider.skipThoughtForSession(id);
  }

  Future<void> _previous() async {
    if (_busy) return;
    if (_history.isEmpty) {
      context.read<ThoughtProvider>().unskipLast(); // skipped before this screen opened
      return;
    }
    _busy = true;
    try {
      _moved = null;
      await _history.removeLast()();
    } finally {
      _busy = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _takeFocus();
  }

  @override
  void didUpdateWidget(InboxScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _takeFocus();
    if (!widget.active && old.active) _focus.unfocus();
  }

  void _takeFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _file(Map<String, dynamic> thought, String kind) async {
    if (_busy) return;
    _busy = true;
    final provider = context.read<ThoughtProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = thought['id'] as String;
    final due = (thought['due_at'] as num?)?.toInt();
    final dueDate = due == null ? null : DateTime.fromMillisecondsSinceEpoch(due);
    final repeat = thought['recurrence'] as String?;
    final oldWhere = (thought['where_val'] ?? 'unset').toString();
    final where = _where;
    try {
      final bucket = await LibraryKinds.ensureUnfiledBucket(provider, kind);
      if (where != oldWhere) await provider.setWhereVal(id, where);
      await provider.fileThought(id, bucket);
      // Filing clears the due date; sorting must not lose it.
      if (dueDate != null) await provider.setDueDate(id, dueDate);
      Future<void> undo() async {
        await provider.unfileThought(id);
        if (dueDate != null) await provider.setDueDate(id, dueDate);
        if (repeat != null) await provider.setRecurrence(id, repeat);
        if (where != oldWhere) await provider.setWhereVal(id, oldWhere);
      }

      _history.add(undo);
      // A line on the screen, not a pop-up: a pop-up would cover Previous.
      _moved = 'Moved to Browse, under ${LibraryKinds.singular(kind)}.';
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not file that idea. Nothing was lost.')));
    } finally {
      _busy = false;
      if (mounted && widget.active) _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final waiting = provider.unsortedThoughts;
    final canGoBack = _history.isNotEmpty || provider.sessionSkippedCount > 0;

    if (waiting.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Inbox is clear.', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w700)),
          if (canGoBack) ...[
            const SizedBox(height: 12),
            TextButton(key: const Key('inbox_previous'), onPressed: _previous, child: const Text('Previous')),
          ],
          if (widget.onBrowse != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: widget.onBrowse, child: const Text('Browse ideas')),
          ],
        ]),
      );
    }

    final thought = waiting.first;
    final id = thought['id'] as String;
    final text = (thought['content'] ?? '').toString();
    if (id != _shownId) {
      _shownId = id;
      final saved = (thought['where_val'] ?? 'unset').toString();
      _where = saved != 'unset' ? saved : WhereSuggester.suggest(text);
    }
    String rawTags() => _tagDraft[id] ?? (thought['tags'] ?? '').toString();
    void saveTags(String raw) {
      setState(() => _tagDraft[id] = raw);
      provider.setTags(id, raw); // saved straight away
    }

    final tags = tagsOf(rawTags());
    final suggested = suggestKind(text: text, buckets: provider.buckets, thoughts: provider.thoughts);

    const digits = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5];
    const numpad = [LogicalKeyboardKey.numpad1, LogicalKeyboardKey.numpad2, LogicalKeyboardKey.numpad3, LogicalKeyboardKey.numpad4, LogicalKeyboardKey.numpad5];

    return CallbackShortcuts(
      bindings: {
        for (var i = 0; i < LibraryKinds.all.length; i++) ...{
          SingleActivator(digits[i], includeRepeats: false): () => _file(thought, LibraryKinds.all[i]),
          SingleActivator(numpad[i], includeRepeats: false): () => _file(thought, LibraryKinds.all[i]),
        },
        const SingleActivator(LogicalKeyboardKey.keyS, includeRepeats: false): () => _skip(id),
        const SingleActivator(LogicalKeyboardKey.keyP, includeRepeats: false): _previous,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, includeRepeats: false): _previous,
      },
      child: Focus(
        focusNode: _focus,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(children: [
              Expanded(
                child: ListView(
                  key: ValueKey(id), // each idea starts at the top
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text('${waiting.length} left', style: appFont(color: colors.mute, fontSize: 13)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.line)),
                      child: Text(text, style: appFont(color: colors.text, fontSize: 17, height: 1.4)),
                    ),
                    const SizedBox(height: 16),
                    Text('Add if you like: tags', textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 13)),
                    const SizedBox(height: 8),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                      for (final tag in userTags.entries)
                        FilterChip(
                          key: Key('inbox_tag_${tag.key}'),
                          label: Text(tag.value),
                          selected: tags.contains(tag.key),
                          onSelected: (on) {
                            final next = tagsOf(rawTags());
                            on ? next.add(tag.key) : next.remove(tag.key);
                            saveTags(withTags(rawTags(), next));
                          },
                        ),
                    ]),
                    const SizedBox(height: 14),
                    Text('and where you can do it', textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 13)),
                    const SizedBox(height: 8),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                      for (final w in whereLabels.entries)
                        ChoiceChip(
                          label: Text(w.value),
                          selected: _where == w.key,
                          onSelected: (on) {
                            setState(() => _where = on ? w.key : 'unset');
                            provider.setWhereVal(id, _where);
                          },
                        ),
                    ]),
                    const SizedBox(height: 14),
                    EffortPicker(
                      timeVal: thought['time_val'],
                      energy: Effort.energyOf(rawTags()),
                      labelStyle: appFont(color: colors.mute, fontSize: 13),
                      onTime: (t) => provider.setEffort(id, t),
                      onEnergy: (e) => saveTags(Effort.withEnergy(rawTags(), e)),
                    ),
                  ],
                ),
              ),
              // Always in view: this is the step that files the idea.
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: colors.line))),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (_moved != null) ...[
                    Text(_moved!, textAlign: TextAlign.center, style: appFont(color: colors.gold, fontSize: 13)),
                    const SizedBox(height: 4),
                  ],
                  Text('Tap one to move it to Browse', textAlign: TextAlign.center, style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                    for (final kind in LibraryKinds.all)
                      kind == suggested
                          ? FilledButton(
                              key: Key('inbox_kind_$kind'),
                              onPressed: () => _file(thought, kind),
                              child: Text(LibraryKinds.singular(kind)),
                            )
                          : OutlinedButton(
                              key: Key('inbox_kind_$kind'),
                              onPressed: () => _file(thought, kind),
                              child: Text(LibraryKinds.singular(kind)),
                            ),
                  ]),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    TextButton.icon(
                      key: const Key('inbox_previous'),
                      onPressed: canGoBack ? _previous : null,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Previous'),
                    ),
                    const SizedBox(width: 24),
                    TextButton.icon(
                      onPressed: () => _skip(id),
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Skip'),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
