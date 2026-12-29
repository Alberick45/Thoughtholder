import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../navigation_service.dart';
import '../settings_service.dart';
import '../stream_screen.dart';
import '../thought_provider.dart';
import 'browse_screen.dart';
import 'browse_rules.dart';
import 'inbox_screen.dart';
import 'tidy_screen.dart';

/// The Library: Board | Inbox | Browse, with Trash under "...".
/// The Board and the Trash are the existing screens, unchanged.
class LibraryHome extends StatefulWidget {
  const LibraryHome({super.key});

  @override
  State<LibraryHome> createState() => _LibraryHomeState();
}

class _LibraryHomeState extends State<LibraryHome> {
  void _showList(NavigationNotifier nav, {required bool browse}) {
    nav.selectBucket(null);
    nav.closeTrash();
    nav.setStreamSubTab(browse ? 'sorted' : 'unsorted');
    nav.setBoardExpanded(false);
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
    // Other screens ask for 'unsorted' (Inbox), 'sorted' or 'done' (Browse).
    final browsing = nav.streamSubTab != 'unsorted';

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

    return SafeArea(bottom: false, child: Column(children: [
      Padding(
        // Breathing room under the title bar.
        padding: const EdgeInsets.fromLTRB(12, 18, 4, 8),
        child: Row(children: [
          tab('Board', nav.isBoardExpanded && !nav.isTrashOpen, () {
            nav.closeTrash();
            nav.setBoardExpanded(true);
          }),
          tab(waiting == 0 ? 'Inbox' : 'Inbox ${waiting > 99 ? '99+' : waiting}', onList && !browsing,
              () => _showList(nav, browse: false)),
          tab('Browse', onList && browsing, () => _showList(nav, browse: true)),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert, color: nav.isTrashOpen ? colors.gold : colors.mute),
            onSelected: (choice) {
              if (choice == 'resort') {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TidyBucketsScreen()));
                return;
              }
              nav.setBoardExpanded(false);
              if (!nav.isTrashOpen) nav.toggleTrash();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'resort', child: Text('Re-sort old buckets')),
              PopupMenuItem(value: 'trash', child: Text('Trash')),
            ],
          ),
        ]),
      ),
      Expanded(
        child: old
            ? const StreamScreen()
            : browsing
                ? BrowseScreen(
                    key: ValueKey(nav.streamSubTab),
                    initialStatus: nav.streamSubTab == 'done' ? LibraryStatus.done : LibraryStatus.todo,
                  )
                : InboxScreen(
                    active: nav.mainTabIndex == NavigationNotifier.tabLibrary,
                    onBrowse: () => _showList(nav, browse: true),
                  ),
      ),
    ]));
  }
}
