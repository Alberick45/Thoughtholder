import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_theme.dart';
import 'library/library_home.dart';
import 'navigation_service.dart';
import 'settings_service.dart';
import 'stream_screen.dart';

/// The Library tab: the sticky-note board, the sort lists and the trash.
/// A visible switch replaces the old "tap the Board tab again" trick.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationNotifier>();
    final settings = context.watch<SettingsService>();
    if (settings.newLibrary) return const LibraryHome();
    final colors = AppColors.of(settings.theme);
    // While a bucket is open it has its own back button; keep the switch out of the way.
    final showSwitch = nav.selectedBucket == null;
    return Column(children: [
      if (showSwitch) LibrarySwitch(nav: nav, colors: colors),
      const Expanded(child: StreamScreen()),
    ]);
  }
}

enum LibraryView { board, sort, trash }

LibraryView libraryViewOf(NavigationNotifier nav) {
  if (nav.isTrashOpen) return LibraryView.trash;
  if (nav.isBoardExpanded) return LibraryView.board;
  return LibraryView.sort;
}

void showLibraryView(NavigationNotifier nav, LibraryView view) {
  switch (view) {
    case LibraryView.board:
      nav.selectBucket(null);
      nav.closeTrash();
      nav.setBoardExpanded(true);
      break;
    case LibraryView.sort:
      nav.selectBucket(null);
      nav.closeTrash();
      nav.setBoardExpanded(false);
      break;
    case LibraryView.trash:
      nav.selectBucket(null);
      nav.setBoardExpanded(false);
      if (!nav.isTrashOpen) nav.toggleTrash();
      break;
  }
}

class LibrarySwitch extends StatelessWidget {
  final NavigationNotifier nav;
  final AppColors colors;
  const LibrarySwitch({super.key, required this.nav, required this.colors});

  @override
  Widget build(BuildContext context) {
    final current = libraryViewOf(nav);
    Widget seg(LibraryView v, String label, IconData icon) {
      final on = v == current;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: '$label view${on ? ', selected' : ''}',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => showLibraryView(nav, v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: on ? colors.goldBg : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: on ? colors.gold.withValues(alpha: .6) : Colors.transparent),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: on ? colors.gold : colors.mute),
                const SizedBox(width: 6),
                Text(label,
                    style: appFont(
                        color: on ? colors.gold : colors.mute,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.1)),
              ]),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.line),
        ),
        child: Row(children: [
          seg(LibraryView.board, 'Board', Icons.push_pin_outlined),
          seg(LibraryView.sort, 'Sort', Icons.inbox_outlined),
          seg(LibraryView.trash, 'Trash', Icons.delete_outline),
        ]),
      ),
    );
  }
}
