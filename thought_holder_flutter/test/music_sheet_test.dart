import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/services/music_library.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/widgets/music_sheet.dart';

/// Disk writes never finish under a widget test's fake clock, so keep music data in memory.
class _MemSettings extends SettingsService {
  String _lib = '';
  String _pl = '';
  @override
  String get musicLibraryJson => _lib;
  @override
  Future<void> setMusicLibraryJson(String v) async => _lib = v;
  @override
  String get musicPlaylistsJson => _pl;
  @override
  Future<void> setMusicPlaylistsJson(String v) async {
    _pl = v;
    notifyListeners();
  }
}

void main() {
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_music_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Hive.init(dir.path);
    settings = _MemSettings();
    await settings.init();
    await settings.setMusicLibraryJson(encodePaths([
      '/Music/Chill/Sunrise Song.mp3',
      '/Music/Gym/Sunrise Run.mp3',
      '/Music/Gym/Beast.mp3',
    ]));
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<SettingsService>.value(
      value: settings,
      child: MaterialApp(home: Scaffold(body: MusicSheet(colors: AppColors.of(settings.theme)))),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('shows songs, a disabled player, and search narrows the list', (tester) async {
    await open(tester);
    expect(find.text('Your music'), findsOneWidget);
    expect(find.text('Nothing playing'), findsOneWidget);
    expect(find.text('Songs (3)'), findsOneWidget);
    expect(find.text('Beast'), findsOneWidget);

    // Controls stay in place and are disabled, not hidden.
    final next = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.skip_next));
    expect(next.onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'sunrise gym');
    await tester.pump();
    expect(find.text('Sunrise Run'), findsOneWidget);
    expect(find.text('Beast'), findsNothing);
    expect(find.text('Sunrise Song'), findsNothing);
  });

  testWidgets('make a playlist from chosen songs and see it under Playlists', (tester) async {
    await open(tester);
    await tester.tap(find.text('Choose songs'));
    await tester.pump();
    await tester.tap(find.text('Beast'));
    await tester.pump();
    await tester.tap(find.text('Add 1 to a playlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ New playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Gym');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Playlists (1)'), findsOneWidget);
    expect(decodePlaylists(settings.musicPlaylistsJson).single.trackPaths, ['/Music/Gym/Beast.mp3']);
    await tester.tap(find.text('Playlists (1)'));
    await tester.pump();
    expect(find.text('Gym'), findsOneWidget);
    expect(find.text('1 songs'), findsOneWidget);
  });
}
