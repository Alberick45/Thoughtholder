import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/games/arena/arena_board_iso.dart';
import 'package:thought_holder_flutter/games/arena/arena_screen.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

void main() {
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    final dir = await Directory.systemTemp.createTemp('th_arena_');
    // ignore: deprecated_member_use
    const MethodChannel('plugins.flutter.io/path_provider').setMockMethodCallHandler((MethodCall c) async => dir.path);
    // ignore: deprecated_member_use
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage').setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Own database folder, so XP written here never leaks into other test files.
    await databaseFactory.setDatabasesPath(dir.path);
    Hive.init(dir.path);
    settings = SettingsService();
    await settings.init();
  });

  Future<void> open(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>(create: (_) => ThoughtProvider()),
      ],
      child: const MaterialApp(home: ArenaScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 200));
  }

  // Saving a setting is real disk work, which needs real time: wait until the screen shows the result.
  Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 60 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> settle(WidgetTester tester) => settleUntil(tester, () => false);

  testWidgets('narrow phone: no overflow, level bar and bottom bar show', (tester) async {
    await open(tester, 320);
    expect(find.text('Roll Out'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);
    expect(find.textContaining('level 1 of 111'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('build a block program, run it, and clear level 1', (tester) async {
    await open(tester, 420);
    await tester.tap(find.text('Forward').first);
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('More').first);
      await tester.pump();
    }
    await tester.tap(find.text('Run'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // Saving the score is real disk work, which needs real time.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Solved'), findsOneWidget);
    expect(settings.arenaBest('l1'), isNotNull);
    expect(settings.arenaClearedCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('python tab shows a helpful error with a line number', (tester) async {
    await open(tester, 420);
    await tester.tap(find.text('Python'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'forwad(2)');
    await tester.pump();
    expect(find.textContaining('Did you mean forward'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('3D is the default; the 2D switch and the turn button work, with no overflow', (tester) async {
    await open(tester, 360);
    expect(find.byType(ArenaBoardIso), findsOneWidget);
    await tester.tap(find.byTooltip('Turn the board'));
    await tester.pump();
    expect(find.byType(ArenaBoardIso), findsOneWidget);
    await tester.tap(find.text('2D'));
    await settleUntil(tester, () => find.byType(ArenaBoardIso).evaluate().isEmpty);
    expect(find.byType(ArenaBoardIso), findsNothing);
    await tester.tap(find.text('3D'));
    await settleUntil(tester, () => find.byType(ArenaBoardIso).evaluate().isNotEmpty);
    expect(find.byType(ArenaBoardIso), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
