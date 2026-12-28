import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../navigation_service.dart';
import '../settings_service.dart';
import '../stream_screen.dart';
import '../thought_provider.dart';
import 'browse_screen.dart';
import 'inbox_screen.dart';

/// The new Library (preview): Board | Inbox | Browse, with Trash under "...".
/// The Board and the Trash are the existing screens, unchanged.
class LibraryHome extends StatefulWidget {
  const LibraryHome({super.key});

  @override
  State<LibraryHome> createState() => _LibraryHomeState();
}

class _LibraryHomeState extends State<LibraryHome> {
  bool _browsing = false;

  void _showList(NavigationNotifier nav, {required bool browse}) {
    nav.selectBucket(null);
    nav.closeTrash();
    nav.setBoardExpanded(false);
    setState(() => _browsing = browse);
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationNotifier>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final waiting = context.watch<ThoughtProvider>().unsortedCount;

    // A bucket opened from elsewhere keeps its existing page and back button.
    if (nav.selectedBucket != null) return const StreamScreen();

    final old = nav.isTrashOpen || nav.isBoardExpanded;
    final onList = !old;

    Widget tab(String label, bool selected, VoidCallback onTap) => Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            child: TextButton(
              key: Key('library_tab_${label.split(' ').first}'),
              onPressed: onTap,
              style: TextButton.styleFrom(
                backgroundColor: selected ? colors.goldBg : null,
                foregroundColor: selected ? colors.gold : colors.mute,
              ),
              child: Text(label, style: appFont(color: selected ? colors.gold : colors.mute, fontSize: 14, fontWeight: FontWeight.w700)),
            ),
          ),
        );

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 4),
        child: Row(children: [
          tab('Board', nav.isBoardExpanded && !nav.isTrashOpen, () {
            nav.closeTrash();
            nav.setBoardExpanded(true);
          }),
          tab(waiting == 0 ? 'Inbox' : 'Inbox ${waiting > 99 ? '99+' : waiting}', onList && !_browsing,
              () => _showList(nav, browse: false)),
          tab('Browse', onList && _browsing, () => _showList(nav, browse: true)),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert, color: nav.isTrashOpen ? colors.gold : colors.mute),
            onSelected: (_) {
              nav.setBoardExpanded(false);
              if (!nav.isTrashOpen) nav.toggleTrash();
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'trash', child: Text('Trash'))],
          ),
        ]),
      ),
      Expanded(
        child: old
            ? const StreamScreen()
            : _browsing
                ? const BrowseScreen()
                : InboxScreen(
                    active: nav.mainTabIndex == NavigationNotifier.tabLibrary,
                    onBrowse: () => _showList(nav, browse: true),
                  ),
      ),
    ]);
  }
}
