import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/games/block_stack_game.dart';
import 'package:thought_holder_flutter/games/lane_racer_game.dart';
import 'package:thought_holder_flutter/games/quiz_game_screen.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

/// Hearts are lives: losing a game costs one, and with none left the game offers a revive
/// (two a day) and then "Done for today". Disk writes are skipped, they cannot finish in a widget test.
class _Settings extends SettingsService {
  int revives = 0;
  @override
  int get revivesUsedToday => revives;
  @override
  Future<void> persistHearts(int value) async {}
  @override
  Future<void> persistGameBest(String gameId, int score) async {}
}

void main() {
  late _Settings settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_lives_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Hive.init(dir.path);
    settings = _Settings();
    await settings.init();
    await settings.setSoundsEnabled(false);
  });

  Future<void> open(WidgetTester tester, Widget game) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>(create: (_) => ThoughtProvider()),
        ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
      ],
      child: MaterialApp(home: game),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  // Drop pieces straight down until the stack tops out.
  Future<void> loseBlockStack(WidgetTester tester) async {
    for (var i = 0; i < 120 && find.text('Game over').evaluate().isEmpty; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Game over'), findsOneWidget);
  }

  testWidgets('Block Stack: losing costs a heart, and with hearts left you can play again', (tester) async {
    await settings.setTriviaLivesRemaining(3);
    settings.revives = 0;
    await open(tester, const BlockStackGame());
    await loseBlockStack(tester);
    expect(settings.hearts, 2);
    expect(find.text('Hearts left: 2'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Block Stack: the last heart gone offers a paid revive', (tester) async {
    await settings.setTriviaLivesRemaining(1);
    settings.revives = 0;
    await open(tester, const BlockStackGame());
    await loseBlockStack(tester);
    expect(settings.hearts, 0);
    expect(find.text('Play again'), findsNothing);
    expect(find.textContaining('Revive (30 coins)'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Block Stack: second revive costs more, and after two you are done for today', (tester) async {
    await settings.setTriviaLivesRemaining(1);
    settings.revives = 1;
    await open(tester, const BlockStackGame());
    await loseBlockStack(tester);
    expect(find.textContaining('Revive (60 coins)'), findsOneWidget);
    await close(tester);

    await settings.setTriviaLivesRemaining(1);
    settings.revives = 2;
    await open(tester, const BlockStackGame());
    await loseBlockStack(tester);
    expect(find.text('Done for today'), findsOneWidget);
    expect(find.text('Play again'), findsNothing);
    expect(find.textContaining('Revive'), findsNothing);
    await close(tester);
  });

  testWidgets('Lane Racer: a crash costs a heart and shows hearts left', (tester) async {
    await settings.setTriviaLivesRemaining(3);
    settings.revives = 0;
    await open(tester, const LaneRacerGame());
    for (var i = 0; i < 900 && find.text('Crash!').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Crash!'), findsOneWidget);
    expect(settings.hearts, 2);
    expect(find.text('Hearts left: 2'), findsOneWidget);
    await close(tester);
  });

  // A timed sprint left unanswered scores 0, which does not clear the level.
  Future<void> loseQuizSprint(WidgetTester tester) async {
    await tester.tap(find.text('Start'));
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Quiz: a round that is not cleared costs a heart', (tester) async {
    await settings.setTriviaLivesRemaining(3);
    settings.revives = 0;
    await open(tester, QuizGameScreen(config: QuizGames.quickMath));
    await loseQuizSprint(tester);
    expect(settings.hearts, 2);
    expect(find.text('Hearts left: 2'), findsOneWidget);
    expect(find.textContaining('again'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Quiz: with no hearts and both revives used, it says done for today', (tester) async {
    await settings.setTriviaLivesRemaining(1);
    settings.revives = 2;
    await open(tester, QuizGameScreen(config: QuizGames.quickMath));
    await loseQuizSprint(tester);
    expect(settings.hearts, 0);
    expect(find.text('Done for today'), findsOneWidget);
    expect(find.textContaining('again'), findsNothing);
    await close(tester);
  });
}
