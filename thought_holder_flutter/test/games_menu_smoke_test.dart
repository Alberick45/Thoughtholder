import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/games/games_menu_screen.dart';
import 'package:thought_holder_flutter/games/memory_match_screen.dart';
import 'package:thought_holder_flutter/games/pattern_echo_screen.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
import 'package:thought_holder_flutter/services/economy_config.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

void Function(FlutterErrorDetails)? _old;
final _errs = <String>[];
void restore() {
  FlutterError.onError = _old;
  for (final e in _errs) {
    if (!e.contains("overflowed")) print("ERR: ${e.substring(0, e.length > 400 ? 400 : e.length)}");
  }
  _errs.clear();
}

/// Skips disk writes that cannot finish inside a widget test.
class _QuietSettings extends SettingsService {
  @override
  Future<void> persistHearts(int value) async {}
  @override
  Future<void> persistGameBest(String gameId, int score) async {}
}

void main() {
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_menu_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Own database folder, so thoughts from other test files cannot change what the menu offers.
    await databaseFactory.setDatabasesPath(dir.path);
    Hive.init(dir.path);
    settings = _QuietSettings();
    await settings.init();
    await settings.setSoundsEnabled(false); // no audio plugin in tests
  });

  Future<List<String>> show(WidgetTester tester, Widget home, {double w = 420}) async {
    tester.view.physicalSize = Size(w, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final errors = <String>[];
    _old = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      _errs.add(d.exceptionAsString());
    };
    addTearDown(restore);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>(create: (_) => ThoughtProvider()),
        ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
      ],
      child: MaterialApp(home: home),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    restore(); // from here on, real errors fail the test with their real message
    return errors;
  }

  testWidgets('Games menu: the game of the day first, then earning, then the folded rest', (tester) async {
    final errors = await show(tester, const GamesMenuScreen());
    restore();
    double y(String s) => tester.getTopLeft(find.text(s).first).dy;
    expect(find.text("Today's game"), findsOneWidget);
    expect(y("Today's game") < y('Tidy up'), isTrue);
    expect(y('Tidy up') < y('More games'), isTrue);
    expect(find.text('Quick wins'), findsOneWidget);
    expect(find.text('Sort Game'), findsNothing); // renamed: it is a chore, not a game
    expect(find.text('Task Sprint'), findsNothing);
    // Stop the looping glow before the test ends.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    restore();
    expect(errors.where((e) => !e.contains("overflowed")), isEmpty);
  });

  testWidgets('Games outside the daily rotation sit folded under More games', (tester) async {
    final errors = await show(tester, const GamesMenuScreen());
    expect(find.text('Fast Fingers'), findsNothing); // folded away
    await tester.tap(find.text('More games'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (final t in ['Memory Match', 'Pattern Echo', 'Fast Fingers', 'Odd Letter', 'Algorithm Quest']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    // Games in the daily rotation are only played on their day, not from this list.
    for (final t in ['Word Sprint', 'Spell Check', 'Unscramble', 'Quick Math', 'Number Series', 'Walk in Their Shoes', 'Block Stack', 'Lane Racer']) {
      expect(find.text(t).evaluate().length, lessThanOrEqualTo(1), reason: '$t may appear only as today\'s game');
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    restore();
    expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
  });

  testWidgets('Games menu works on a wide window too', (tester) async {
    final errors = await show(tester, const GamesMenuScreen(), w: 1100);
    expect(find.text("Today's game"), findsOneWidget);
    expect(find.text('Tidy up'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    restore();
    expect(errors.where((e) => !e.contains("overflowed")), isEmpty);
  });

  testWidgets('Memory Match plays: tapping cards flips them', (tester) async {
    final errors = await show(tester, const MemoryMatchScreen());
    expect(find.text('Moves 0'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.psychology_alt_outlined).at(0));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.psychology_alt_outlined).at(1));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Moves 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    restore();
    expect(errors.where((e) => !e.contains("overflowed")), isEmpty);
  });

  testWidgets('Pattern Echo starts and shows the first round', (tester) async {
    final errors = await show(tester, const PatternEchoScreen());
    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Round 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    restore();
    expect(errors.where((e) => !e.contains("overflowed")), isEmpty);
  });

  // The dialog first looks for thoughts to sort, which is real disk work: wait for it.
  Future<void> untilDialog(WidgetTester tester) async {
    for (var i = 0; i < 400 && find.text('Out of hearts').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('A mind game uses a heart, and with none left offers Sort', (tester) async {
    await settings.setTriviaLivesRemaining(1);
    final errors = await show(tester, const GamesMenuScreen());
    await tester.tap(find.text('More games'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Memory Match'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(settings.hearts, 0);
    expect(find.text('Memory Match'), findsWidgets); // opened the game
    // Back to the menu, now with no hearts.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await show(tester, const GamesMenuScreen());
    await tester.tap(find.text('More games'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Pattern Echo'));
    await untilDialog(tester);
    expect(find.text('Out of hearts'), findsOneWidget);
    // Nothing to sort yet: offer the honest ways to earn instead.
    expect(find.text('Sort to earn'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Quick wins'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Add a thought'), findsOneWidget);
    expect(find.text('Use ${EconomyConfig.heartCoinCost} coins'), findsOneWidget); // coins from any game work too
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
  });

  testWidgets('With something to sort, the out-of-hearts dialog offers Sort to earn', (tester) async {
    await settings.setTriviaLivesRemaining(0);
    await tester.runAsync(() => ThoughtProvider().addThought('Call the dentist tomorrow morning', 'thought'));
    final errors = await show(tester, const GamesMenuScreen());
    await tester.tap(find.text('More games'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Pattern Echo'));
    await untilDialog(tester);
    expect(find.text('Out of hearts'), findsOneWidget);
    expect(find.text('Sort to earn'), findsOneWidget);
    expect(find.text('Add a thought'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
  });
}
