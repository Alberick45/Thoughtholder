import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/library_screen.dart';
import 'package:thought_holder_flutter/navigation_service.dart';

void main() {
  group('NavigationNotifier (four tabs)', () {
    test('opens on Today', () {
      expect(NavigationNotifier().mainTabIndex, NavigationNotifier.tabToday);
    });

    test('goToCapture / goToStream / goToToday land on the right tabs', () {
      final nav = NavigationNotifier();
      nav.goToCapture();
      expect(nav.mainTabIndex, NavigationNotifier.tabCapture);
      nav.goToStream(subTab: 'unsorted');
      expect(nav.mainTabIndex, NavigationNotifier.tabLibrary);
      expect(nav.streamSubTab, 'unsorted');
      expect(nav.isBoardExpanded, isFalse);
      nav.goToToday();
      expect(nav.mainTabIndex, NavigationNotifier.tabToday);
    });

    test('entering Library from another tab shows the board, clean', () {
      final nav = NavigationNotifier();
      nav.goToStream(subTab: 'unsorted');
      nav.toggleTrash();
      nav.setMainTab(NavigationNotifier.tabToday);
      nav.setMainTab(NavigationNotifier.tabLibrary);
      expect(nav.isBoardExpanded, isTrue);
      expect(nav.isTrashOpen, isFalse);
      expect(nav.selectedBucket, isNull);
    });

    test('tapping Library again returns from trash to the board', () {
      final nav = NavigationNotifier();
      nav.setMainTab(NavigationNotifier.tabLibrary);
      showLibraryView(nav, LibraryView.trash);
      expect(libraryViewOf(nav), LibraryView.trash);
      nav.setMainTab(NavigationNotifier.tabLibrary);
      expect(libraryViewOf(nav), LibraryView.board);
    });
  });

  group('Library switch', () {
    test('maps each view to explicit state, never a hidden toggle', () {
      final nav = NavigationNotifier()..setMainTab(NavigationNotifier.tabLibrary);
      showLibraryView(nav, LibraryView.sort);
      expect(libraryViewOf(nav), LibraryView.sort);
      showLibraryView(nav, LibraryView.trash);
      expect(libraryViewOf(nav), LibraryView.trash);
      showLibraryView(nav, LibraryView.board);
      expect(libraryViewOf(nav), LibraryView.board);
      // choosing the same view twice is stable (no flip-flopping)
      showLibraryView(nav, LibraryView.trash);
      showLibraryView(nav, LibraryView.trash);
      expect(libraryViewOf(nav), LibraryView.trash);
    });

    testWidgets('renders three labelled options and switches on tap', (tester) async {
      final nav = NavigationNotifier()..setMainTab(NavigationNotifier.tabLibrary);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(builder: (context, setState) {
            nav.addListener(() => setState(() {}));
            return LibrarySwitch(nav: nav, colors: AppColors.dark);
          }),
        ),
      ));
      expect(find.text('Board'), findsOneWidget);
      expect(find.text('Sort'), findsOneWidget);
      expect(find.text('Trash'), findsOneWidget);
      await tester.tap(find.text('Sort'));
      await tester.pump();
      expect(libraryViewOf(nav), LibraryView.sort);
      await tester.tap(find.text('Trash'));
      await tester.pump();
      expect(libraryViewOf(nav), LibraryView.trash);
    });
  });
}
