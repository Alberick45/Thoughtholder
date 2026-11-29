import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/games/block_stack_game.dart';
import 'package:thought_holder_flutter/games/lane_racer_game.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

void main() {
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_games_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Hive.init(dir.path);
    settings = SettingsService();
    await settings.init();
  });

  Future<void> smoke(WidgetTester tester, Widget game,
      {List<LogicalKeyboardKey> keys = const []}) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString());
    addTearDown(() => FlutterError.onError = old);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>(create: (_) => ThoughtProvider()),
      ],
      child: MaterialApp(home: game),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (final k in keys) {
      await tester.sendKeyEvent(k);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));
    // Dispose the screen (and its ticker) before the test ends.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(errors.where((e) => !e.contains('overflowed')), isEmpty);
  }

  testWidgets('Block Stack renders, takes keys and disposes cleanly', (tester) async {
    await smoke(tester, const BlockStackGame(), keys: [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.space,
    ]);
  });

  testWidgets('Lane Racer renders, takes keys and disposes cleanly', (tester) async {
    await smoke(tester, const LaneRacerGame(), keys: [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.keyD,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyP,
    ]);
  });
}
