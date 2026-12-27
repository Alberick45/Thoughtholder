import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/navigation_service.dart';

void main() {
  group('Labs flag (M0)', () {
    test('games hidden by default and restored when labs on', () {
      final nav = NavigationNotifier();
      expect(nav.labsEnabled, isFalse);
      nav.goToGames();
      expect(nav.mainTabIndex, NavigationNotifier.tabToday);

      nav.setLabsEnabled(true);
      nav.goToGames();
      expect(nav.mainTabIndex, NavigationNotifier.tabGames);

      nav.setLabsEnabled(false);
      expect(nav.mainTabIndex, NavigationNotifier.tabToday);
    });

    test('goToGames routes away from games when labs off', () {
      final nav = NavigationNotifier();
      nav.setLabsEnabled(true);
      nav.goToGames();
      expect(nav.mainTabIndex, NavigationNotifier.tabGames);
      nav.setLabsEnabled(false); // turns labs off while on Games
      expect(nav.mainTabIndex, NavigationNotifier.tabToday);
      nav.goToStream();
      nav.goToGames();
      expect(nav.mainTabIndex, NavigationNotifier.tabToday);
    });

    test('toggling labs does not change non-game navigation/data state', () {
      final nav = NavigationNotifier();
      nav.goToStream(subTab: 'unsorted');
      expect(nav.streamSubTab, 'unsorted');

      nav.setLabsEnabled(true);
      expect(nav.mainTabIndex, NavigationNotifier.tabLibrary);
      expect(nav.streamSubTab, 'unsorted'); // no data/navigation loss

      nav.setLabsEnabled(false);
      expect(nav.mainTabIndex, NavigationNotifier.tabLibrary);
      expect(nav.streamSubTab, 'unsorted');
      expect(nav.labsEnabled, isFalse);
    });
  });
}
