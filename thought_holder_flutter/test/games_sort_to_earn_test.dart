import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/games/games_menu_screen.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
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
    // Seeded here, not inside the test: database work left over from a screen test
    // can block a later write for good, which hung the release build.
    await ThoughtProvider().addThought('Call the dentist tomorrow morning', 'thought');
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

  // The dialog first looks for thoughts to sort, which is real disk work: wait for it.
  Future<void> untilDialog(WidgetTester tester) async {
    for (var i = 0; i < 400 && find.text('Out of hearts').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('With something to sort, the out-of-hearts dialog offers Sort to earn', (tester) async {
    await settings.setTriviaLivesRemaining(0);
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
