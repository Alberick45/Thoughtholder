import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../navigation_service.dart';
import '../now_screen.dart';
import 'plan_day_sheet.dart';
import '../settings_service.dart';
import '../weekly_checkin_screen.dart';
import '../services/help_topics.dart';

/// "I'm lost" help. Shows where you are, what you can do here, and a search box
/// for "what are you looking for?". Results can take you there in one tap.
class HelpSheet extends StatefulWidget {
  final AppColors colors;

  /// Topic to show first (see [helpContextFor]).
  final String topicId;
  const HelpSheet({super.key, required this.colors, required this.topicId});

  static Future<void> show(BuildContext context, {required AppColors colors, required String topicId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => HelpSheet(colors: colors, topicId: topicId),
    );
  }

  /// Opens help for wherever the person currently is in the main app.
  static Future<void> showForCurrentPlace(BuildContext context, AppColors colors) {
    final nav = context.read<NavigationNotifier>();
    final id = helpContextFor(
      tab: nav.mainTabIndex,
      subTab: nav.isBoardExpanded ? 'board' : nav.streamSubTab,
      trashOpen: nav.isTrashOpen,
      bucketOpen: nav.selectedBucket != null,
    );
    return show(context, colors: colors, topicId: id);
  }

  @override
  State<HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends State<HelpSheet> {
  final _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _go(HelpTopic t) {
    final nav = context.read<NavigationNotifier>();
    Navigator.of(context).pop();
    switch (t.go) {
      case HelpGo.today:
        nav.goToToday();
      case HelpGo.goals:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyCheckinScreen()));
      case HelpGo.capture:
        nav.goToCapture();
      case HelpGo.library:
        nav.setMainTab(NavigationNotifier.tabLibrary);
      case HelpGo.sorted:
        nav.setMainTab(NavigationNotifier.tabLibrary);
        nav.goToStream(subTab: 'sorted');
      case HelpGo.unsorted:
        nav.goToStream(subTab: 'unsorted');
      case HelpGo.trash:
        nav.setMainTab(NavigationNotifier.tabLibrary);
        if (!nav.isTrashOpen) nav.toggleTrash();
      case HelpGo.games:
        if (SettingsService().labsEnabled) {
          nav.goToGames();
        }
      case HelpGo.none:
        break;
    }
  }

  Widget _jump(String label, IconData icon, void Function(NavigationNotifier nav) go) => ActionChip(
        avatar: Icon(icon, size: 16, color: widget.colors.gold),
        label: Text(label, style: appFont(color: widget.colors.text, fontSize: 12)),
        onPressed: () {
          final nav = context.read<NavigationNotifier>();
          Navigator.of(context).pop();
          go(nav);
        },
      );

  Widget _topic(HelpTopic t, {bool big = false}) {
    final c = widget.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: big ? c.gold.withValues(alpha: .6) : c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.title, style: appFont(color: c.text, fontSize: big ? 18 : 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(t.summary, style: appFont(color: c.mute, fontSize: 13, height: 1.35)),
        if (t.actions.isNotEmpty) const SizedBox(height: 8),
        for (final a in t.actions)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('•  ', style: appFont(color: c.gold, fontSize: 13)),
              Expanded(child: Text(a, style: appFont(color: c.text, fontSize: 13, height: 1.35))),
            ]),
          ),
        if (t.go != HelpGo.none)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _go(t),
              icon: const Icon(Icons.arrow_forward, size: 16),
              label: const Text('Take me there'),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final results = searchHelp(_q);
    final searching = _q.trim().isNotEmpty;
    final here = helpTopicById(widget.topicId);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 12),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.help_outline, color: c.gold),
          const SizedBox(width: 8),
          Expanded(child: Text('Need a hand?', style: appFont(color: c.text, fontSize: 20, fontWeight: FontWeight.w800))),
          IconButton(tooltip: 'Close', icon: Icon(Icons.close, color: c.mute), onPressed: () => Navigator.pop(context)),
        ]),
        const SizedBox(height: 6),
        TextField(
          controller: _ctrl,
          autofocus: false,
          style: appFont(color: c.text, fontSize: 14),
          onChanged: (v) => setState(() => _q = v),
          decoration: InputDecoration(
            hintText: 'What are you looking for? (delete, time, pin, bucket...)',
            hintStyle: appFont(color: c.mute, fontSize: 13),
            prefixIcon: Icon(Icons.search, color: c.mute, size: 20),
            isDense: true,
            filled: true,
            fillColor: c.bg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.line)),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          _jump('Today', Icons.home_outlined, (nav) => nav.goToToday()),
          ActionChip(
            avatar: Icon(Icons.edit_note, size: 16, color: c.gold),
            label: Text('Plan my day', style: appFont(color: c.text, fontSize: 12)),
            onPressed: () {
              final navigator = Navigator.of(context);
              context.read<NavigationNotifier>().goToToday();
              navigator.pop();
              unawaited(showPlanMyDay(navigator.context));
            },
          ),
          _jump('Capture', Icons.mic, (nav) => nav.goToCapture()),
          _jump('Board', Icons.push_pin_outlined, (nav) => nav.setMainTab(NavigationNotifier.tabLibrary)),
          _jump('Sort', Icons.swap_vert_circle_outlined, (nav) => nav.goToStream(subTab: 'unsorted')),
          _jump('Finished', Icons.check_circle_outline, (nav) => nav.goToStream(subTab: 'done')),
          ActionChip(
            avatar: Icon(Icons.bolt_outlined, size: 16, color: c.gold),
            label: Text('What fits now', style: appFont(color: c.text, fontSize: 12)),
            onPressed: () {
              final navigator = Navigator.of(context);
              navigator.pop();
              navigator.push(MaterialPageRoute(builder: (_) => const NowScreen()));
            },
          ),
        ]),
        const SizedBox(height: 12),
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!searching) ...[
                Text('YOU ARE HERE', style: appFont(color: c.gold, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
                const SizedBox(height: 6),
                _topic(here, big: true),
                const SizedBox(height: 4),
                Text('OTHER PLACES', style: appFont(color: c.mute, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final t in helpTopics.where((t) => t.id != here.id))
                    ActionChip(
                      label: Text(t.title, style: appFont(color: c.text, fontSize: 12)),
                      backgroundColor: c.bg,
                      side: BorderSide(color: c.line),
                      onPressed: () => setState(() {
                        _ctrl.text = t.title;
                        _q = t.title;
                      }),
                    ),
                ]),
              ] else if (results.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Nothing matched "$_q". Try a simpler word, like "delete", "time" or "bucket".',
                      style: appFont(color: c.mute, fontSize: 14)),
                )
              else
                for (final t in results) _topic(t),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    final nav = context.read<NavigationNotifier>();
                    Navigator.pop(context);
                    nav.goToToday();
                  },
                  icon: const Icon(Icons.home_outlined, size: 18),
                  label: const Text('Still lost? Go back to Today'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
