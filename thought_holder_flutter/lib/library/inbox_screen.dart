import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/declutter.dart';
import '../utils/where_suggester.dart';
import '../widgets/declutter_card.dart';
import '../widgets/motion.dart';
import 'browse_rules.dart';
import 'details_panel.dart';
import 'kinds.dart';
import 'side_panel.dart';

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
  final ValueNotifier<String> _where = ValueNotifier('unset');
  bool _panelOpen = false;
  bool _busy = false;
  String? _moved; // what just happened, shown above the kind buttons

  /// How to reverse each skip or filing made on this screen, newest last.
  final List<Future<void> Function()> _history = [];

  void _skip(String id) {
    final provider = context.read<ThoughtProvider>();
    _moved = null; // its Undo must never reverse the skip instead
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
    _where.addListener(_redraw);
    _takeFocus();
  }

  @override
  void didUpdateWidget(InboxScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _takeFocus();
    if (!widget.active && old.active) _focus.unfocus();
  }

  void _redraw() {
    if (mounted && WidgetsBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) setState(() {});
  }

  void _takeFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _where.dispose();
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
    final where = _where.value;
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
      _moved = 'Note moved to ${LibraryKinds.singular(kind)}';
      _panelOpen = false;
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not file that idea. Nothing was lost.')));
    } finally {
      _busy = false;
      if (mounted && widget.active) _focus.requestFocus();
    }
  }

  Widget _movedLine(AppColors colors) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(child: Text(_moved!, style: appFont(color: colors.gold, fontSize: 13))),
        TextButton(key: const Key('inbox_undo'), onPressed: _previous, child: const Text('Undo')),
      ]);

  void _openDetails(String id, AppColors colors) {
    if (isWideScreen(context)) {
      setState(() => _panelOpen = true);
      return;
    }
    showPanelSheet(context, colors.card, (close) => DetailsPanel(thoughtId: id, whereDraft: _where, onDone: close))
        .whenComplete(() {
      if (!mounted) return;
      setState(() {});
      if (widget.active) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final waiting = provider.unsortedThoughts;
    final canGoBack = _history.isNotEmpty || provider.sessionSkippedCount > 0;
    final settings = context.watch<SettingsService>();
    final tidying = waiting.length > declutterLimit ||
        (settings.declutterStartedToday && settings.declutterSorted.isNotEmpty);
    Widget tidyCard() => DeclutterCard(
          colors: colors,
          sorted: settings.declutterSorted.length,
          left: waiting.length,
          still: reduceMotion(context, settings),
          celebrate: widget.active,
        );

    if (waiting.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Inbox is clear.', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w700)),
          if (tidying) Padding(padding: const EdgeInsets.all(16), child: tidyCard()),
          if (_moved != null) ...[const SizedBox(height: 8), _movedLine(colors)],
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
      _panelOpen = false;
      final saved = (thought['where_val'] ?? 'unset').toString();
      _where.value = saved != 'unset' ? saved : WhereSuggester.suggest(text);
    }
    final suggested = suggestKind(text: text, buckets: provider.buckets, thoughts: provider.thoughts);
    final values = detailValues(thought, where: _where.value);
    const tall = Size(44, 44);

    const digits = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5];
    const numpad = [LogicalKeyboardKey.numpad1, LogicalKeyboardKey.numpad2, LogicalKeyboardKey.numpad3, LogicalKeyboardKey.numpad4, LogicalKeyboardKey.numpad5];

    final card = Container(
      width: double.infinity,
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.line)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // A long note scrolls here; the details line stays in view.
        Flexible(
          child: SingleChildScrollView(
            key: ValueKey(id), // each idea starts at the top
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            child: Text(text, style: appFont(color: colors.text, fontSize: 17, height: 1.4)),
          ),
        ),
        TextButton(
          key: const Key('inbox_details'),
          style: TextButton.styleFrom(minimumSize: tall, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 18)),
          onPressed: () => _openDetails(id, colors),
          child: Text(values.isEmpty ? '+ Add details' : '${values.join(' · ')} · Edit',
              style: appFont(color: colors.gold, fontSize: 13)),
        ),
      ]),
    );

    Widget kindButton(String kind) {
      final label = Text(LibraryKinds.singular(kind));
      final key = Key('inbox_kind_$kind');
      return kind == suggested
          ? FilledButton(
              key: key,
              style: FilledButton.styleFrom(minimumSize: tall, backgroundColor: colors.gold, foregroundColor: Colors.black),
              onPressed: () => _file(thought, kind),
              child: label,
            )
          : OutlinedButton(key: key, style: OutlinedButton.styleFrom(minimumSize: tall), onPressed: () => _file(thought, kind), child: label);
    }

    final column = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: LayoutBuilder(
          builder: (_, box) => Column(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(children: [
                  if (tidying) tidyCard() else Text('${waiting.length} left', style: appFont(color: colors.mute, fontSize: 13)),
                  const SizedBox(height: 8),
                  Flexible(child: card),
                ]),
              ),
            ),
            // Always in view: this is the step that files the idea. It scrolls
            // only if very large text leaves no room.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.6),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (_moved != null) _movedLine(colors),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                    for (final kind in LibraryKinds.all) kindButton(kind),
                  ]),
                  const SizedBox(height: 4),
                  Wrap(alignment: WrapAlignment.center, spacing: 24, children: [
                    TextButton.icon(
                      key: const Key('inbox_previous'),
                      style: TextButton.styleFrom(minimumSize: tall),
                      onPressed: canGoBack ? _previous : null,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Previous'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(minimumSize: tall),
                      onPressed: () => _skip(id),
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Skip'),
                    ),
                  ]),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );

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
        child: PanelLayout(
          colors: colors,
          panel: _panelOpen && isWideScreen(context)
              ? DetailsPanel(
                  thoughtId: id,
                  whereDraft: _where,
                  onDone: () {
                    setState(() => _panelOpen = false);
                    _focus.requestFocus();
                  })
              : null,
          child: column,
        ),
      ),
    );
  }
}
